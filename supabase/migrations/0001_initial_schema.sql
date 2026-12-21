-- Fußball-Börse Deutschland: initiales Datenmodell für Supabase/PostgreSQL.
-- Vor Produktivbetrieb prüfen, Admin-Rolle ausschließlich serverseitig vergeben.

create extension if not exists pgcrypto;

create type public.club_status as enum ('pending', 'approved', 'rejected', 'suspended');
create type public.post_kind as enum ('opponent_needed', 'match_offered', 'reschedule_contact');
create type public.post_status as enum ('open', 'matched', 'closed', 'withdrawn');
create type public.membership_role as enum ('owner', 'manager', 'coach');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  phone text,
  created_at timestamptz not null default now()
);

create table public.clubs (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  association text,
  federal_state text not null,
  city text not null,
  postal_code text,
  website text,
  status public.club_status not null default 'pending',
  submitted_by uuid not null references auth.users(id),
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.club_memberships (
  club_id uuid not null references public.clubs(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role public.membership_role not null default 'coach',
  created_at timestamptz not null default now(),
  primary key (club_id, user_id)
);

-- Der erste Registrierende wird automatisch Vereinsinhaber.
create or replace function public.add_club_submitter_as_owner()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.club_memberships (club_id, user_id, role)
  values (new.id, new.submitted_by, 'owner')
  on conflict (club_id, user_id) do nothing;
  return new;
end;
$$;

create trigger on_club_created_add_owner
after insert on public.clubs
for each row execute function public.add_club_submitter_as_owner();

create table public.teams (
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null references public.clubs(id) on delete cascade,
  name text not null,
  age_group text not null,
  gender text,
  league_level text,
  created_at timestamptz not null default now()
);

create table public.match_posts (
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null references public.clubs(id) on delete cascade,
  team_id uuid not null references public.teams(id) on delete cascade,
  kind public.post_kind not null,
  status public.post_status not null default 'open',
  match_date date not null,
  kickoff time,
  home_away_preference text,
  venue_city text not null,
  federal_state text not null,
  max_distance_km integer check (max_distance_km is null or max_distance_km between 1 and 1000),
  notes text,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  expires_at timestamptz
);

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  post_id uuid references public.match_posts(id) on delete set null,
  club_a uuid not null references public.clubs(id) on delete cascade,
  club_b uuid not null references public.clubs(id) on delete cascade,
  created_at timestamptz not null default now(),
  check (club_a <> club_b)
);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references auth.users(id),
  body text not null check (char_length(body) between 1 and 5000),
  created_at timestamptz not null default now()
);

create index match_posts_search_idx on public.match_posts (status, match_date, federal_state, kind);
create index teams_club_idx on public.teams (club_id);
create index memberships_user_idx on public.club_memberships (user_id);

create or replace function public.is_club_member(target_club uuid)
returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.club_memberships m where m.club_id = target_club and m.user_id = auth.uid()); $$;

create or replace function public.is_club_manager(target_club uuid)
returns boolean language sql stable security definer set search_path = public
as $$ select exists (select 1 from public.club_memberships m where m.club_id = target_club and m.user_id = auth.uid() and m.role in ('owner','manager')); $$;

-- Admins erhalten ihre Rolle ausschließlich über vertrauenswürdige Server-/Dashboard-Prozesse
-- als app_metadata.claim 'platform_admin' = true; normale Nutzer dürfen app_metadata nicht ändern.
create or replace function public.is_platform_admin()
returns boolean language sql stable as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'platform_admin')::boolean, false);
$$;

alter table public.profiles enable row level security;
alter table public.clubs enable row level security;
alter table public.club_memberships enable row level security;
alter table public.teams enable row level security;
alter table public.match_posts enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;

create policy "profile self read" on public.profiles for select using (id = auth.uid() or public.is_platform_admin());
create policy "profile self insert" on public.profiles for insert with check (id = auth.uid());
create policy "profile self update" on public.profiles for update using (id = auth.uid()) with check (id = auth.uid());

create policy "clubs visible when approved or own submitter or admin" on public.clubs for select
using (status = 'approved' or submitted_by = auth.uid() or public.is_club_member(id) or public.is_platform_admin());
create policy "authenticated users submit club" on public.clubs for insert to authenticated with check (submitted_by = auth.uid() and status = 'pending');
create policy "club admin updates own club" on public.clubs for update to authenticated
using (public.is_club_manager(id) or public.is_platform_admin())
with check (public.is_platform_admin() or (public.is_club_manager(id) and status = 'approved'));

create policy "membership visible to club members or platform admin" on public.club_memberships for select
using (user_id = auth.uid() or public.is_club_member(club_id) or public.is_platform_admin());
create policy "club manager adds membership" on public.club_memberships for insert to authenticated
with check (public.is_club_manager(club_id) or public.is_platform_admin());
create policy "club manager removes membership" on public.club_memberships for delete to authenticated
using (public.is_club_manager(club_id) or public.is_platform_admin());

create policy "teams visible for approved clubs" on public.teams for select
using (exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved') or public.is_club_member(club_id) or public.is_platform_admin());
create policy "club managers manage teams" on public.teams for all to authenticated
using (public.is_club_manager(club_id) or public.is_platform_admin())
with check (public.is_club_manager(club_id) or public.is_platform_admin());

create policy "open posts visible; own club posts visible" on public.match_posts for select
using (status = 'open' or public.is_club_member(club_id) or public.is_platform_admin());
create policy "club members create posts" on public.match_posts for insert to authenticated
with check (public.is_club_member(club_id) and created_by = auth.uid());
create policy "club managers update posts" on public.match_posts for update to authenticated
using (public.is_club_member(club_id) or public.is_platform_admin())
with check (public.is_club_member(club_id) or public.is_platform_admin());

create policy "conversation participants read" on public.conversations for select to authenticated
using (public.is_club_member(club_a) or public.is_club_member(club_b) or public.is_platform_admin());
create policy "approved clubs create conversations" on public.conversations for insert to authenticated
with check (public.is_club_member(club_a) and (public.is_club_member(club_b) or exists (select 1 from public.clubs c where c.id = club_b and c.status = 'approved')));
create policy "conversation members read messages" on public.messages for select to authenticated
using (exists (select 1 from public.conversations c where c.id = conversation_id and (public.is_club_member(c.club_a) or public.is_club_member(c.club_b) or public.is_platform_admin())));
create policy "conversation members send messages" on public.messages for insert to authenticated
with check (sender_id = auth.uid() and exists (select 1 from public.conversations c where c.id = conversation_id and (public.is_club_member(c.club_a) or public.is_club_member(c.club_b))));
