-- Sicherheitshärtung für Fußball-Börse Deutschland.
-- Voraussetzung: Migrationen 0001, 0002 und 0003 wurden bereits ausgeführt.

-- 1. Admin-Prüfung ohne Cast-Fehler bei unerwarteten Werten im Token.
create or replace function public.is_platform_admin()
returns boolean language sql stable as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'platform_admin') = 'true', false);
$$;

create or replace function public.is_club_owner(target_club uuid)
returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.club_memberships m where m.club_id = target_club and m.user_id = auth.uid() and m.role = 'owner'); $$;

-- 2. Mitgliedschaften: Inhaber können nicht mehr von Managern entfernt werden.
--    Inhaber vergeben Manager- und Trainerrollen, Manager nur Trainerrollen.
drop policy if exists "club manager removes membership" on public.club_memberships;
create policy "remove non-owner memberships" on public.club_memberships
for delete to authenticated
using (
  public.is_platform_admin()
  or (role <> 'owner' and user_id = auth.uid())
  or (role <> 'owner' and public.is_club_owner(club_id))
  or (role = 'coach' and public.is_club_manager(club_id))
);

drop policy if exists "club managers add non-owner membership" on public.club_memberships;
create policy "add memberships by role" on public.club_memberships
for insert to authenticated
with check (
  public.is_platform_admin()
  or (role = 'coach' and public.is_club_manager(club_id))
  or (role = 'manager' and public.is_club_owner(club_id))
);

