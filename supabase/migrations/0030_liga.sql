
create table if not exists public.league_fixtures(
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null references public.clubs(id) on delete cascade,
  sport text not null default 'Fußball',
  league text not null check (char_length(league) between 2 and 80),
  kickoff timestamptz not null,
  home_team text not null check (char_length(home_team) between 2 and 60),
  away_team text not null check (char_length(away_team) between 2 and 60),
  venue text check (venue is null or char_length(venue)<=120),
  goals_home smallint check (goals_home between 0 and 99),
  goals_away smallint check (goals_away between 0 and 99),
  created_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  check ((goals_home is null) = (goals_away is null)),
  check (lower(home_team)<>lower(away_team))
);
create unique index if not exists league_fixtures_unique on public.league_fixtures
 (lower(league),lower(home_team),lower(away_team),((kickoff at time zone 'Europe/Berlin')::date));
create index if not exists league_fixtures_league on public.league_fixtures(lower(league),kickoff);
alter table public.league_fixtures enable row level security;
create policy "liga lesen" on public.league_fixtures for select using (
  exists(select 1 from public.clubs c where c.id=league_fixtures.club_id and c.status='approved') or public.is_club_member(club_id) or public.is_platform_admin());
create policy "liga anlegen" on public.league_fixtures for insert to authenticated with check (
  created_by=auth.uid() and public.is_club_member(club_id) and exists(select 1 from public.clubs c where c.id=club_id and c.status='approved'));
create policy "liga aendern" on public.league_fixtures for update to authenticated using (public.is_club_member(club_id)) with check (public.is_club_member(club_id));
create policy "liga loeschen" on public.league_fixtures for delete to authenticated using (public.is_club_member(club_id) or public.is_platform_admin());
grant select on public.league_fixtures to anon, authenticated;
grant insert, update, delete on public.league_fixtures to authenticated;

create or replace function public.league_list()
returns table(league text, games bigint, next_kickoff timestamptz)
language sql stable security invoker set search_path=public as $$
  select min(f.league), count(*), min(f.kickoff) filter (where f.kickoff>=now())
  from league_fixtures f group by lower(f.league) order by min(f.league);
$$;
create or replace function public.league_table(p_league text)
returns table(team text, played int, won int, drawn int, lost int, gf int, ga int, points int)
language sql stable security invoker set search_path=public as $$
  with g as (
    select home_team t, goals_home a, goals_away b from league_fixtures where lower(league)=lower(p_league) and goals_home is not null
    union all
    select away_team, goals_away, goals_home from league_fixtures where lower(league)=lower(p_league) and goals_home is not null)
  select min(t), count(*)::int, count(*) filter(where a>b)::int, count(*) filter(where a=b)::int, count(*) filter(where a<b)::int,
    sum(a)::int, sum(b)::int, (3*count(*) filter(where a>b)+count(*) filter(where a=b))::int
  from g group by lower(t) order by 8 desc, (sum(a)-sum(b)) desc, sum(a) desc, 1;
$$;
grant execute on function public.league_list(), public.league_table(text) to anon, authenticated;
