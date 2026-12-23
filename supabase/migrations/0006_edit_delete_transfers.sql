-- Eigene Einträge ändern und löschen sowie der Transfermarkt.
-- Voraussetzung: Migrationen 0001 bis 0005 wurden bereits ausgeführt.

-- 1. Spielgesuche dürfen von Mitgliedern des Vereins (und Admins) gelöscht werden.
create policy "club members delete posts" on public.match_posts
for delete to authenticated
using (public.is_club_member(club_id) or public.is_platform_admin());

-- 2. Vereinsdaten ändern, ohne den Freigabestatus selbst bestimmen zu können.
--    Bei einer Namensänderung eines freigegebenen Vereins wird der Verein erneut geprüft.
create or replace function public.update_club_details(
  target_club uuid,
  new_name text,
  new_association text,
  new_federal_state text,
  new_city text,
  new_postal_code text,
  new_website text
)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  renamed boolean;
begin
  if not (public.is_club_manager(target_club) or public.is_platform_admin()) then
    raise exception 'Dafür fehlt dir die Berechtigung.';
  end if;
  if char_length(trim(coalesce(new_name, ''))) < 2
     or char_length(trim(coalesce(new_city, ''))) < 2
     or char_length(trim(coalesce(new_federal_state, ''))) < 2 then
    raise exception 'Bitte Vereinsname, Ort und Bundesland ausfüllen.';
  end if;

  select (lower(trim(c.name)) <> lower(trim(new_name))) into renamed
  from public.clubs c where c.id = target_club;
  if renamed is null then
    raise exception 'Verein nicht gefunden.';
  end if;

  update public.clubs c
  set name = trim(new_name),
      association = nullif(trim(coalesce(new_association, '')), ''),
      federal_state = trim(new_federal_state),
      city = trim(new_city),
      postal_code = nullif(trim(coalesce(new_postal_code, '')), ''),
      website = nullif(trim(coalesce(new_website, '')), ''),
      status = case
        when renamed and c.status = 'approved' and not public.is_platform_admin() then 'pending'::public.club_status
        else c.status
      end
  where c.id = target_club;
end;
$$;
revoke all on function public.update_club_details(uuid, text, text, text, text, text, text) from public, anon;
grant execute on function public.update_club_details(uuid, text, text, text, text, text, text) to authenticated;

-- 3. Transfermarkt: Spieler suchen einen Verein, Vereine suchen Spieler.
--    Ohne Namen und ohne feste Kontaktfelder; die Kontaktangabe ist freiwillig.
create type public.transfer_kind as enum ('player_seeks_club', 'club_seeks_player');

create table public.transfer_posts (
  id uuid primary key default gen_random_uuid(),
  kind public.transfer_kind not null,
  club_id uuid references public.clubs(id) on delete cascade,
  created_by uuid not null references auth.users(id) on delete cascade,
  playing_position text not null check (playing_position in ('Torwart', 'Abwehr', 'Mittelfeld', 'Angriff', 'Egal')),
  age_group text not null check (char_length(age_group) between 2 and 40),
  level text check (level is null or char_length(level) <= 60),
  federal_state text not null check (char_length(federal_state) between 2 and 40),
  city text not null check (char_length(city) between 2 and 80),
  description text check (description is null or char_length(description) <= 600),
  contact_info text check (contact_info is null or char_length(contact_info) <= 200),
  consent_confirmed boolean not null check (consent_confirmed),
  status text not null default 'open' check (status in ('open', 'closed')),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '90 days'),
  check (
    (kind = 'club_seeks_player' and club_id is not null)
    or (kind = 'player_seeks_club' and club_id is null)
  )
);
create index transfer_posts_search_idx on public.transfer_posts (status, expires_at, federal_state);

alter table public.transfer_posts enable row level security;

-- Nur angemeldete Nutzer sehen den Transfermarkt.
create policy "signed-in users read open transfers" on public.transfer_posts
for select to authenticated
using (
  created_by = auth.uid()
  or public.is_platform_admin()
  or (
    status = 'open' and expires_at > now()
    and (club_id is null or exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved'))
  )
);

create policy "create transfers" on public.transfer_posts
for insert to authenticated
with check (
  created_by = auth.uid()
  and (
    (kind = 'player_seeks_club' and club_id is null)
    or (
      kind = 'club_seeks_player' and club_id is not null
      and public.is_club_member(club_id)
      and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved')
    )
  )
);

create policy "update own transfers" on public.transfer_posts
for update to authenticated
using (created_by = auth.uid() or (club_id is not null and public.is_club_member(club_id)) or public.is_platform_admin())
with check (
  public.is_platform_admin()
  or (kind = 'player_seeks_club' and club_id is null and created_by = auth.uid())
  or (
    kind = 'club_seeks_player' and club_id is not null
    and public.is_club_member(club_id)
    and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved')
  )
);

create policy "delete own transfers" on public.transfer_posts
for delete to authenticated
using (created_by = auth.uid() or (club_id is not null and public.is_club_member(club_id)) or public.is_platform_admin());

-- 4. Transfer-Gesuche können gemeldet werden.
alter table public.reports drop constraint if exists reports_target_type_check;
alter table public.reports add constraint reports_target_type_check
  check (target_type in ('post', 'club', 'conversation', 'transfer'));
