-- Platzboerse: Vereine bieten ihren Platz (z. B. Kunstrasen im Winter) zu einem Stundenpreis an.
-- Die App vermittelt nur den Kontakt; Vertrag und Bezahlung laufen direkt zwischen den Vereinen.
create table public.pitch_offers (
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null references public.clubs(id) on delete cascade,
  created_by uuid references auth.users(id) on delete set null,
  title text not null check (char_length(title) between 2 and 80),
  surface text not null default 'Kunstrasen' check (surface in ('Kunstrasen', 'Naturrasen', 'Hartplatz', 'Halle', 'Sonstiges')),
  pitch_size text check (pitch_size is null or pitch_size in ('Großfeld', 'Halbfeld', 'Kleinfeld')),
  price_per_hour numeric(7,2) not null check (price_per_hour >= 0 and price_per_hour <= 2000),
  federal_state text not null check (char_length(federal_state) between 2 and 40),
  city text not null check (char_length(city) between 2 and 80),
  postal_code text check (postal_code is null or postal_code ~ '^[0-9]{5}$'),
  available_times text check (available_times is null or char_length(available_times) <= 300),
  floodlight boolean not null default false,
  changing_rooms boolean not null default false,
  description text check (description is null or char_length(description) <= 600),
  contact_info text check (contact_info is null or char_length(contact_info) <= 200),
  status text not null default 'open' check (status in ('open', 'closed')),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '120 days')
);
create index pitch_offers_search_idx on public.pitch_offers (status, expires_at, federal_state);
create index pitch_offers_club_idx on public.pitch_offers (club_id);

alter table public.pitch_offers enable row level security;

create policy "signed-in users read open pitches" on public.pitch_offers
for select to authenticated
using (
  public.is_club_member(club_id)
  or public.is_platform_admin()
  or (
    status = 'open' and expires_at > now()
    and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved')
  )
);

create policy "club members create pitches" on public.pitch_offers
for insert to authenticated
with check (
  created_by = auth.uid()
  and public.is_club_member(club_id)
  and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved')
);

create policy "club members update pitches" on public.pitch_offers
for update to authenticated
using (public.is_club_member(club_id) or public.is_platform_admin())
with check (
  public.is_platform_admin()
  or (public.is_club_member(club_id) and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved'))
);

create policy "club members delete pitches" on public.pitch_offers
for delete to authenticated
using (public.is_club_member(club_id) or public.is_platform_admin());

revoke all on public.pitch_offers from anon;

-- Unterhaltungen koennen sich auf einen Platz beziehen.
alter table public.conversations add column if not exists pitch_id uuid references public.pitch_offers(id) on delete set null;

-- Plaetze koennen gemeldet werden.
alter table public.reports drop constraint if exists reports_target_type_check;
alter table public.reports add constraint reports_target_type_check
  check (target_type in ('post', 'club', 'conversation', 'transfer', 'pitch'));
