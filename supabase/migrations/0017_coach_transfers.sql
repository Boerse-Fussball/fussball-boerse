-- Trainer suchen Verein: neue Gesuchsart im Transfermarkt.
alter type public.transfer_kind add value if not exists 'coach_seeks_club';

alter table public.transfer_posts drop constraint if exists transfer_posts_check;
alter table public.transfer_posts add constraint transfer_posts_check check (
  (kind = 'club_seeks_player' and club_id is not null)
  or (kind in ('player_seeks_club', 'coach_seeks_club') and club_id is null)
);

drop policy if exists "create transfers" on public.transfer_posts;
create policy "create transfers" on public.transfer_posts for insert to authenticated
with check (
  created_by = auth.uid() and (
    (kind in ('player_seeks_club', 'coach_seeks_club') and club_id is null)
    or (kind = 'club_seeks_player' and club_id is not null and public.is_club_member(club_id)
        and exists (select 1 from public.clubs c where c.id = transfer_posts.club_id and c.status = 'approved'))
  )
);

drop policy if exists "update own transfers" on public.transfer_posts;
create policy "update own transfers" on public.transfer_posts for update to authenticated
using (created_by = auth.uid() or (club_id is not null and public.is_club_member(club_id)) or public.is_platform_admin())
with check (
  public.is_platform_admin()
  or (kind in ('player_seeks_club', 'coach_seeks_club') and club_id is null and created_by = auth.uid())
  or (kind = 'club_seeks_player' and club_id is not null and public.is_club_member(club_id)
      and exists (select 1 from public.clubs c where c.id = transfer_posts.club_id and c.status = 'approved'))
);
