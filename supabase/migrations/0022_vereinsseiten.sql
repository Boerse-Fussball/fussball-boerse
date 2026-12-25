
alter table public.clubs add column if not exists public_profile boolean not null default true;
grant select (public_profile) on public.clubs to anon, authenticated;
create or replace function public.public_club_directory()
returns table(id uuid, name text, city text, federal_state text, sport text, open_offers int, agreed_matches int)
language sql stable security definer set search_path = public as $$
  select c.id, c.name, c.city, c.federal_state, c.sport,
    (select count(*)::int from public.match_posts p where p.club_id = c.id and p.status = 'open'),
    (select count(*)::int from public.match_requests r where r.status = 'accepted' and (r.from_club = c.id or r.post_id in (select p2.id from public.match_posts p2 where p2.club_id = c.id)))
  from public.clubs c
  where c.status = 'approved' and c.public_profile
  order by c.name;
$$;
revoke all on function public.public_club_directory() from public;
grant execute on function public.public_club_directory() to anon, authenticated;

create or replace function public.set_club_public(p_club uuid, p_public boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not (public.is_club_manager(p_club) or public.is_platform_admin()) then
    raise exception 'Kein Zugriff' using errcode = '42501';
  end if;
  update public.clubs set public_profile = p_public where id = p_club;
end $$;
revoke all on function public.set_club_public(uuid, boolean) from public, anon;
grant execute on function public.set_club_public(uuid, boolean) to authenticated;
