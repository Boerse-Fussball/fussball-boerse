-- Zahlungsbuchung für den Jahresbeitrag (10 EUR pro Verein und Jahr).
-- Voraussetzung: Migrationen 0001 bis 0005. Die Funktion wird nur vom Stripe-Webhook (service_role) aufgerufen.

create table public.payment_events (
  stripe_session_id text primary key,
  club_id uuid not null references public.clubs(id) on delete cascade,
  amount_total integer,
  currency text,
  created_at timestamptz not null default now()
);

alter table public.payment_events enable row level security;
create policy "club managers and admins read payments" on public.payment_events
for select to authenticated
using (public.is_club_manager(club_id) or public.is_platform_admin());
-- Keine Schreib-Policies: Einträge entstehen nur über apply_club_payment.

-- Bucht eine Zahlung genau einmal und verlängert die Mitgliedschaft um 12 Monate.
-- Wer während des Gratisjahres zahlt, erhält das Jahr zusätzlich ab Ende des Gratiszeitraums.
create or replace function public.apply_club_payment(
  target_club uuid,
  session_id text,
  paid_amount integer,
  paid_currency text,
  extend_months integer default 12
)
returns boolean
language plpgsql security definer set search_path = public
as $$
declare
  base timestamptz;
begin
  if not exists (select 1 from public.clubs c where c.id = target_club) then
    raise exception 'Verein nicht gefunden.';
  end if;

  insert into public.payment_events (stripe_session_id, club_id, amount_total, currency)
  values (session_id, target_club, paid_amount, lower(paid_currency))
  on conflict (stripe_session_id) do nothing;

  if not found then
    return false; -- Zahlung wurde bereits gebucht (Webhook-Wiederholung).
  end if;

  select greatest(now(), coalesce(s.paid_until, '-infinity'::timestamptz), coalesce(s.free_until, '-infinity'::timestamptz))
  into base
  from public.club_subscriptions s
  where s.club_id = target_club;

  if base is null then
    base := now();
  end if;

  insert into public.club_subscriptions (club_id, paid_until, updated_at)
  values (target_club, base + make_interval(months => extend_months), now())
  on conflict (club_id) do update
    set paid_until = excluded.paid_until,
        updated_at = now();

  return true;
end;
$$;

revoke all on function public.apply_club_payment(uuid, text, integer, text, integer) from public, anon, authenticated;
grant execute on function public.apply_club_payment(uuid, text, integer, text, integer) to service_role;
