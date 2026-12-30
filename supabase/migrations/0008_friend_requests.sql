-- yappp: Friend request RLS & atomic accept RPC
-- Run in Supabase SQL Editor after 0007_voice_notes.sql.

drop policy if exists "user_contacts_owner_all" on public.user_contacts;

create policy "user_contacts_select_participants"
  on public.user_contacts for select
  to authenticated
  using (
    (select auth.uid()) = owner_id
    or (select auth.uid()) = contact_id
  );

create policy "user_contacts_insert_requester"
  on public.user_contacts for insert
  to authenticated
  with check (
    (select auth.uid()) = owner_id
    and status = 'pending'
    and not public.is_blocked_between(owner_id, contact_id)
  );

create policy "user_contacts_delete_participant"
  on public.user_contacts for delete
  to authenticated
  using (
    (select auth.uid()) = owner_id
    or (select auth.uid()) = contact_id
  );

-- Atomically accepts a pending incoming request and creates the reciprocal link.
create or replace function public.accept_friend_request(p_requester_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  update public.user_contacts
  set status = 'accepted'
  where owner_id = p_requester_id
    and contact_id = v_me
    and status = 'pending';

  if not found then
    raise exception 'Friend request not found' using errcode = 'P0002';
  end if;

  insert into public.user_contacts (owner_id, contact_id, status)
  values (v_me, p_requester_id, 'accepted')
  on conflict (owner_id, contact_id) do update set status = 'accepted';
end;
$$;

grant execute on function public.accept_friend_request(uuid) to authenticated;

do $$
begin
  alter publication supabase_realtime add table public.user_contacts;
exception when duplicate_object then null;
end $$;
