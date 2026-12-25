
do $$ begin
  if not exists (select 1 from pg_type where typname='aushilfe_kind') then
    create type public.aushilfe_kind as enum ('referee','helper','player_needed','player_offered');
  end if;
end $$;
create table if not exists public.aushilfen (
  id uuid primary key default gen_random_uuid(),
  club_id uuid not null references public.clubs(id) on delete cascade,
  kind public.aushilfe_kind not null,
  sport text not null default 'Fußball',
  match_date date not null,
  kickoff time,
  city text check (city is null or char_length(city) <= 80),
  note text check (note is null or char_length(note) <= 300),
  status text not null default 'open' check (status in ('open','closed')),
  created_by uuid not null default auth.uid(),
  created_at timestamptz not null default now()
);
create index if not exists aushilfen_open_idx on public.aushilfen (status, match_date);
alter table public.aushilfen enable row level security;
drop policy if exists "aushilfen lesen" on public.aushilfen;
create policy "aushilfen lesen" on public.aushilfen for select using (
  (status = 'open' and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved'))
  or public.is_club_member(club_id) or public.is_platform_admin());
drop policy if exists "aushilfen anlegen" on public.aushilfen;
create policy "aushilfen anlegen" on public.aushilfen for insert to authenticated with check (
  created_by = auth.uid() and public.is_club_member(club_id)
  and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved'));
drop policy if exists "aushilfen aendern" on public.aushilfen;
create policy "aushilfen aendern" on public.aushilfen for update to authenticated
  using (public.is_club_member(club_id) or public.is_platform_admin()) with check (public.is_club_member(club_id) or public.is_platform_admin());
drop policy if exists "aushilfen loeschen" on public.aushilfen;
create policy "aushilfen loeschen" on public.aushilfen for delete to authenticated using (public.is_club_member(club_id) or public.is_platform_admin());
revoke all on public.aushilfen from anon, authenticated;
grant select on public.aushilfen to anon, authenticated;
grant insert (club_id, kind, sport, match_date, kickoff, city, note) on public.aushilfen to authenticated;
grant update (status, match_date, kickoff, city, note) on public.aushilfen to authenticated;
grant delete on public.aushilfen to authenticated;


create table if not exists public.merkliste (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  post_id uuid not null references public.match_posts(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);
alter table public.merkliste enable row level security;
drop policy if exists "merkliste eigene" on public.merkliste;
create policy "merkliste eigene" on public.merkliste for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
revoke all on public.merkliste from anon, authenticated;
grant select, delete on public.merkliste to authenticated;
grant insert (post_id) on public.merkliste to authenticated;


alter table public.tip_matches add column if not exists league text not null default 'bl1';
grant select (league) on public.tip_matches to anon, authenticated;
drop function if exists public.tip_ranking(uuid, integer);
create or replace function public.tip_ranking(p_round uuid, p_matchday integer default null, p_league text default null)
returns table(pos bigint, nickname text, points integer, exact integer, tips integer)
language plpgsql stable security definer set search_path to 'public' as $$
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
      left join public.tip_matches m on m.id = p.match_id
        and (p_matchday is null or m.matchday = p_matchday)
        and (p_league is null or m.league = p_league or m.round_id is not null)
      where mem.round_id = p_round and (p.match_id is null or m.id is not null)
      group by mem.user_id, mem.nickname)
    select rank() over (order by s.pts desc, s.ex desc), s.nickname, s.pts, s.ex, s.tp from s order by 1, 2;
end $$;
revoke all on function public.tip_ranking(uuid, integer, text) from public, anon;
grant execute on function public.tip_ranking(uuid, integer, text) to authenticated;


create or replace function public.tip_sync()
returns integer language plpgsql security definer set search_path to 'public', 'extensions' as $$
declare
  season_no integer := extract(year from (now() - interval '6 months'))::integer;
  body jsonb; m jsonb; n integer := 0; r1 integer; r2 integer; fin boolean; lg text;
begin
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT', '40');
  foreach lg in array array['bl1','bl2'] loop
    begin
      select content::jsonb into body from extensions.http_get('https://api.openligadb.de/getmatchdata/' || lg || '/' || season_no);
    exception when others then body := null;
    end;
    if body is null or jsonb_typeof(body) <> 'array' then continue; end if;
    for m in select * from jsonb_array_elements(body) loop
      fin := coalesce((m->>'matchIsFinished')::boolean, false);
      r1 := null; r2 := null;
      select (x->>'pointsTeam1')::integer, (x->>'pointsTeam2')::integer into r1, r2
        from jsonb_array_elements(coalesce(m->'matchResults', '[]'::jsonb)) x
        where (x->>'resultTypeID')::integer = 2 limit 1;
      insert into public.tip_matches (id, season, matchday, kickoff, team1, team2, goals1, goals2, finished, updated_at, league)
      values ((m->>'matchID')::integer, season_no, (m->'group'->>'groupOrderID')::integer, (m->>'matchDateTimeUTC')::timestamptz,
              coalesce(m->'team1'->>'shortName', m->'team1'->>'teamName'), coalesce(m->'team2'->>'shortName', m->'team2'->>'teamName'),
              case when fin then r1 end, case when fin then r2 end, fin and r1 is not null, now(), lg)
      on conflict (id) do update set kickoff = excluded.kickoff, matchday = excluded.matchday, team1 = excluded.team1, team2 = excluded.team2,
        goals1 = excluded.goals1, goals2 = excluded.goals2, finished = excluded.finished, updated_at = now(), league = excluded.league;
      n := n + 1;
    end loop;
  end loop;
  return n;
end $$;
create or replace function public.tip_remind()
returns integer language plpgsql security definer set search_path to 'public' as $$
declare n integer;
begin
  with due as (
    select mem.user_id, mem.round_id, rd.name as rname, count(distinct m.id) as cnt
    from public.tip_members mem
    join public.tip_rounds rd on rd.id = mem.round_id
    join public.tip_matches m on m.round_id is null and m.finished = false and m.kickoff > now() and m.kickoff < now() + interval '24 hours'
    left join public.tip_picks p on p.round_id = mem.round_id and p.user_id = mem.user_id and p.match_id = m.id
    where p.match_id is null
    group by mem.user_id, mem.round_id, rd.name),
  ins as (
    insert into public.notifications (user_id, kind, title, body, ref_id)
    select d.user_id, 'tip_reminder', 'Tipps fehlen noch', 'In "' || d.rname || '" fehlen dir ' || d.cnt || ' Tipps für Spiele in den nächsten 24 Stunden.', d.round_id
    from due d
    where not exists (select 1 from public.notifications x where x.user_id = d.user_id and x.kind = 'tip_reminder' and x.ref_id = d.round_id and x.created_at > now() - interval '20 hours')
    returning 1)
  select count(*) into n from ins;
  return n;
end $$;
revoke all on function public.tip_remind() from public, anon, authenticated;


create or replace function public.admin_overview()
returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare j jsonb;
begin
  if not public.is_platform_admin() then raise exception 'Kein Zugriff' using errcode = '42501'; end if;
  select jsonb_build_object(
    'users', (select count(*) from auth.users),
    'clubs', (select coalesce(jsonb_object_agg(status::text, c), '{}'::jsonb) from (select status, count(*) c from public.clubs group by status) x),
    'posts', (select coalesce(jsonb_object_agg(status::text, c), '{}'::jsonb) from (select status, count(*) c from public.match_posts group by status) x),
    'requests', (select coalesce(jsonb_object_agg(status::text, c), '{}'::jsonb) from (select status, count(*) c from public.match_requests group by status) x),
    'aushilfen_open', (select count(*) from public.aushilfen where status = 'open'),
    'tip_rounds', (select count(*) from public.tip_rounds),
    'tip_members', (select count(*) from public.tip_members),
    'posts_per_day', (select coalesce(jsonb_agg(jsonb_build_object('day', d::date, 'n', (select count(*) from public.match_posts p where p.created_at::date = d::date)) order by d), '[]'::jsonb)
                      from generate_series(current_date - 13, current_date, interval '1 day') d)
  ) into j;
  return j;
end $$;
revoke all on function public.admin_overview() from public, anon;
grant execute on function public.admin_overview() to authenticated;

select cron.schedule('tip_remind', '7 */6 * * *', 'select public.tip_remind()');
