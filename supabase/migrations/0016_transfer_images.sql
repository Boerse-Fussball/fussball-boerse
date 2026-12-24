
-- Werdegang als Bild bei Spieler-Gesuchen: privater Speicher, nur fuer angemeldete Nutzer lesbar.
alter table public.transfer_posts add column if not exists image_paths text[] not null default '{}';
alter table public.transfer_posts drop constraint if exists transfer_posts_image_paths_check;
alter table public.transfer_posts add constraint transfer_posts_image_paths_check check (cardinality(image_paths) <= 4);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('transfer-images', 'transfer-images', false, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = false, file_size_limit = 5242880, allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

drop policy if exists "transfer images read" on storage.objects;
drop policy if exists "transfer images upload" on storage.objects;
drop policy if exists "transfer images delete" on storage.objects;

create policy "transfer images read" on storage.objects for select to authenticated
using (bucket_id = 'transfer-images' and exists (select 1 from public.transfer_posts t where t.id::text = (storage.foldername(name))[1]));

create policy "transfer images upload" on storage.objects for insert to authenticated
with check (bucket_id = 'transfer-images' and exists (select 1 from public.transfer_posts t where t.id::text = (storage.foldername(name))[1] and t.created_by = auth.uid()));

create policy "transfer images delete" on storage.objects for delete to authenticated
using (bucket_id = 'transfer-images' and (public.is_platform_admin() or exists (select 1 from public.transfer_posts t where t.id::text = (storage.foldername(name))[1] and t.created_by = auth.uid())));
