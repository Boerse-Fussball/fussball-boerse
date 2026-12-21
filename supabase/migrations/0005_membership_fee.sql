-- Jahresbeitrag pro Verein: Gratiszeitraum ab Freigabe, Bezahlpflicht per Schalter durch den Admin.
-- Voraussetzung: Migrationen 0001 bis 0004 wurden bereits ausgeführt.
-- Die Zahlungsabwicklung (Stripe) kommt in einem späteren Schritt. Diese Migration bereitet nur
-- die Datenbank vor und schaltet nichts scharf: billing_enabled ist standardmäßig false.

-- 1. Plattform-Einstellungen (genau eine Zeile).
create table public.platform_settings (
  id boolean primary key default true check (id),
  billing_enabled boolean not null default false,
  billing_started_at timestamptz,
  free_period_months integer not null default 12 check (free_period_months between 0 and 60),
  updated_at timestamptz not null default now()
);
insert into public.platform_settings (id) values (true);

alter table public.platform_settings enable row level security;
create policy "settings readable by signed-in users" on public.platform_settings
for select to authenticated using (true);
-- Keine Schreib-Policies: Änderungen nur über die Admin-Funktionen unten.

-- 2. Mitgliedschaft je Verein.
create table public.club_subscriptions (
  club_id uuid primary key references public.clubs(id) on delete cascade,
  free_until timestamptz,
  paid_until timestamptz,
  note text,
  updated_at timestamptz not null default now()
);

alter table public.club_subscriptions enable row level security;
create policy "club members and admins read subscription" on public.club_subscriptions
for select to authenticated
using (public.is_club_member(club_id) or public.is_platform_admin());
-- Keine Schreib-Policies: Schreiben nur über Admin-Funktionen und später über den Zahlungs-Webhook (service_role).

-- 3. Zugriffsprüfung: Solange billing_enabled false ist, haben alle Vereine Zugriff.
create or replace function public.club_has_access(target_club uuid)
returns boolean language sql stable security definer set search_path = public
as $$
  select
    not coalesce((select s.billing_enabled from public.platform_settings s where s.id), false)
    or exists (
      select 1 from public.club_subscriptions c
      where c.club_id = target_club
        and greatest(coalesce(c.free_until, '-infinity'::timestamptz), coalesce(c.paid_until, '-infinity'::timestamptz)) > now()
    );
$$;

revoke all on function public.club_has_access(uuid) from public, anon;
grant execute on function public.club_has_access(uuid) to authenticated;

-- 4. Gratiszeitraum startet automatisch bei der Freigabe eines Vereins.
create or replace function public.start_free_period()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  if new.status = 'approved' and (tg_op = 'INSERT' or old.status is distinct from 'approved') then
    insert into public.club_subscriptions (club_id, free_until)
    values (
      new.id,
      now() + make_interval(months => (select s.free_period_months from public.platform_settings s where s.id))
    )
    on conflict (club_id) do nothing;
  end if;
  return new;
end;
$$;

create trigger on_club_approved_start_free_period
after insert or update of status on public.clubs
for each row execute function public.start_free_period();

-- Bereits freigegebene Vereine erhalten den Gratiszeitraum ab jetzt.
insert into public.club_subscriptions (club_id, free_until)
select c.id, now() + make_interval(months => (select s.free_period_months from public.platform_settings s where s.id))
from public.clubs c
where c.status = 'approved'
on conflict (club_id) do nothing;

-- 5. Admin-Funktionen.
create or replace function public.admin_set_billing(enabled boolean)
returns void language plpgsql security definer set search_path = public
as $$
begin
  if not public.is_platform_admin() then
    raise exception 'Nur Plattform-Administratoren dürfen die Bezahlpflicht ändern.';
  end if;
  update public.platform_settings s
  set billing_enabled = enabled,
      billing_started_at = case when enabled and s.billing_started_at is null then now() else s.billing_started_at end,
      updated_at = now()
  where s.id;
end;
$$;

create or replace function public.admin_set_free_period(months integer)
returns void language plpgsql security definer set search_path = public
as $$
begin
  if not public.is_platform_admin() then
    raise exception 'Nur Plattform-Administratoren dürfen den Gratiszeitraum ändern.';
  end if;
  if months < 0 or months > 60 then
    raise exception 'Gratiszeitraum muss zwischen 0 und 60 Monaten liegen.';
  end if;
  -- Gilt nur für künftige Freigaben; bereits laufende Gratiszeiträume bleiben unverändert.
  update public.platform_settings s set free_period_months = months, updated_at = now() where s.id;
end;
$$;

-- Manuelle Verlängerung, zum Beispiel bei Überweisung oder Kulanz.
create or replace function public.admin_set_paid_until(target_club uuid, until timestamptz, admin_note text default null)
returns void language plpgsql security definer set search_path = public
as $$
begin
  if not public.is_platform_admin() then
    raise exception 'Nur Plattform-Administratoren dürfen Mitgliedschaften setzen.';
  end if;
  if not exists (select 1 from public.clubs c where c.id = target_club) then
    raise exception 'Verein nicht gefunden.';
  end if;
  insert into public.club_subscriptions (club_id, paid_until, note, updated_at)
  values (target_club, until, nullif(trim(admin_note), ''), now())
  on conflict (club_id) do update
    set paid_until = excluded.paid_until,
        note = excluded.note,
        updated_at = now();
end;
$$;

revoke all on function public.admin_set_billing(boolean) from public, anon;
revoke all on function public.admin_set_free_period(integer) from public, anon;
revoke all on function public.admin_set_paid_until(uuid, timestamptz, text) from public, anon;
grant execute on function public.admin_set_billing(boolean) to authenticated;
grant execute on function public.admin_set_free_period(integer) to authenticated;
grant execute on function public.admin_set_paid_until(uuid, timestamptz, text) to authenticated;

-- 6. Bezahlte Funktionen: Gesuche veröffentlichen, Unterhaltungen starten, Nachrichten senden.
drop policy if exists "approved club members create posts" on public.match_posts;
create policy "paid approved club members create posts" on public.match_posts
for insert to authenticated
with check (
  created_by = auth.uid()
  and public.is_club_member(club_id)
  and exists (select 1 from public.clubs c where c.id = club_id and c.status = 'approved')
  and exists (select 1 from public.teams t where t.id = team_id and t.club_id = club_id)
  and public.club_has_access(club_id)
);

drop policy if exists "approved clubs create conversations" on public.conversations;
create policy "paid approved clubs create conversations" on public.conversations
for insert to authenticated
with check (
  public.is_club_member(club_a)
  and public.club_has_access(club_a)
  and exists (select 1 from public.clubs a where a.id = club_a and a.status = 'approved')
  and exists (select 1 from public.clubs b where b.id = club_b and b.status = 'approved')
  and (post_id is null or exists (select 1 from public.match_posts p where p.id = post_id and p.club_id = club_b))
);

drop policy if exists "approved conversation members send messages" on public.messages;
create policy "paid conversation members send messages" on public.messages
for insert to authenticated
with check (
  sender_id = auth.uid()
  and exists (
    select 1 from public.conversations c
    where c.id = conversation_id
      and exists (select 1 from public.clubs a where a.id = c.club_a and a.status = 'approved')
      and exists (select 1 from public.clubs b where b.id = c.club_b and b.status = 'approved')
      and (
        (public.is_club_member(c.club_a) and public.club_has_access(c.club_a))
        or (public.is_club_member(c.club_b) and public.club_has_access(c.club_b))
      )
  )
);
