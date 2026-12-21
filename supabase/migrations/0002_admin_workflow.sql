-- Admin-Freigabe und zusätzliche Prüfungen für Fußball-Börse Deutschland.
-- Voraussetzung: Migration 0001 wurde ausgeführt.

-- Nur bestätigte Vereine dürfen öffentliche Spielgesuche erstellen.
drop policy if exists "club members create posts" on public.match_posts;
create policy "approved club members create posts" on public.match_posts
for insert to authenticated
with check (
  created_by = auth.uid()
  and public.is_club_member(club_id)
  and exists (
    select 1 from public.clubs c
    where c.id = club_id and c.status = 'approved'
  )
  and exists (
    select 1 from public.teams t
    where t.id = team_id and t.club_id = club_id
  )
);

-- Ein Verein darf nur dann eine Unterhaltung starten, wenn beide Vereine freigegeben sind.
drop policy if exists "approved clubs create conversations" on public.conversations;
create policy "approved clubs create conversations" on public.conversations
for insert to authenticated
with check (
  public.is_club_member(club_a)
  and exists (select 1 from public.clubs a where a.id = club_a and a.status = 'approved')
  and exists (select 1 from public.clubs b where b.id = club_b and b.status = 'approved')
);

-- Statusänderungen zentral und nachvollziehbar durch Admin-Funktionen.
create table if not exists public.club_reviews (
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null references public.clubs(id) on delete cascade,
  admin_id uuid not null references auth.users(id),
  decision public.club_status not null check (decision in ('approved','rejected','suspended')),
  note text,
  created_at timestamptz not null default now()
);
alter table public.club_reviews enable row level security;
create policy "platform admins read club reviews" on public.club_reviews
for select to authenticated using (public.is_platform_admin());

create or replace function public.review_club(
  target_club uuid,
  decision public.club_status,
  review_note text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_platform_admin() then
    raise exception 'Nur Plattform-Administratoren dürfen Vereine freischalten.';
  end if;
  if decision not in ('approved','rejected','suspended') then
    raise exception 'Ungültige Entscheidung.';
  end if;

  update public.clubs
  set status = decision,
      reviewed_by = auth.uid(),
      reviewed_at = now()
  where id = target_club;

  if not found then
    raise exception 'Verein nicht gefunden.';
  end if;

  insert into public.club_reviews (club_id, admin_id, decision, note)
  values (target_club, auth.uid(), decision, nullif(trim(review_note), ''));
end;
$$;

revoke all on function public.review_club(uuid, public.club_status, text) from public;
grant execute on function public.review_club(uuid, public.club_status, text) to authenticated;

-- Vereinsinhaber dürfen keine weiteren Inhaber-Rollen selbst vergeben.
drop policy if exists "club manager adds membership" on public.club_memberships;
create policy "club managers add non-owner membership" on public.club_memberships
for insert to authenticated
with check (
  (public.is_club_manager(club_id) and role in ('manager','coach'))
  or public.is_platform_admin()
);

comment on function public.review_club(uuid, public.club_status, text) is
'Admin-only Freigabe/Ablehnung/Sperrung eines Vereins mit Prüfprotokoll.';
