-- Tippspiel (nur Punkte und Ehre, keine Einsätze oder Preise). Ergebnisse von OpenLigaDB.

create extension if not exists http with schema extensions;
create extension if not exists pg_cron;

create table if not exists public.tip_matches (
  id integer primary key,
  season integer not null,
  matchday integer not null,
  kickoff timestamptz not null,
  team1 text not null,
  team2 text not null,
  goals1 integer,
  goals2 integer,
  finished boolean not null default false,
  updated_at timestamptz not null default now()
);
create index if not exists tip_matches_season_day on public.tip_matches (season, matchday);
alter table public.tip_matches enable row level security;
drop policy if exists "tip matches readable" on public.tip_matches;
create policy "tip matches readable" on public.tip_matches for select to authenticated using (true);

create or replace function public.tip_sync() returns integer
language plpgsql security definer set search_path = public, extensions as $$
declare
  season_no integer := extract(year from (now() - interval '6 months'))::integer;
  body jsonb; m jsonb; n integer := 0; res jsonb; r1 integer; r2 integer; fin boolean;
begin
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT', '40');
  select content::jsonb into body from extensions.http_get('https://api.openligadb.de/getmatchdata/bl1/' || season_no);
  if body is null or jsonb_typeof(body) <> 'array' then return 0; end if;
  for m in select * from jsonb_array_elements(body) loop
    fin := coalesce((m->>'matchIsFinished')::boolean, false);
    r1 := null; r2 := null;
    select (x->>'pointsTeam1')::integer, (x->>'pointsTeam2')::integer into r1, r2
      from jsonb_array_elements(coalesce(m->'matchResults', '[]'::jsonb)) x
      where (x->>'resultTypeID')::integer = 2 limit 1;
    insert into public.tip_matches (id, season, matchday, kickoff, team1, team2, goals1, goals2, finished, updated_at)
    values ((m->>'matchID')::integer, season_no, (m->'group'->>'groupOrderID')::integer, (m->>'matchDateTimeUTC')::timestamptz,
            coalesce(m->'team1'->>'shortName', m->'team1'->>'teamName'), coalesce(m->'team2'->>'shortName', m->'team2'->>'teamName'),
            case when fin then r1 end, case when fin then r2 end, fin and r1 is not null, now())
    on conflict (id) do update set kickoff = excluded.kickoff, matchday = excluded.matchday, team1 = excluded.team1, team2 = excluded.team2,
      goals1 = excluded.goals1, goals2 = excluded.goals2, finished = excluded.finished, updated_at = now();
    n := n + 1;
  end loop;
  return n;
end $$;
revoke all on function public.tip_sync() from public, anon, authenticated;
create extension if not exists http with schema extensions;
create extension if not exists pg_cron;

select cron.unschedule('tip_sync') where exists (select 1 from cron.job where jobname = 'tip_sync');
select cron.schedule('tip_sync', '*/15 * * * *', 'select public.tip_sync()');

