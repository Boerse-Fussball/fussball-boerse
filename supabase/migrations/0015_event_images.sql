
-- Flyer und Bilder zu Hallen-Events: privater Speicher, nur fuer angemeldete Nutzer lesbar.
alter table public.hall_events add column if not exists image_paths text[] not null default '{}';
alter table public.hall_events drop constraint if exists hall_events_image_paths_check;
alter table public.hall_events add constraint hall_events_image_paths_check check (cardinality(image_paths) <= 4);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('event-images', 'event-images', false, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = false, file_size_limit = 5242880, allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

drop policy if exists "event images read" on storage.objects;
drop policy if exists "event images upload" on storage.objects;
drop policy if exists "event images delete" on storage.objects;

create policy "event images read" on storage.objects for select to authenticated
using (bucket_id = 'event-images' and exists (select 1 from public.hall_events e where e.id::text = (storage.foldername(name))[1]));

create policy "event images upload" on storage.objects for insert to authenticated
with check (bucket_id = 'event-images' and exists (select 1 from public.hall_events e where e.id::text = (storage.foldername(name))[1] and public.is_club_member(e.club_id)));

create policy "event images delete" on storage.objects for delete to authenticated
using (bucket_id = 'event-images' and (public.is_platform_admin() or exists (select 1 from public.hall_events e where e.id::text = (storage.foldername(name))[1] and public.is_club_member(e.club_id))));
