
-- Hallen-Events: Hallenturniere, Gaudi-Turniere und Hallen-Testspiele verabreden.
create table public.hall_events (
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null references public.clubs(id) on delete cascade,
  created_by uuid references auth.users(id) on delete set null,
  title text not null check (char_length(title) between 2 and 80),
  kind text not null default 'Hallenturnier' check (kind in ('Hallenturnier', 'Gaudi-Turnier', 'Hallen-Testspiel')),
  age_group text check (age_group is null or char_length(age_group) <= 40),
  event_date date not null,
  start_time time not null,
  end_time time,
  venue text check (venue is null or char_length(venue) <= 100),
  federal_state text not null check (char_length(federal_state) between 2 and 40),
  city text not null check (char_length(city) between 2 and 80),
  postal_code text check (postal_code is null or postal_code ~ '^[0-9]{5}$'),
  team_slots smallint not null default 8 check (team_slots between 2 and 64),
  entry_fee numeric(7,2) not null default 0 check (entry_fee >= 0 and entry_fee <= 1000),
  description text check (description is null or char_length(description) <= 600),
  contact_info text check (contact_info is null or char_length(contact_info) <= 200),
  status text not null default 'open' check (status in ('open', 'closed')),
  created_at timestamptz not null default now()
);
create index hall_events_search_idx on public.hall_events (status, event_date, federal_state);
create index hall_events_club_idx on public.hall_events (club_id);
alter table public.hall_events enable row level security;

create policy "signed-in users read hall events" on public.hall_events
for select to authenticated
using (
  public.is_club_member(club_id) or public.is_platform_admin()
  or (status = 'open' and event_date >= current_date - 1
      and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved'))
);
create policy "club members create hall events" on public.hall_events
for insert to authenticated
with check (created_by = auth.uid() and public.is_club_member(club_id)
  and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved'));
create policy "club members update hall events" on public.hall_events
for update to authenticated
using (public.is_club_member(club_id) or public.is_platform_admin())
with check (public.is_platform_admin()
  or (public.is_club_member(club_id) and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved')));
create policy "club members delete hall events" on public.hall_events
for delete to authenticated
using (public.is_club_member(club_id) or public.is_platform_admin());
revoke all on public.hall_events from anon;

create table public.hall_event_teams (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.hall_events(id) on delete cascade,
  club_id uuid not null references public.clubs(id) on delete cascade,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (event_id, club_id)
);
create index hall_event_teams_event_idx on public.hall_event_teams (event_id);
alter table public.hall_event_teams enable row level security;

create policy "read event teams of visible events" on public.hall_event_teams
for select to authenticated
using (exists (select 1 from public.hall_events e where e.id = event_id));
create policy "club members register for events" on public.hall_event_teams
for insert to authenticated
with check (
  created_by = auth.uid() and public.is_club_member(club_id)
  and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved')
  and exists (select 1 from public.hall_events e where e.id = event_id and e.status = 'open' and e.event_date >= current_date)
  and (select count(*) from public.hall_event_teams t where t.event_id = hall_event_teams.event_id)
      < (select e.team_slots from public.hall_events e where e.id = hall_event_teams.event_id)
);
create policy "withdraw or remove event teams" on public.hall_event_teams
for delete to authenticated
using (
  public.is_club_member(club_id) or public.is_platform_admin()
  or exists (select 1 from public.hall_events e where e.id = event_id and public.is_club_member(e.club_id))
);
revoke all on public.hall_event_teams from anon;

alter table public.reports drop constraint if exists reports_target_type_check;
alter table public.reports add constraint reports_target_type_check
  check (target_type in ('post', 'club', 'conversation', 'transfer', 'pitch', 'event'));

-- Korrektur: Platzpruefung ueber Hilfsfunktion (vermeidet Rekursion)

create or replace function public.hall_event_has_room(target_event uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select (select count(*) from public.hall_event_teams t where t.event_id = target_event)
       < (select e.team_slots from public.hall_events e where e.id = target_event);
$$;
revoke all on function public.hall_event_has_room(uuid) from public, anon;
grant execute on function public.hall_event_has_room(uuid) to authenticated;
drop policy if exists "club members register for events" on public.hall_event_teams;
create policy "club members register for events" on public.hall_event_teams
for insert to authenticated
with check (
  created_by = auth.uid() and public.is_club_member(club_id)
  and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved')
  and exists (select 1 from public.hall_events e where e.id = event_id and e.status = 'open' and e.event_date >= current_date)
  and public.hall_event_has_room(event_id)
);
