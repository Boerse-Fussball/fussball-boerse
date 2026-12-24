-- Anonyme Besucherstatistik: nur Zähler pro Tag und Plattform, keine Personendaten.

create table if not exists public.app_visits (
  day date not null,
  platform text not null check (platform in ('web','android','ios','windows','other')),
  opens integer not null default 0,
  visitors integer not null default 0,
  primary key (day, platform)
);
alter table public.app_visits enable row level security;
revoke all on public.app_visits from anon, authenticated;

create or replace function public.track_visit(p_platform text, p_new_visitor boolean)
returns void language plpgsql security definer set search_path = public as $$
declare pf text := case when p_platform in ('web','android','ios','windows') then p_platform else 'other' end;
begin
  insert into public.app_visits (day, platform, opens, visitors)
  values ((now() at time zone 'Europe/Berlin')::date, pf, 1, case when p_new_visitor then 1 else 0 end)
  on conflict (day, platform) do update
    set opens = public.app_visits.opens + 1,
        visitors = public.app_visits.visitors + case when p_new_visitor then 1 else 0 end;
end $$;
revoke all on function public.track_visit(text, boolean) from public;
grant execute on function public.track_visit(text, boolean) to anon, authenticated;

create or replace function public.admin_visit_stats(p_days integer default 14)
returns table (day date, opens integer, visitors integer)
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_platform_admin() then raise exception 'Kein Zugriff' using errcode = '42501'; end if;
  return query
    select v.day, sum(v.opens)::integer, sum(v.visitors)::integer
    from public.app_visits v
    where v.day > (now() at time zone 'Europe/Berlin')::date - greatest(least(p_days, 90), 1)
    group by v.day order by v.day desc;
end $$;
revoke all on function public.admin_visit_stats(integer) from public;
grant execute on function public.admin_visit_stats(integer) to authenticated;
