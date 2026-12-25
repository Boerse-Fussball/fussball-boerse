-- Dritte Wertung: Organisation (Platz, Schiedsrichter, Ablauf).
alter table public.match_ratings add column organized smallint not null default 3 check (organized between 1 and 5);
alter table public.match_ratings alter column organized drop default;

drop function if exists public.rate_match(uuid, uuid, int, int);
create or replace function public.rate_match(p_request uuid, p_club uuid, p_punctual int, p_fair int, p_organized int) returns void
language plpgsql security definer set search_path = public as $$
declare rq public.match_requests; po public.match_posts; other uuid;
begin
  if auth.uid() is null then raise exception 'Bitte melde dich an' using errcode = '42501'; end if;
  if p_punctual not between 1 and 5 or p_fair not between 1 and 5 or p_organized not between 1 and 5 then raise exception 'Bitte 1 bis 5 Sterne vergeben' using errcode = 'P0001'; end if;
  if not public.is_club_member(p_club) then raise exception 'Das ist nicht dein Verein' using errcode = '42501'; end if;
  select * into rq from public.match_requests where id = p_request and status = 'accepted';
  if rq.id is null then raise exception 'Dieses Spiel wurde nicht vereinbart' using errcode = 'P0001'; end if;
  select * into po from public.match_posts where id = rq.post_id;
  if po.match_date > current_date then raise exception 'Bewerten kannst du erst nach dem Spieltag' using errcode = 'P0001'; end if;
  if p_club = po.club_id then other := rq.from_club;
  elsif p_club = rq.from_club then other := po.club_id;
  else raise exception 'Dein Verein war an diesem Spiel nicht beteiligt' using errcode = '42501'; end if;
  begin
    insert into public.match_ratings (request_id, rater_club, rated_club, punctual, fair, organized, created_by)
    values (p_request, p_club, other, p_punctual, p_fair, p_organized, auth.uid());
  exception when unique_violation then
    raise exception 'Dieses Spiel hast du schon bewertet' using errcode = 'P0001';
  end;
end $$;
revoke all on function public.rate_match(uuid, uuid, int, int, int) from public, anon;
grant execute on function public.rate_match(uuid, uuid, int, int, int) to authenticated;

drop function if exists public.club_rating(uuid);
drop function if exists public.club_ratings_all();
create or replace function public.club_ratings_all() returns table (club_id uuid, n int, punctual numeric, fair numeric, organized numeric, seal boolean)
language sql stable security definer set search_path = public as $$
  select x.rated_club, count(*)::int, round(avg(x.punctual), 1), round(avg(x.fair), 1), round(avg(x.organized), 1),
         (avg(x.punctual) >= 4.5 and avg(x.fair) >= 4.5 and avg(x.organized) >= 4.5)
  from public.match_ratings x join public.clubs c on c.id = x.rated_club and c.status = 'approved'
  group by x.rated_club having count(*) >= 3;
$$;
grant execute on function public.club_ratings_all() to anon, authenticated;

create or replace function public.club_rating(p_club uuid) returns table (n int, punctual numeric, fair numeric, organized numeric, seal boolean)
language sql stable security definer set search_path = public as $$
  select coalesce((select count(*)::int from public.match_ratings where rated_club = p_club), 0),
         r.punctual, r.fair, r.organized, coalesce(r.seal, false)
  from (select 1) d left join public.club_ratings_all() r on r.club_id = p_club;
$$;
grant execute on function public.club_rating(uuid) to anon, authenticated;
