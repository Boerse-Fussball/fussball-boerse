-- Benachrichtigung ueber Telegram statt WhatsApp (Token und Chat-ID liegen geschuetzt in app_secrets).
create or replace function public.notify_new_club()
returns trigger language plpgsql security definer set search_path = public, extensions
as $$
declare
  v_token text;
  v_chat text;
begin
  begin
    select value into v_token from public.app_secrets where key = 'telegram_token';
    select value into v_chat from public.app_secrets where key = 'telegram_chat_id';
    if v_token is not null and v_chat is not null then
      perform net.http_post(
        url := 'https://api.telegram.org/bot' || v_token || '/sendMessage',
        body := jsonb_build_object(
          'chat_id', v_chat,
          'text', 'Neuer Verein in der Fußball-Börse: ' || new.name || ', ' || new.city || ' (' || new.federal_state || '). Zum Prüfen oder Sperren die App öffnen: Profil, Administration.'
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
