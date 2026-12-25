-- Spielanfragen mit Zusage und Mitteilungen (Glocke).

create type public.match_request_status as enum ('pending', 'accepted', 'declined', 'withdrawn');

create table public.match_requests (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.match_posts(id) on delete cascade,
  from_club uuid not null references public.clubs(id) on delete cascade,
  created_by uuid not null references auth.users(id) on delete cascade,
  note text check (note is null or char_length(note) <= 300),
  status public.match_request_status not null default 'pending',
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  unique (post_id, from_club)
);
alter table public.match_requests enable row level security;
revoke all on public.match_requests from anon, authenticated;

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null,
  title text not null,
  body text,
  ref_id uuid,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);
alter table public.notifications enable row level security;
revoke all on public.notifications from anon, authenticated;
grant select, delete on public.notifications to authenticated;
grant update (read_at) on public.notifications to authenticated;
create policy "own notifications read" on public.notifications for select to authenticated using (user_id = auth.uid());
create policy "own notifications update" on public.notifications for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "own notifications delete" on public.notifications for delete to authenticated using (user_id = auth.uid());

create or replace function public.notify_club(p_club uuid, p_kind text, p_title text, p_body text, p_ref uuid, p_except uuid default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  insert into public.notifications (user_id, kind, title, body, ref_id)
  select m.user_id, p_kind, p_title, p_body, p_ref from public.club_memberships m
  where m.club_id = p_club and (p_except is null or m.user_id <> p_except);
end $$;
revoke all on function public.notify_club(uuid, text, text, text, uuid, uuid) from public, anon, authenticated;

create or replace function public.create_match_request(p_post uuid, p_club uuid, p_note text default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare po public.match_posts; rid uuid; cname text; tname text;
begin
  if auth.uid() is null then raise exception 'Bitte melde dich an' using errcode = '42501'; end if;
  select * into po from public.match_posts where id = p_post;
  if po.id is null or po.status <> 'open' then raise exception 'Dieses Gesuch ist nicht mehr offen' using errcode = 'P0001'; end if;
  if po.club_id = p_club then raise exception 'Du kannst dein eigenes Gesuch nicht anfragen' using errcode = 'P0001'; end if;
  if not public.is_club_member(p_club) or not exists (select 1 from public.clubs where id = p_club and status = 'approved') then
    raise exception 'Du kannst nur für einen aktiven eigenen Verein anfragen' using errcode = '42501'; end if;
  insert into public.match_requests (post_id, from_club, created_by, note) values (p_post, p_club, auth.uid(), nullif(trim(p_note), '')) returning id into rid;
  select name into cname from public.clubs where id = p_club;
  perform public.notify_club(po.club_id, 'request', 'Neue Spielanfrage', cname || ' möchte am ' || to_char(po.match_date, 'DD.MM.YYYY') || ' gegen euch spielen.', rid);
  return rid;
end $$;

create or replace function public.answer_match_request(p_id uuid, p_accept boolean) returns void
language plpgsql security definer set search_path = public as $$
declare rq public.match_requests; po public.match_posts; pname text; o record;
begin
  select * into rq from public.match_requests where id = p_id;
  if rq.id is null then raise exception 'Anfrage nicht gefunden' using errcode = 'P0002'; end if;
  select * into po from public.match_posts where id = rq.post_id;
  if not public.is_club_member(po.club_id) then raise exception 'Kein Zugriff' using errcode = '42501'; end if;
  if rq.status <> 'pending' then raise exception 'Diese Anfrage ist schon beantwortet' using errcode = 'P0001'; end if;
  select name into pname from public.clubs where id = po.club_id;
  update public.match_requests set status = case when p_accept then 'accepted'::public.match_request_status else 'declined'::public.match_request_status end, decided_at = now() where id = p_id;
  if p_accept then
    update public.match_posts set status = 'matched' where id = po.id;
    for o in select id, from_club from public.match_requests where post_id = po.id and status = 'pending' loop
      update public.match_requests set status = 'declined', decided_at = now() where id = o.id;
      perform public.notify_club(o.from_club, 'request', 'Anfrage abgelehnt', pname || ' hat sich für einen anderen Verein entschieden.', o.id);
    end loop;
    perform public.notify_club(rq.from_club, 'request', 'Anfrage angenommen', pname || ' hat euer Spiel am ' || to_char(po.match_date, 'DD.MM.YYYY') || ' bestätigt.', p_id);
  else
    perform public.notify_club(rq.from_club, 'request', 'Anfrage abgelehnt', pname || ' hat eure Anfrage für den ' || to_char(po.match_date, 'DD.MM.YYYY') || ' abgelehnt.', p_id);
  end if;
end $$;

create or replace function public.withdraw_match_request(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare rq public.match_requests;
begin
  select * into rq from public.match_requests where id = p_id;
  if rq.id is null or not public.is_club_member(rq.from_club) then raise exception 'Kein Zugriff' using errcode = '42501'; end if;
  if rq.status <> 'pending' then raise exception 'Diese Anfrage ist schon beantwortet' using errcode = 'P0001'; end if;
  update public.match_requests set status = 'withdrawn', decided_at = now() where id = p_id;
end $$;

create or replace function public.my_match_requests()
returns table (id uuid, direction text, status text, note text, created_at timestamptz, from_club_name text, to_club_name text, match_date date, kickoff time, venue_city text, team text)
language sql stable security definer set search_path = public as $$
  select r.id, case when public.is_club_member(po.club_id) then 'in' else 'out' end, r.status::text, r.note, r.created_at,
         fc.name, tc.name, po.match_date, po.kickoff, po.venue_city, coalesce(t.name || ' (' || t.age_group || ')', '')
  from public.match_requests r
  join public.match_posts po on po.id = r.post_id
  join public.clubs fc on fc.id = r.from_club
  join public.clubs tc on tc.id = po.club_id
  left join public.teams t on t.id = po.team_id
  where public.is_club_member(po.club_id) or public.is_club_member(r.from_club)
  order by r.created_at desc limit 100
$$;

revoke all on function public.create_match_request(uuid, uuid, text), public.answer_match_request(uuid, boolean), public.withdraw_match_request(uuid), public.my_match_requests() from public, anon;
grant execute on function public.create_match_request(uuid, uuid, text), public.answer_match_request(uuid, boolean), public.withdraw_match_request(uuid), public.my_match_requests() to authenticated;

create or replace function public.notify_new_message() returns trigger
language plpgsql security definer set search_path = public as $$
declare cv public.conversations; c uuid; snippet text; u record;
begin
  select * into cv from public.conversations where id = new.conversation_id;
  if cv.id is null then return new; end if;
  snippet := left(new.body, 80);
  foreach c in array array[cv.club_a, cv.club_b] loop
    if not exists (select 1 from public.club_memberships where club_id = c and user_id = new.sender_id) then
      for u in select user_id from public.club_memberships where club_id = c loop
        update public.notifications set body = snippet, created_at = now()
          where user_id = u.user_id and kind = 'message' and ref_id = cv.id and read_at is null;
        if not found then
          insert into public.notifications (user_id, kind, title, body, ref_id) values (u.user_id, 'message', 'Neue Nachricht', snippet, cv.id);
        end if;
      end loop;
    end if;
  end loop;
  return new;
end $$;
revoke all on function public.notify_new_message() from public, anon, authenticated;
create trigger trg_notify_new_message after insert on public.messages for each row execute function public.notify_new_message();
