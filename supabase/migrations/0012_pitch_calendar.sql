-- Belegungskalender fuer Plaetze: belegte Stunden je Tag; alles andere im Zeitfenster gilt als frei.
alter table public.pitch_offers add column if not exists open_from smallint not null default 8 check (open_from between 0 and 23);
alter table public.pitch_offers add column if not exists open_to smallint not null default 22 check (open_to between 1 and 24);
alter table public.pitch_offers drop constraint if exists pitch_offers_open_window_check;
alter table public.pitch_offers add constraint pitch_offers_open_window_check check (open_to > open_from);

create table public.pitch_slots (
  id uuid primary key default gen_random_uuid(),
  pitch_id uuid not null references public.pitch_offers(id) on delete cascade,
  slot_date date not null,
  hour smallint not null check (hour between 0 and 23),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (pitch_id, slot_date, hour)
);
create index pitch_slots_lookup_idx on public.pitch_slots (pitch_id, slot_date);

alter table public.pitch_slots enable row level security;

create policy "signed-in users read slots of visible pitches" on public.pitch_slots
for select to authenticated
using (exists (select 1 from public.pitch_offers p where p.id = pitch_id));

create policy "club members mark slots" on public.pitch_slots
for insert to authenticated
with check (
  created_by = auth.uid()
  and exists (
    select 1 from public.pitch_offers p
    join public.clubs c on c.id = p.club_id
    where p.id = pitch_id and public.is_club_member(p.club_id) and c.status = 'approved'
  )
);

create policy "club members free slots" on public.pitch_slots
for delete to authenticated
using (
  public.is_platform_admin()
  or exists (select 1 from public.pitch_offers p where p.id = pitch_id and public.is_club_member(p.club_id))
);

revoke all on public.pitch_slots from anon;
