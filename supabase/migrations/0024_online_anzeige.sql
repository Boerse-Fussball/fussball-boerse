-- 0024: anonyme Online-Anzeige (nur zufällige Kennung, keine personenbezogenen Daten)

create table if not exists public.online_pings(id uuid primary key, last_seen timestamptz not null default now());
alter table public.online_pings enable row level security;
create or replace function public.online_ping(p_id uuid) returns integer
language plpgsql security definer set search_path=public as $$
begin
  if p_id is not null then
    insert into public.online_pings(id,last_seen) values (p_id,now())
    on conflict (id) do update set last_seen=now();
  end if;
  return (select count(*)::int from public.online_pings where last_seen > now()-interval '3 minutes');
end $$;
revoke all on function public.online_ping(uuid) from public;
grant execute on function public.online_ping(uuid) to anon, authenticated;
select cron.schedule('online_pings_cleanup','23 * * * *',$c$delete from public.online_pings where last_seen < now()-interval '1 day'$c$);
