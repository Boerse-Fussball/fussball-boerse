-- Verein sucht Trainer; eigene Tippspiel-Spiele; öffentliche Bundesliga-Sicht.
alter type public.transfer_kind add value if not exists 'club_seeks_coach';

alter table public.transfer_posts drop constraint if exists transfer_posts_check;
alter table public.transfer_posts add constraint transfer_posts_check check (
  (kind in ('club_seeks_player', 'club_seeks_coach') and club_id is not null)
  or (kind in ('player_seeks_club', 'coach_seeks_club') and club_id is null)
);
drop policy if exists "create transfers" on public.transfer_posts;
create policy "create transfers" on public.transfer_posts for insert to authenticated
with check (
  created_by = auth.uid() and (
    (kind in ('player_seeks_club', 'coach_seeks_club') and club_id is null)
    or (kind in ('club_seeks_player', 'club_seeks_coach') and club_id is not null and public.is_club_member(club_id)
        and exists (select 1 from public.clubs c where c.id = transfer_posts.club_id and c.status = 'approved'))
  )
);
drop policy if exists "update own transfers" on public.transfer_posts;
create policy "update own transfers" on public.transfer_posts for update to authenticated
using (created_by = auth.uid() or (club_id is not null and public.is_club_member(club_id)) or public.is_platform_admin())
with check (
  public.is_platform_admin()
  or (kind in ('player_seeks_club', 'coach_seeks_club') and club_id is null and created_by = auth.uid())
  or (kind in ('club_seeks_player', 'club_seeks_coach') and club_id is not null and public.is_club_member(club_id)
      and exists (select 1 from public.clubs c where c.id = transfer_posts.club_id and c.status = 'approved'))
);

-- Tippspiel: eigene Spiele je Runde (regional), öffentliche Bundesliga-Lesesicht
create sequence if not exists public.tip_custom_id_seq start 1000000000;
alter table public.tip_matches add column if not exists round_id uuid references public.tip_rounds(id) on delete cascade;
alter table public.tip_matches alter column id set default nextval('public.tip_custom_id_seq');
alter table public.tip_matches drop constraint if exists tip_matches_custom_check;
alter table public.tip_matches add constraint tip_matches_custom_check check (round_id is null or (season = 0 and matchday = 0));
alter table public.tip_matches add constraint tip_matches_team_len check (char_length(team1) between 1 and 40 and char_length(team2) between 1 and 40);

drop policy if exists "tip matches readable" on public.tip_matches;
create policy "tip matches readable" on public.tip_matches for select to authenticated using (round_id is null or public.is_tip_member(round_id));
drop policy if exists "tip matches public" on public.tip_matches;
create policy "tip matches public" on public.tip_matches for select to anon using (round_id is null);
grant select on public.tip_matches to anon;

drop policy if exists "owner adds custom matches" on public.tip_matches;
create policy "owner adds custom matches" on public.tip_matches for insert to authenticated
  with check (round_id is not null and season = 0 and matchday = 0 and exists (select 1 from public.tip_rounds r where r.id = round_id and r.owner = auth.uid())
    and (select count(*) from public.tip_matches x where x.round_id = tip_matches.round_id) < 300);
drop policy if exists "owner sets results" on public.tip_matches;
create policy "owner sets results" on public.tip_matches for update to authenticated
  using (round_id is not null and exists (select 1 from public.tip_rounds r where r.id = round_id and r.owner = auth.uid()))
  with check (round_id is not null and kickoff <= now() and exists (select 1 from public.tip_rounds r where r.id = round_id and r.owner = auth.uid()));
drop policy if exists "owner deletes custom matches" on public.tip_matches;
create policy "owner deletes custom matches" on public.tip_matches for delete to authenticated
  using (round_id is not null and exists (select 1 from public.tip_rounds r where r.id = round_id and r.owner = auth.uid()));
revoke insert, update, delete on public.tip_matches from authenticated, anon;
grant insert (round_id, season, matchday, kickoff, team1, team2) on public.tip_matches to authenticated;
grant update (goals1, goals2, finished) on public.tip_matches to authenticated;
grant delete on public.tip_matches to authenticated;
