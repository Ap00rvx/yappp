-- yappp: Atomic RPC for creating or fetching a 1:1 direct conversation.
-- Solves the RLS chicken-and-egg issue where INSERT ... RETURNING on
-- `conversations` runs before `conversation_members` rows exist.
-- Run in Supabase SQL Editor.

create or replace function public.create_or_get_direct_conversation(p_other_user_id uuid)
returns public.conversations
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_me uuid := auth.uid();
  v_key text;
  v_conv public.conversations;
begin
  if v_me is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if p_other_user_id is null or p_other_user_id = v_me then
    raise exception 'Cannot start a direct conversation with yourself' using errcode = '22023';
  end if;

  if public.is_blocked_between(v_me, p_other_user_id) then
    raise exception 'Unable to message this user' using errcode = '42501';
  end if;

  v_key := least(v_me::text, p_other_user_id::text) || ':' || greatest(v_me::text, p_other_user_id::text);

  select * into v_conv
  from public.conversations
  where direct_key = v_key;

  if v_conv.id is null then
    insert into public.conversations (type, created_by, direct_key)
    values ('direct', v_me, v_key)
    on conflict (direct_key) do nothing
    returning * into v_conv;

    if v_conv.id is null then
      select * into v_conv
      from public.conversations
      where direct_key = v_key;
    end if;
  end if;

  insert into public.conversation_members (conversation_id, user_id, role)
  values
    (v_conv.id, v_me, 'member'),
    (v_conv.id, p_other_user_id, 'member')
  on conflict (conversation_id, user_id) do nothing;

  return v_conv;
end;
$$;

grant execute on function public.create_or_get_direct_conversation(uuid) to authenticated;
