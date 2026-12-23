
-- Mehrere Sportarten: Verein und Transfer-Gesuche haben eine Sportart; Gesuche, Plaetze und Events erben sie vom Verein.
alter table public.clubs add column if not exists sport text not null default 'Fußball';
alter table public.clubs drop constraint if exists clubs_sport_check;
alter table public.clubs add constraint clubs_sport_check check (sport in ('Fußball', 'Handball', 'Basketball', 'Volleyball', 'Beachvolleyball', 'Tischtennis', 'Tennis', 'Badminton', 'Hockey', 'Eishockey', 'Rugby', 'American Football', 'Baseball', 'Futsal', 'Floorball', 'Wasserball', 'Kegeln', 'Schach', 'Darts', 'Squash'));
alter table public.transfer_posts add column if not exists sport text not null default 'Fußball';
alter table public.transfer_posts drop constraint if exists transfer_posts_sport_check;
alter table public.transfer_posts add constraint transfer_posts_sport_check check (sport in ('Fußball', 'Handball', 'Basketball', 'Volleyball', 'Beachvolleyball', 'Tischtennis', 'Tennis', 'Badminton', 'Hockey', 'Eishockey', 'Rugby', 'American Football', 'Baseball', 'Futsal', 'Floorball', 'Wasserball', 'Kegeln', 'Schach', 'Darts', 'Squash'));
alter table public.transfer_posts drop constraint if exists transfer_posts_playing_position_check;
alter table public.transfer_posts add constraint transfer_posts_playing_position_check check (char_length(playing_position) between 2 and 40);
alter table public.pitch_offers drop constraint if exists pitch_offers_surface_check;
alter table public.pitch_offers add constraint pitch_offers_surface_check check (surface in ('Kunstrasen','Naturrasen','Hartplatz','Halle','Hallenboden','Sandplatz','Eisfläche','Sonstiges'));

drop function if exists public.update_club_details(uuid, text, text, text, text, text, text);
create or replace function public.update_club_details(target_club uuid, new_name text, new_association text, new_federal_state text, new_city text, new_postal_code text, new_website text, new_sport text default null)
returns void language plpgsql security definer set search_path to 'public' as $$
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
      website = nullif(trim(coalesce(new_website, '')), ''),
      sport = coalesce(nullif(trim(coalesce(new_sport, '')), ''), c.sport)
  where c.id = target_club;
end;
$$;
revoke all on function public.update_club_details(uuid, text, text, text, text, text, text, text) from public, anon;
grant execute on function public.update_club_details(uuid, text, text, text, text, text, text, text) to authenticated;
