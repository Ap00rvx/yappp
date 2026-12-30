-- yappp: Social Circles (Groups), Friends-Only Enforcement & Notification Triggers
-- Run in Supabase SQL Editor after 0008_friend_requests.sql.

-- ---------------------------------------------------------------------------
-- 1. Helper: strict accepted-friend check (also excludes blocked pairs)
-- ---------------------------------------------------------------------------
create or replace function public.is_accepted_friend(p_a uuid, p_b uuid)
returns boolean
language sql
security definer
stable
set search_path = ''
as $$
  select exists (
    select 1
    from public.user_contacts uc
    where uc.status = 'accepted'
      and (
        (uc.owner_id = p_a and uc.contact_id = p_b)
        or (uc.owner_id = p_b and uc.contact_id = p_a)
      )
  )
  and not public.is_blocked_between(p_a, p_b);
$$;

-- ---------------------------------------------------------------------------
-- 2. Trigger: automatically notify recipient when a friend request is sent
-- ---------------------------------------------------------------------------
create or replace function public.notify_on_friend_request()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text;
  v_username text;
begin
  if new.status <> 'pending' then
    return new;
  end if;

  select p.display_name, p.username::text
    into v_name, v_username
  from public.profiles p
  where p.id = new.owner_id;

  insert into public.notifications (recipient_id, actor_id, type, payload)
  values (
    new.contact_id,
    new.owner_id,
    'contact',
    jsonb_build_object(
      'requester_id', new.owner_id,
      'requester_name', coalesce(nullif(v_name, ''), v_username, 'Someone'),
      'requester_handle', case when v_username is not null then '@' || v_username else null end
    )
  );

  return new;
end;
$$;

drop trigger if exists trg_user_contacts_notify on public.user_contacts;
create trigger trg_user_contacts_notify
  after insert on public.user_contacts
  for each row execute function public.notify_on_friend_request();

-- ---------------------------------------------------------------------------
-- 3. Upgrade accept_friend_request to also mark the contact notification read
-- ---------------------------------------------------------------------------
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

  update public.notifications
  set read_at = timezone('utc', now())
  where recipient_id = v_me
    and actor_id = p_requester_id
    and type = 'contact'
    and read_at is null;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. RPC: Create a Social Circle (strictly accepted friends only)
-- ---------------------------------------------------------------------------
create or replace function public.create_circle(
  p_title text,
  p_description text default '',
  p_member_ids uuid[] default array[]::uuid[]
)
returns public.conversations
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_clean_title text := trim(coalesce(p_title, ''));
  v_conv public.conversations;
  v_member_id uuid;
  v_actor_name text;
begin
  if v_me is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if char_length(v_clean_title) < 2 then
    raise exception 'Circle name must be at least 2 characters' using errcode = '22023';
  end if;

  -- Strictly validate every invited member is an accepted friend of creator.
  foreach v_member_id in array coalesce(p_member_ids, array[]::uuid[]) loop
    if v_member_id = v_me then
      continue;
    end if;
    if not public.is_accepted_friend(v_me, v_member_id) then
      raise exception 'Only accepted friends can be added to a circle' using errcode = '42501';
    end if;
  end loop;

  insert into public.conversations (type, title, description, created_by, direct_key)
  values ('group', v_clean_title, trim(coalesce(p_description, '')), v_me, null)
  returning * into v_conv;

  insert into public.conversation_members (conversation_id, user_id, role)
  values (v_conv.id, v_me, 'owner');

  select coalesce(nullif(display_name, ''), username::text, 'A friend')
    into v_actor_name
  from public.profiles
  where id = v_me;

  foreach v_member_id in array coalesce(p_member_ids, array[]::uuid[]) loop
    if v_member_id = v_me then
      continue;
    end if;

    insert into public.conversation_members (conversation_id, user_id, role)
    values (v_conv.id, v_member_id, 'member')
    on conflict (conversation_id, user_id) do update
      set left_at = null;

    insert into public.notifications (recipient_id, actor_id, type, payload)
    values (
      v_member_id,
      v_me,
      'group',
      jsonb_build_object(
        'conversation_id', v_conv.id,
        'title', v_conv.title,
        'actor_name', v_actor_name
      )
    );
  end loop;

  return v_conv;
end;
$$;

grant execute on function public.create_circle(text, text, uuid[]) to authenticated;

-- ---------------------------------------------------------------------------
-- 5. RPC: Add member to circle (owner/admin ONLY + accepted friend ONLY)
-- ---------------------------------------------------------------------------
create or replace function public.add_circle_member(
  p_circle_id uuid,
  p_user_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_title text;
  v_actor_name text;
begin
  if v_me is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if not public.is_conversation_admin(p_circle_id) then
    raise exception 'Only the circle owner or admin can invite members' using errcode = '42501';
  end if;

  if not public.is_accepted_friend(v_me, p_user_id) then
    raise exception 'Only accepted friends can be added to a circle' using errcode = '42501';
  end if;

  insert into public.conversation_members (conversation_id, user_id, role, left_at)
  values (p_circle_id, p_user_id, 'member', null)
  on conflict (conversation_id, user_id) do update
    set left_at = null;

  select title into v_title from public.conversations where id = p_circle_id;
  select coalesce(nullif(display_name, ''), username::text, 'A friend')
    into v_actor_name
  from public.profiles
  where id = v_me;

  insert into public.notifications (recipient_id, actor_id, type, payload)
  values (
    p_user_id,
    v_me,
    'group',
    jsonb_build_object(
      'conversation_id', p_circle_id,
      'title', coalesce(v_title, 'a circle'),
      'actor_name', v_actor_name
    )
  );
end;
$$;

grant execute on function public.add_circle_member(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. RPC: Remove member from circle (self leave OR owner/admin ONLY)
-- ---------------------------------------------------------------------------
create or replace function public.remove_circle_member(
  p_circle_id uuid,
  p_user_id uuid
)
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

  if p_user_id <> v_me and not public.is_conversation_admin(p_circle_id) then
    raise exception 'Only the circle owner or admin can remove members' using errcode = '42501';
  end if;

  update public.conversation_members
  set left_at = timezone('utc', now())
  where conversation_id = p_circle_id
    and user_id = p_user_id
    and left_at is null;
end;
$$;

grant execute on function public.remove_circle_member(uuid, uuid) to authenticated;
