-- 0010_push_notifications.sql
-- Push notification device token RPCs and unified triggers for messages &
-- circle invites so all events flow through `public.notifications`.

-- 1. Register / refresh the caller's push token
create or replace function public.upsert_user_device(
  p_push_token text,
  p_platform text default 'android',
  p_device_name text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if coalesce(trim(p_push_token), '') = '' then
    raise exception 'Push token is required' using errcode = '22023';
  end if;

  insert into public.user_devices (user_id, push_token, platform, device_name, last_active_at)
  values (v_uid, trim(p_push_token), coalesce(nullif(trim(p_platform), ''), 'android'), p_device_name, now())
  on conflict (push_token)
  do update set
    user_id = excluded.user_id,
    platform = excluded.platform,
    device_name = coalesce(excluded.device_name, public.user_devices.device_name),
    last_active_at = now();
end;
$$;

grant execute on function public.upsert_user_device(text, text, text) to authenticated;

-- 2. Remove a device token on logout
create or replace function public.remove_user_device(p_push_token text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  delete from public.user_devices
  where user_id = v_uid
    and push_token = trim(p_push_token);
end;
$$;

grant execute on function public.remove_user_device(text) to authenticated;

-- 3. Unified notification trigger for new messages (1:1 & Circles)
create or replace function public.notify_on_new_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sender_name text;
  v_conv_title text;
  v_preview text;
begin
  if new.deleted_at is not null then
    return new;
  end if;

  select coalesce(nullif(display_name, ''), username, 'Someone')
    into v_sender_name
  from public.profiles
  where id = new.sender_id;

  select title into v_conv_title
  from public.conversations
  where id = new.conversation_id;

  v_preview := case
    when new.type = 'image' then 'Sent a photo'
    when new.type = 'audio' then 'Sent a voice note'
    else left(coalesce(new.body, ''), 120)
  end;

  insert into public.notifications (recipient_id, actor_id, type, payload)
  select
    cm.user_id,
    new.sender_id,
    'message',
    jsonb_build_object(
      'conversation_id', new.conversation_id,
      'message_id', new.id,
      'sender_name', coalesce(v_sender_name, 'Someone'),
      'title', v_conv_title,
      'preview', v_preview
    )
  from public.conversation_members cm
  where cm.conversation_id = new.conversation_id
    and cm.user_id <> new.sender_id
    and cm.left_at is null;

  return new;
end;
$$;

drop trigger if exists trg_notify_on_new_message on public.messages;
create trigger trg_notify_on_new_message
  after insert on public.messages
  for each row
  execute function public.notify_on_new_message();

-- Optional: Connect a Supabase Database Webhook on `public.notifications`
-- (INSERT) pointing to the `send-push-notification` Edge Function with header
-- `x-webhook-secret: <PUSH_WEBHOOK_SECRET>`.
