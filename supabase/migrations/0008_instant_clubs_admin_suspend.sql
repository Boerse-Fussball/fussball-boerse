-- Vereine sind sofort aktiv; Kontrolle und Sperre erfolgen nachtraeglich durch Admins.
-- 'approved' bedeutet ab jetzt: aktiv. 'suspended' sperrt den Verein (Gesuche unsichtbar, Chat stumm).
alter table public.clubs alter column status set default 'approved';

create or replace function public.my_club_count()
returns integer language sql stable security definer set search_path = public
as $$ select count(*)::integer from public.clubs x where x.submitted_by = auth.uid() and x.status <> 'rejected'; $$;
revoke all on function public.my_club_count() from public, anon;
grant execute on function public.my_club_count() to authenticated;

drop policy if exists "authenticated users submit club" on public.clubs;
create policy "authenticated users submit club" on public.clubs
for insert to authenticated
with check (
  submitted_by = auth.uid()
  and status = 'approved'
  and reviewed_by is null
  and reviewed_at is null
  and public.my_club_count() < 3
);

-- Bereits wartende Antraege werden aktiv (nur 'pending'; abgelehnte und gesperrte bleiben).
update public.clubs set status = 'approved' where status = 'pending';

-- Namensaenderung loest keine erneute Pruefung mehr aus.
create or replace function public.update_club_details(
  target_club uuid, new_name text, new_association text, new_federal_state text,
  new_city text, new_postal_code text, new_website text
)
returns void language plpgsql security definer set search_path = public
as $$
begin
  if not (public.is_club_manager(target_club) or public.is_platform_admin()) then
    raise exception 'Dafür fehlt dir die Berechtigung.';
  end if;
  if char_length(trim(coalesce(new_name, ''))) < 2
     or char_length(trim(coalesce(new_city, ''))) < 2
     or char_length(trim(coalesce(new_federal_state, ''))) < 2 then
    raise exception 'Bitte Vereinsname, Ort und Bundesland ausfüllen.';
  end if;
  if not exists (select 1 from public.clubs where id = target_club) then
    raise exception 'Verein nicht gefunden.';
  end if;
  update public.clubs c
  set name = trim(new_name),
      association = nullif(trim(coalesce(new_association, '')), ''),
      federal_state = trim(new_federal_state),
      city = trim(new_city),
      postal_code = nullif(trim(coalesce(new_postal_code, '')), ''),
      website = nullif(trim(coalesce(new_website, '')), '')
  where c.id = target_club;
end;
$$;

-- Admin-Liste: NULL = alle Vereine.
create or replace function public.admin_list_clubs(filter_status public.club_status default 'pending')
returns table (
  id uuid, name text, association text, federal_state text, city text, postal_code text,
  website text, status public.club_status, created_at timestamptz,
  submitted_by uuid, submitter_name text, submitter_email text
)
language plpgsql stable security definer set search_path = public
as $$
#variable_conflict use_column
begin
  if not public.is_platform_admin() then
    raise exception 'Nur Plattform-Administratoren dürfen diese Liste abrufen.';
  end if;
  return query
    select c.id, c.name, c.association, c.federal_state, c.city, c.postal_code,
           c.website, c.status, c.created_at,
           c.submitted_by, p.display_name, u.email::text
    from public.clubs c
    left join public.profiles p on p.id = c.submitted_by
    left join auth.users u on u.id = c.submitted_by
    where filter_status is null or c.status = filter_status
    order by c.created_at desc;
end;
$$;