create table if not exists public.tip_rounds (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 3 and 40),
  owner uuid not null references auth.users(id) on delete cascade,
  invite_code text not null unique default upper(substr(md5(random()::text || clock_timestamp()::text), 1, 6)),
  created_at timestamptz not null default now()
);
create table if not exists public.tip_members (
  round_id uuid not null references public.tip_rounds(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  nickname text not null check (char_length(nickname) between 2 and 20),
  joined_at timestamptz not null default now(),
  primary key (round_id, user_id)
);
create unique index if not exists tip_members_nick on public.tip_members (round_id, lower(nickname));
create table if not exists public.tip_picks (
  round_id uuid not null,
  user_id uuid not null,
  match_id integer not null references public.tip_matches(id) on delete cascade,
  g1 integer not null check (g1 between 0 and 20),
  g2 integer not null check (g2 between 0 and 20),
  updated_at timestamptz not null default now(),
  primary key (round_id, user_id, match_id),
  foreign key (round_id, user_id) references public.tip_members(round_id, user_id) on delete cascade
);

create or replace function public.is_tip_member(p_round uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.tip_members where round_id = p_round and user_id = auth.uid())
$$;
revoke all on function public.is_tip_member(uuid) from public, anon;
grant execute on function public.is_tip_member(uuid) to authenticated;

alter table public.tip_rounds enable row level security;
alter table public.tip_members enable row level security;
alter table public.tip_picks enable row level security;
revoke all on public.tip_rounds, public.tip_members, public.tip_picks from anon;

drop policy if exists "rounds read members" on public.tip_rounds;
create policy "rounds read members" on public.tip_rounds for select to authenticated using (public.is_tip_member(id));
drop policy if exists "rounds delete owner" on public.tip_rounds;
create policy "rounds delete owner" on public.tip_rounds for delete to authenticated using (owner = auth.uid());
drop policy if exists "members read same round" on public.tip_members;
create policy "members read same round" on public.tip_members for select to authenticated using (public.is_tip_member(round_id));
drop policy if exists "members leave" on public.tip_members;
create policy "members leave" on public.tip_members for delete to authenticated using (user_id = auth.uid());

drop policy if exists "picks read" on public.tip_picks;
create policy "picks read" on public.tip_picks for select to authenticated using (
  user_id = auth.uid() or (public.is_tip_member(round_id) and exists (select 1 from public.tip_matches m where m.id = match_id and m.kickoff <= now()))
);
drop policy if exists "picks insert" on public.tip_picks;
create policy "picks insert" on public.tip_picks for insert to authenticated with check (
  user_id = auth.uid() and public.is_tip_member(round_id) and exists (select 1 from public.tip_matches m where m.id = match_id and m.kickoff > now())
);
drop policy if exists "picks update" on public.tip_picks;
create policy "picks update" on public.tip_picks for update to authenticated
  using (user_id = auth.uid() and exists (select 1 from public.tip_matches m where m.id = match_id and m.kickoff > now()))
  with check (user_id = auth.uid() and exists (select 1 from public.tip_matches m where m.id = match_id and m.kickoff > now()));
drop policy if exists "picks delete" on public.tip_picks;
create policy "picks delete" on public.tip_picks for delete to authenticated using (
  user_id = auth.uid() and exists (select 1 from public.tip_matches m where m.id = match_id and m.kickoff > now())
);

create or replace function public.create_tip_round(p_name text, p_nickname text)
returns table (round_id uuid, invite_code text)
language plpgsql security definer set search_path = public as $$
declare rid uuid; code text;
begin
  if auth.uid() is null then raise exception 'Bitte melde dich an' using errcode = '42501'; end if;
  if (select count(*) from public.tip_rounds where owner = auth.uid()) >= 5 then
    raise exception 'Du kannst höchstens 5 Tipprunden anlegen' using errcode = 'P0001'; end if;
  insert into public.tip_rounds (name, owner) values (trim(p_name), auth.uid()) returning id, tip_rounds.invite_code into rid, code;
  insert into public.tip_members (round_id, user_id, nickname) values (rid, auth.uid(), trim(p_nickname));
  return query select rid, code;
end $$;
create or replace function public.join_tip_round(p_code text, p_nickname text) returns uuid
language plpgsql security definer set search_path = public as $$
declare rid uuid;
begin
  if auth.uid() is null then raise exception 'Bitte melde dich an' using errcode = '42501'; end if;
  select id into rid from public.tip_rounds where invite_code = upper(trim(p_code));
  if rid is null then raise exception 'Diesen Einladungscode gibt es nicht' using errcode = 'P0002'; end if;
  if (select count(*) from public.tip_members where round_id = rid) >= 200 then
    raise exception 'Die Tipprunde ist voll' using errcode = 'P0001'; end if;
  insert into public.tip_members (round_id, user_id, nickname) values (rid, auth.uid(), trim(p_nickname))
    on conflict (round_id, user_id) do nothing;
  return rid;
end $$;
revoke all on function public.create_tip_round(text, text), public.join_tip_round(text, text) from public, anon;
grant execute on function public.create_tip_round(text, text), public.join_tip_round(text, text) to authenticated;

create or replace function public.tip_ranking(p_round uuid, p_matchday integer default null)
returns table (pos bigint, nickname text, points integer, exact integer, tips integer)
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_tip_member(p_round) then raise exception 'Kein Zugriff' using errcode = '42501'; end if;
  return query
    with s as (
      select mem.user_id, mem.nickname,
        coalesce(sum(case
          when m.finished and p.g1 = m.goals1 and p.g2 = m.goals2 then 3
          when m.finished and m.goals1 <> m.goals2 and p.g1 - p.g2 = m.goals1 - m.goals2 then 2
          when m.finished and sign(p.g1 - p.g2) = sign(m.goals1 - m.goals2) then 1
          else 0 end), 0)::integer as pts,
        count(*) filter (where m.finished and p.g1 = m.goals1 and p.g2 = m.goals2)::integer as ex,
        count(p.match_id)::integer as tp
      from public.tip_members mem
      left join public.tip_picks p on p.round_id = mem.round_id and p.user_id = mem.user_id
      left join public.tip_matches m on m.id = p.match_id and (p_matchday is null or m.matchday = p_matchday)
      where mem.round_id = p_round and (p.match_id is null or m.id is not null)
      group by mem.user_id, mem.nickname)
    select rank() over (order by s.pts desc, s.ex desc), s.nickname, s.pts, s.ex, s.tp from s order by 1, 2;
end $$;
revoke all on function public.tip_ranking(uuid, integer) from public, anon;
grant execute on function public.tip_ranking(uuid, integer) to authenticated;
