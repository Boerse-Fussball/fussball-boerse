-- WhatsApp-Benachrichtigung bei neuem Verein (CallMeBot). Nummer und Schluessel liegen geschuetzt in app_secrets.
create extension if not exists pg_net with schema extensions;

create table if not exists public.app_secrets (
  key text primary key,
  value text not null
);
alter table public.app_secrets enable row level security;
revoke all on public.app_secrets from anon, authenticated;

create or replace function public.notify_new_club()
returns trigger language plpgsql security definer set search_path = public, extensions
as $$
declare
  v_phone text;
  v_key text;
begin
  begin
    select value into v_phone from public.app_secrets where key = 'whatsapp_phone';
    select value into v_key from public.app_secrets where key = 'whatsapp_apikey';
    if v_phone is not null and v_key is not null then
      perform net.http_get(
        url := 'https://api.callmebot.com/whatsapp.php',
        params := jsonb_build_object(
          'phone', v_phone,
          'apikey', v_key,
          'text', 'Neuer Verein in der Fussball-Boerse: ' || new.name || ', ' || new.city || ' (' || new.federal_state || '). Zum Pruefen oder Sperren die App oeffnen: Profil, Administration.'
        )
      );
    end if;
  exception when others then
    null; -- eine fehlgeschlagene Benachrichtigung darf das Anlegen eines Vereins nie verhindern
  end;
  return new;
end;
$$;
revoke all on function public.notify_new_club() from public, anon, authenticated;

drop trigger if exists trg_notify_new_club on public.clubs;
create trigger trg_notify_new_club after insert on public.clubs
for each row execute function public.notify_new_club();
