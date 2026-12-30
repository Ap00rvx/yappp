-- yappp Phase 3: Initial PostgreSQL Schema
-- Run first in Supabase SQL Editor (0001 -> 0002 -> 0003).

create extension if not exists "pgcrypto";
create extension if not exists "citext";

-- ---------------------------------------------------------------------------
-- Utility trigger function for updated_at timestamps
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 1. profiles
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username citext unique,
  display_name text not null default '',
  bio text not null default '',
  avatar_url text,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz,
  constraint profiles_username_length check (username is null or char_length(username::text) between 3 and 30),
  constraint profiles_bio_length check (char_length(bio) <= 280)
);

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 2. user_settings
-- ---------------------------------------------------------------------------
create table if not exists public.user_settings (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  read_receipts_enabled boolean not null default true,
  typing_indicators_enabled boolean not null default true,
  online_status_visible boolean not null default true,
  push_enabled boolean not null default true,
  theme_accent text not null default 'violet',
  updated_at timestamptz not null default timezone('utc', now())
);

drop trigger if exists trg_user_settings_updated_at on public.user_settings;
create trigger trg_user_settings_updated_at
  before update on public.user_settings
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 3. user_devices
-- ---------------------------------------------------------------------------
create table if not exists public.user_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  platform text not null check (platform in ('android', 'ios', 'web')),
  push_token text not null unique,
  device_name text,
  last_active_at timestamptz not null default timezone('utc', now()),
  revoked_at timestamptz,
  created_at timestamptz not null default timezone('utc', now())
);

create index if not exists idx_user_devices_user_active
  on public.user_devices (user_id)
  where revoked_at is null;

-- ---------------------------------------------------------------------------
-- 4. user_contacts
-- ---------------------------------------------------------------------------
create table if not exists public.user_contacts (
  owner_id uuid not null references public.profiles(id) on delete cascade,
  contact_id uuid not null references public.profiles(id) on delete cascade,
  nickname text,
  status text not null default 'accepted' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default timezone('utc', now()),
  primary key (owner_id, contact_id),
  constraint user_contacts_no_self check (owner_id <> contact_id)
);

-- ---------------------------------------------------------------------------
-- 5. user_blocks
-- ---------------------------------------------------------------------------
create table if not exists public.user_blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default timezone('utc', now()),
  primary key (blocker_id, blocked_id),
  constraint user_blocks_no_self check (blocker_id <> blocked_id)
);

-- ---------------------------------------------------------------------------
-- 6. user_presence
-- ---------------------------------------------------------------------------
create table if not exists public.user_presence (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  status text not null default 'offline' check (status in ('online', 'away', 'offline')),
  last_seen_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

drop trigger if exists trg_user_presence_updated_at on public.user_presence;
create trigger trg_user_presence_updated_at
  before update on public.user_presence
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 7. conversations
-- ---------------------------------------------------------------------------
create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  type text not null check (type in ('direct', 'group')),
  title text,
  description text,
  avatar_url text,
  created_by uuid references public.profiles(id) on delete set null,
  direct_key text unique,
  last_message_id uuid,
  last_message_at timestamptz,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  archived_at timestamptz,
  constraint conversations_direct_key_type check (
    (type = 'direct' and direct_key is not null) or
    (type = 'group' and direct_key is null)
  )
);

create index if not exists idx_conversations_last_message_at
  on public.conversations (last_message_at desc nulls last);

drop trigger if exists trg_conversations_updated_at on public.conversations;
create trigger trg_conversations_updated_at
  before update on public.conversations
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 8. conversation_members
-- ---------------------------------------------------------------------------
create table if not exists public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'admin', 'member')),
  last_read_message_id uuid,
  last_read_at timestamptz,
  is_muted boolean not null default false,
  is_pinned boolean not null default false,
  joined_at timestamptz not null default timezone('utc', now()),
  left_at timestamptz,
  primary key (conversation_id, user_id)
);

create index if not exists idx_conversation_members_user_active
  on public.conversation_members (user_id, is_pinned desc)
  where left_at is null;

-- ---------------------------------------------------------------------------
-- 9. messages (idempotent via client_message_id)
-- ---------------------------------------------------------------------------
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete restrict,
  client_message_id uuid not null,
  type text not null default 'text' check (type in ('text', 'image', 'video', 'audio', 'file', 'system')),
  body text,
  reply_to_message_id uuid references public.messages(id) on delete set null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default timezone('utc', now()),
  edited_at timestamptz,
  deleted_at timestamptz,
  constraint messages_idempotency_unique unique (conversation_id, sender_id, client_message_id)
);

create index if not exists idx_messages_conversation_cursor
  on public.messages (conversation_id, created_at desc, id desc)
  where deleted_at is null;

-- ---------------------------------------------------------------------------
-- 10. message_attachments
-- ---------------------------------------------------------------------------
create table if not exists public.message_attachments (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.messages(id) on delete cascade,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  storage_path text not null,
  mime_type text not null,
  size_bytes bigint not null check (size_bytes >= 0),
  width int,
  height int,
  duration_ms int,
  thumbnail_path text,
  created_at timestamptz not null default timezone('utc', now())
);

create index if not exists idx_message_attachments_message
  on public.message_attachments (message_id);

-- ---------------------------------------------------------------------------
-- 11. message_reactions
-- ---------------------------------------------------------------------------
create table if not exists public.message_reactions (
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  emoji text not null,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  created_at timestamptz not null default timezone('utc', now()),
  primary key (message_id, user_id, emoji)
);

create index if not exists idx_message_reactions_conversation
  on public.message_reactions (conversation_id, message_id);

-- ---------------------------------------------------------------------------
-- 12. message_read_receipts
-- ---------------------------------------------------------------------------
create table if not exists public.message_read_receipts (
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  delivered_at timestamptz,
  read_at timestamptz,
  primary key (message_id, user_id)
);

create index if not exists idx_message_read_receipts_conversation
  on public.message_read_receipts (conversation_id, message_id);

-- ---------------------------------------------------------------------------
-- 13. notifications
-- ---------------------------------------------------------------------------
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  type text not null check (type in ('message', 'reaction', 'contact', 'group')),
  payload jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default timezone('utc', now())
);

create index if not exists idx_notifications_recipient_unread
  on public.notifications (recipient_id, created_at desc)
  where read_at is null;

-- ---------------------------------------------------------------------------
-- Auto-create profile, settings, and presence when a user signs up
-- ---------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'display_name', split_part(coalesce(new.email, ''), '@', 1))
  )
  on conflict (id) do nothing;

  insert into public.user_settings (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  insert into public.user_presence (user_id, status)
  values (new.id, 'offline')
  on conflict (user_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Maintain conversations.last_message_id / last_message_at on message insert
-- ---------------------------------------------------------------------------
create or replace function public.update_conversation_last_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.conversations
  set last_message_id = new.id,
      last_message_at = new.created_at,
      updated_at = timezone('utc', now())
  where id = new.conversation_id
    and (last_message_at is null or new.created_at >= last_message_at);
  return new;
end;
$$;

drop trigger if exists trg_messages_update_conversation on public.messages;
create trigger trg_messages_update_conversation
  after insert on public.messages
  for each row execute function public.update_conversation_last_message();
