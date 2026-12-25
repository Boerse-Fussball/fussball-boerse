-- 0026: Push-Benachrichtigungen (Geraete-Schluessel, Versand ueber Edge Function send-push)

create table if not exists public.device_tokens (
  token text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  platform text not null default 'android',
  updated_at timestamptz not null default now()
);
create index if not exists device_tokens_user_idx on public.device_tokens (user_id);
alter table public.device_tokens enable row level security;
revoke all on public.device_tokens from anon, authenticated;

create or replace function public.register_device_token(p_token text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or p_token is null or char_length(p_token) < 20 then return; end if;
  insert into public.device_tokens(token, user_id) values (p_token, auth.uid())
  on conflict (token) do update set user_id = auth.uid(), updated_at = now();
end $$;
revoke all on function public.register_device_token(text) from public, anon;
grant execute on function public.register_device_token(text) to authenticated;

create or replace function public.unregister_device_token(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from public.device_tokens where token = p_token and user_id = auth.uid()
$$;
revoke all on function public.unregister_device_token(text) from public, anon;
grant execute on function public.unregister_device_token(text) to authenticated;

insert into public.app_secrets(key, value)
select 'push_secret', encode(gen_random_bytes(24), 'hex')
where not exists (select 1 from public.app_secrets where key = 'push_secret');

create or replace function public.push_get_tokens(p_secret text, p_user uuid) returns setof text
language plpgsql security definer set search_path = public as $$
begin
  if p_secret is distinct from (select value from public.app_secrets where key = 'push_secret') then raise exception 'forbidden' using errcode = '42501'; end if;
  return query select token from public.device_tokens where user_id = p_user;
end $$;
create or replace function public.push_drop_token(p_secret text, p_token text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_secret is distinct from (select value from public.app_secrets where key = 'push_secret') then raise exception 'forbidden' using errcode = '42501'; end if;
  delete from public.device_tokens where token = p_token;
end $$;
revoke all on function public.push_get_tokens(text, uuid) from public;
revoke all on function public.push_drop_token(text, text) from public;
grant execute on function public.push_get_tokens(text, uuid) to anon, authenticated;
grant execute on function public.push_drop_token(text, text) to anon, authenticated;

create or replace function public.notify_push() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
declare v_secret text;
begin
  begin
    select value into v_secret from public.app_secrets where key = 'push_secret';
    if v_secret is not null and exists (select 1 from public.device_tokens where user_id = new.user_id) then
      perform net.http_post(
        url := 'https://xgbpskqkyplaewyxvpoz.supabase.co/functions/v1/send-push',
        headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', v_secret),
        body := jsonb_build_object('user_id', new.user_id, 'title', coalesce(new.title, 'Fußball-Börse'), 'body', coalesce(new.body, ''))
      );
    end if;
  exception when others then null;
  end;
  return new;
end $$;
drop trigger if exists notifications_push on public.notifications;
create trigger notifications_push after insert on public.notifications for each row execute function public.notify_push();
