-- yappp: Voice note support for posts
-- Run in Supabase SQL Editor after 0006_media_uploads.sql.

alter table public.posts
  add column if not exists audio_url text;

update storage.buckets
set allowed_mime_types = array[
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/gif',
  'audio/mp4',
  'audio/m4a',
  'audio/x-m4a',
  'audio/aac',
  'audio/mpeg'
]
where id = 'post-media';