-- 3. Spielgesuche: öffentlich nur von freigegebenen Vereinen; Änderungen nur durch freigegebene Vereine.
drop policy if exists "open posts visible; own club posts visible" on public.match_posts;
create policy "open posts of approved clubs, own posts, admin" on public.match_posts
for select
using (
  (status = 'open' and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved'))
  or public.is_club_member(club_id)
  or public.is_platform_admin()
);

drop policy if exists "club managers update posts" on public.match_posts;
create policy "approved club members update posts" on public.match_posts
for update to authenticated
using (
  public.is_platform_admin()
  or (public.is_club_member(club_id) and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved'))
)
with check (
  public.is_platform_admin()
  or (
    public.is_club_member(club_id)
    and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved')
    and exists (select 1 from public.teams t where t.id = team_id and t.club_id = club_id)
  )
);

-- 4. Mannschaften nur nach Freigabe des Vereins verwalten.
drop policy if exists "club managers manage teams" on public.teams;
create policy "managers of approved clubs manage teams" on public.teams
for all to authenticated
using (
  public.is_platform_admin()
  or (public.is_club_manager(club_id) and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved'))
)
with check (
  public.is_platform_admin()
  or (public.is_club_manager(club_id) and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved'))
);

-- 5. Unterhaltungen: Gesuch muss zum Gegenüber gehören, keine doppelten Unterhaltungen.
drop policy if exists "approved clubs create conversations" on public.conversations;
create policy "approved clubs create conversations" on public.conversations
for insert to authenticated
with check (
  public.is_club_member(club_a)
  and exists (select 1 from public.clubs a where a.id = club_a and a.status = 'approved')
  and exists (select 1 from public.clubs b where b.id = club_b and b.status = 'approved')
  and (post_id is null or exists (select 1 from public.match_posts p where p.id = post_id and p.club_id = club_b))
);

create unique index if not exists conversations_pair_post_uidx on public.conversations (
  least(club_a, club_b),
  greatest(club_a, club_b),
  coalesce(post_id, '00000000-0000-0000-0000-000000000000'::uuid)
);

-- 6. Nachrichten nur zwischen freigegebenen Vereinen (gesperrte Vereine verstummen).
drop policy if exists "conversation members send messages" on public.messages;
create policy "approved conversation members send messages" on public.messages
for insert to authenticated
with check (
  sender_id = auth.uid()
  and exists (
    select 1 from public.conversations c
    where c.id = conversation_id
      and (public.is_club_member(c.club_a) or public.is_club_member(c.club_b))
      and exists (select 1 from public.clubs a where a.id = c.club_a and a.status = 'approved')
      and exists (select 1 from public.clubs b where b.id = c.club_b and b.status = 'approved')
  )
);

-- 7. Vereinsanträge: keine gefälschten Prüfvermerke, höchstens 3 offene Anträge je Nutzer.
create or replace function public.my_pending_club_count()
returns integer language sql stable security definer set search_path = public
as $$ select count(*)::integer from public.clubs x where x.submitted_by = auth.uid() and x.status = 'pending'; $$;

revoke all on function public.my_pending_club_count() from public, anon;
grant execute on function public.my_pending_club_count() to authenticated;

drop policy if exists "authenticated users submit club" on public.clubs;
create policy "authenticated users submit club" on public.clubs
for insert to authenticated
with check (
  submitted_by = auth.uid()
  and status = 'pending'
  and reviewed_by is null
  and reviewed_at is null
  and public.my_pending_club_count() < 3
);

-- 8. Kontolöschung (DSGVO): Verweise auf Nutzer werden beim Löschen auf NULL gesetzt statt zu blockieren.
alter table public.clubs alter column submitted_by drop not null;
alter table public.clubs drop constraint if exists clubs_submitted_by_fkey;
alter table public.clubs add constraint clubs_submitted_by_fkey
  foreign key (submitted_by) references auth.users(id) on delete set null;
alter table public.clubs drop constraint if exists clubs_reviewed_by_fkey;
alter table public.clubs add constraint clubs_reviewed_by_fkey
  foreign key (reviewed_by) references auth.users(id) on delete set null;

alter table public.match_posts alter column created_by drop not null;
alter table public.match_posts drop constraint if exists match_posts_created_by_fkey;
alter table public.match_posts add constraint match_posts_created_by_fkey
  foreign key (created_by) references auth.users(id) on delete set null;

alter table public.messages alter column sender_id drop not null;
alter table public.messages drop constraint if exists messages_sender_id_fkey;
alter table public.messages add constraint messages_sender_id_fkey
  foreign key (sender_id) references auth.users(id) on delete set null;

alter table public.club_reviews alter column admin_id drop not null;
alter table public.club_reviews drop constraint if exists club_reviews_admin_id_fkey;
alter table public.club_reviews add constraint club_reviews_admin_id_fkey
  foreign key (admin_id) references auth.users(id) on delete set null;

-- 9. Nutzer-IDs der Antragsteller und Prüfer sind nicht mehr öffentlich lesbar.
--    Die App muss bei Vereinen die Spalten ausdrücklich auflisten (kein select *).
revoke select on public.clubs from anon, authenticated;
grant select (id, name, association, federal_state, city, postal_code, website, status, reviewed_at, created_at)
  on public.clubs to anon, authenticated;

-- 10. Admin-Liste mit Antragsteller-Angaben (nur für Plattform-Admins).
create or replace function public.admin_list_clubs(filter_status public.club_status default 'pending')
returns table (
  id uuid, name text, association text, federal_state text, city text, postal_code text,
  website text, status public.club_status, created_at timestamptz,
  submitted_by uuid, submitter_name text, submitter_email text
)
language plpgsql stable security definer set search_path = public
as $$
#variable_conflict use_column
begin
  if not public.is_platform_admin() then
    raise exception 'Nur Plattform-Administratoren dürfen diese Liste abrufen.';
  end if;
  return query
    select c.id, c.name, c.association, c.federal_state, c.city, c.postal_code,
           c.website, c.status, c.created_at,
           c.submitted_by, p.display_name, u.email::text
    from public.clubs c
    left join public.profiles p on p.id = c.submitted_by
    left join auth.users u on u.id = c.submitted_by
    where c.status = filter_status
    order by c.created_at;
end;
$$;

revoke all on function public.admin_list_clubs(public.club_status) from public, anon;
grant execute on function public.admin_list_clubs(public.club_status) to authenticated;

-- 11. review_club ist für anonyme Aufrufer nicht mehr ausführbar.
revoke execute on function public.review_club(uuid, public.club_status, text) from anon;
