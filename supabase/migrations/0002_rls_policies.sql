-- yappp Phase 3: Row Level Security (RLS) Policies
-- Run second in Supabase SQL Editor (after 0001_initial_schema.sql).

-- ---------------------------------------------------------------------------
-- SECURITY DEFINER helpers (prevent RLS recursion on conversation_members)
-- ---------------------------------------------------------------------------
create or replace function public.is_conversation_member(p_conversation_id uuid)
returns boolean
language sql
security definer
stable
set search_path = ''
as $$
  select exists (
    select 1
    from public.conversation_members cm
    where cm.conversation_id = p_conversation_id
      and cm.user_id = (select auth.uid())
      and cm.left_at is null
  );
$$;

create or replace function public.is_conversation_admin(p_conversation_id uuid)
returns boolean
language sql
security definer
stable
set search_path = ''
as $$
  select exists (
    select 1
    from public.conversation_members cm
    where cm.conversation_id = p_conversation_id
      and cm.user_id = (select auth.uid())
      and cm.role in ('owner', 'admin')
      and cm.left_at is null
  );
$$;

create or replace function public.is_blocked_between(p_a uuid, p_b uuid)
returns boolean
language sql
security definer
stable
set search_path = ''
as $$
  select exists (
    select 1
    from public.user_blocks ub
    where (ub.blocker_id = p_a and ub.blocked_id = p_b)
       or (ub.blocker_id = p_b and ub.blocked_id = p_a)
  );
$$;

-- ---------------------------------------------------------------------------
-- Enable RLS on all tables
-- ---------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.user_settings enable row level security;
alter table public.user_devices enable row level security;
alter table public.user_contacts enable row level security;
alter table public.user_blocks enable row level security;
alter table public.user_presence enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.message_attachments enable row level security;
alter table public.message_reactions enable row level security;
alter table public.message_read_receipts enable row level security;
alter table public.notifications enable row level security;

-- ---------------------------------------------------------------------------
-- profiles
-- ---------------------------------------------------------------------------
create policy "profiles_select_authenticated"
  on public.profiles for select
  to authenticated
  using (deleted_at is null);

create policy "profiles_update_own"
  on public.profiles for update
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- ---------------------------------------------------------------------------
-- user_settings (owner only)
-- ---------------------------------------------------------------------------
create policy "user_settings_owner_all"
  on public.user_settings for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- user_devices (owner only)
-- ---------------------------------------------------------------------------
create policy "user_devices_owner_all"
  on public.user_devices for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- user_contacts (owner only)
-- ---------------------------------------------------------------------------
create policy "user_contacts_owner_all"
  on public.user_contacts for all
  to authenticated
  using ((select auth.uid()) = owner_id)
  with check ((select auth.uid()) = owner_id);

-- ---------------------------------------------------------------------------
-- user_blocks (blocker only)
-- ---------------------------------------------------------------------------
create policy "user_blocks_owner_all"
  on public.user_blocks for all
  to authenticated
  using ((select auth.uid()) = blocker_id)
  with check ((select auth.uid()) = blocker_id);

-- ---------------------------------------------------------------------------
-- user_presence
-- ---------------------------------------------------------------------------
create policy "user_presence_select_authenticated"
  on public.user_presence for select
  to authenticated
  using (true);

create policy "user_presence_owner_write"
  on public.user_presence for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- conversations
-- ---------------------------------------------------------------------------
create policy "conversations_select_member"
  on public.conversations for select
  to authenticated
  using (public.is_conversation_member(id));

create policy "conversations_insert_authenticated"
  on public.conversations for insert
  to authenticated
  with check ((select auth.uid()) = created_by);

create policy "conversations_update_admin"
  on public.conversations for update
  to authenticated
  using (public.is_conversation_admin(id))
  with check (public.is_conversation_admin(id));

-- ---------------------------------------------------------------------------
-- conversation_members
-- ---------------------------------------------------------------------------
create policy "conversation_members_select_member"
  on public.conversation_members for select
  to authenticated
  using (public.is_conversation_member(conversation_id));

create policy "conversation_members_insert_self_or_admin"
  on public.conversation_members for insert
  to authenticated
  with check (
    (select auth.uid()) = user_id
    or public.is_conversation_admin(conversation_id)
  );

create policy "conversation_members_update_self_or_admin"
  on public.conversation_members for update
  to authenticated
  using (
    (select auth.uid()) = user_id
    or public.is_conversation_admin(conversation_id)
  )
  with check (
    (select auth.uid()) = user_id
    or public.is_conversation_admin(conversation_id)
  );

-- ---------------------------------------------------------------------------
-- messages
-- ---------------------------------------------------------------------------
create policy "messages_select_member"
  on public.messages for select
  to authenticated
  using (public.is_conversation_member(conversation_id));

create policy "messages_insert_sender_member"
  on public.messages for insert
  to authenticated
  with check (
    (select auth.uid()) = sender_id
    and public.is_conversation_member(conversation_id)
  );

create policy "messages_update_sender_own"
  on public.messages for update
  to authenticated
  using (
    (select auth.uid()) = sender_id
    and public.is_conversation_member(conversation_id)
  )
  with check (
    (select auth.uid()) = sender_id
    and public.is_conversation_member(conversation_id)
  );

-- ---------------------------------------------------------------------------
-- message_attachments
-- ---------------------------------------------------------------------------
create policy "message_attachments_select_member"
  on public.message_attachments for select
  to authenticated
  using (public.is_conversation_member(conversation_id));

create policy "message_attachments_insert_member"
  on public.message_attachments for insert
  to authenticated
  with check (public.is_conversation_member(conversation_id));

-- ---------------------------------------------------------------------------
-- message_reactions
-- ---------------------------------------------------------------------------
create policy "message_reactions_select_member"
  on public.message_reactions for select
  to authenticated
  using (public.is_conversation_member(conversation_id));

create policy "message_reactions_insert_self_member"
  on public.message_reactions for insert
  to authenticated
  with check (
    (select auth.uid()) = user_id
    and public.is_conversation_member(conversation_id)
  );

create policy "message_reactions_delete_self"
  on public.message_reactions for delete
  to authenticated
  using ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- message_read_receipts
-- ---------------------------------------------------------------------------
create policy "message_read_receipts_select_member"
  on public.message_read_receipts for select
  to authenticated
  using (public.is_conversation_member(conversation_id));

create policy "message_read_receipts_upsert_self_member"
  on public.message_read_receipts for all
  to authenticated
  using (
    (select auth.uid()) = user_id
    and public.is_conversation_member(conversation_id)
  )
  with check (
    (select auth.uid()) = user_id
    and public.is_conversation_member(conversation_id)
  );

-- ---------------------------------------------------------------------------
-- notifications (recipient only for reads/updates)
-- ---------------------------------------------------------------------------
create policy "notifications_select_recipient"
  on public.notifications for select
  to authenticated
  using ((select auth.uid()) = recipient_id);

create policy "notifications_update_recipient"
  on public.notifications for update
  to authenticated
  using ((select auth.uid()) = recipient_id)
  with check ((select auth.uid()) = recipient_id);
