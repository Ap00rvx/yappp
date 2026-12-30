-- yappp: User Posts table (social moments & audio notes)
-- Run in Supabase SQL Editor after 0003_storage_and_realtime.sql.

create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id) on delete cascade,
  title text not null default '',
  body text not null,
  tone text not null default 'Formal',
  media_type text not null default 'text' check (media_type in ('text', 'voice', 'image', 'video')),
  duration_seconds int,
  card_color_index int not null default 0,
  created_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz,
  constraint posts_body_length check (char_length(body) between 1 and 2000)
);

create index if not exists idx_posts_created_at
  on public.posts (created_at desc)
  where deleted_at is null;

alter table public.posts enable row level security;

create policy "posts_select_authenticated"
  on public.posts for select
  to authenticated
  using (deleted_at is null);

create policy "posts_insert_own"
  on public.posts for insert
  to authenticated
  with check ((select auth.uid()) = author_id);

create policy "posts_update_own"
  on public.posts for update
  to authenticated
  using ((select auth.uid()) = author_id)
  with check ((select auth.uid()) = author_id);

create policy "posts_delete_own"
  on public.posts for delete
  to authenticated
  using ((select auth.uid()) = author_id);

do $$
begin
  alter publication supabase_realtime add table public.posts;
exception when duplicate_object then null;
end $$;
