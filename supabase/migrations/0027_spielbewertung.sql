-- Spielbewertung: Pünktlichkeit und Fairness nach einem vereinbarten Spiel.
create table public.match_ratings (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.match_requests(id) on delete cascade,
  rater_club uuid not null references public.clubs(id) on delete cascade,
  rated_club uuid not null references public.clubs(id) on delete cascade,
  punctual smallint not null check (punctual between 1 and 5),
  fair smallint not null check (fair between 1 and 5),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  unique (request_id, rater_club),
  check (rater_club <> rated_club)
);
create index match_ratings_rated_idx on public.match_ratings (rated_club);
alter table public.match_ratings enable row level security;
revoke all on public.match_ratings from anon, authenticated;

-- Bewerten: nur Mitglieder eines beteiligten Vereins, nur nach dem Spieltag, nur einmal je Verein.
create or replace function public.rate_match(p_request uuid, p_club uuid, p_punctual int, p_fair int) returns void
language plpgsql security definer set search_path = public as $$
declare rq public.match_requests; po public.match_posts; other uuid;
begin
  if auth.uid() is null then raise exception 'Bitte melde dich an' using errcode = '42501'; end if;
  if p_punctual not between 1 and 5 or p_fair not between 1 and 5 then raise exception 'Bitte 1 bis 5 Sterne vergeben' using errcode = 'P0001'; end if;
  if not public.is_club_member(p_club) then raise exception 'Das ist nicht dein Verein' using errcode = '42501'; end if;
  select * into rq from public.match_requests where id = p_request and status = 'accepted';
  if rq.id is null then raise exception 'Dieses Spiel wurde nicht vereinbart' using errcode = 'P0001'; end if;
  select * into po from public.match_posts where id = rq.post_id;
  if po.match_date > current_date then raise exception 'Bewerten kannst du erst nach dem Spieltag' using errcode = 'P0001'; end if;
  if p_club = po.club_id then other := rq.from_club;
  elsif p_club = rq.from_club then other := po.club_id;
  else raise exception 'Dein Verein war an diesem Spiel nicht beteiligt' using errcode = '42501'; end if;
  begin
    insert into public.match_ratings (request_id, rater_club, rated_club, punctual, fair, created_by)
    values (p_request, p_club, other, p_punctual, p_fair, auth.uid());
  exception when unique_violation then
    raise exception 'Dieses Spiel hast du schon bewertet' using errcode = 'P0001';
  end;
end $$;
revoke all on function public.rate_match(uuid, uuid, int, int) from public, anon;
grant execute on function public.rate_match(uuid, uuid, int, int) to authenticated;

-- Offene Bewertungen für meine Vereine (Spieltag vorbei, höchstens 90 Tage her).
create or replace function public.my_rateable_matches() returns table (
  request_id uuid, my_club uuid, my_club_name text, other_club uuid, other_club_name text, match_date date, kickoff time)
language sql stable security definer set search_path = public as $$
  with m as (
    select r.id as rid, po.club_id as c1, r.from_club as c2, po.match_date as d, po.kickoff as k
    from public.match_requests r join public.match_posts po on po.id = r.post_id
    where r.status = 'accepted' and po.match_date <= current_date and po.match_date >= current_date - 90
  ), s as (
    select rid, c1 as mine, c2 as other, d, k from m union all select rid, c2, c1, d, k from m
  )
  select s.rid, s.mine, a.name, s.other, b.name, s.d, s.k
  from s join public.clubs a on a.id = s.mine join public.clubs b on b.id = s.other
  where public.is_club_member(s.mine) and a.status = 'approved'
    and not exists (select 1 from public.match_ratings x where x.request_id = s.rid and x.rater_club = s.mine)
  order by s.d desc;
$$;
revoke all on function public.my_rateable_matches() from public, anon;
grant execute on function public.my_rateable_matches() to authenticated;

-- Öffentliche Zusammenfassung: Durchschnitte erst ab 3 Bewertungen, Siegel ab 3 mit Schnitt 4,5 oder besser.
create or replace function public.club_ratings_all() returns table (club_id uuid, n int, punctual numeric, fair numeric, seal boolean)
language sql stable security definer set search_path = public as $$
  select x.rated_club, count(*)::int, round(avg(x.punctual), 1), round(avg(x.fair), 1),
         (avg(x.punctual) >= 4.5 and avg(x.fair) >= 4.5)
  from public.match_ratings x join public.clubs c on c.id = x.rated_club and c.status = 'approved'
  group by x.rated_club having count(*) >= 3;
$$;
grant execute on function public.club_ratings_all() to anon, authenticated;

create or replace function public.club_rating(p_club uuid) returns table (n int, punctual numeric, fair numeric, seal boolean)
language sql stable security definer set search_path = public as $$
  select coalesce((select count(*)::int from public.match_ratings where rated_club = p_club), 0),
         r.punctual, r.fair, coalesce(r.seal, false)
  from (select 1) d left join public.club_ratings_all() r on r.club_id = p_club;
$$;
grant execute on function public.club_rating(uuid) to anon, authenticated;
