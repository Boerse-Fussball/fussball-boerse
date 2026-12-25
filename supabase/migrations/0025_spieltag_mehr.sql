-- 0025: Ergebnisse, Spielerprofile, Mitfahrbörse, Verein des Monats, Trainingsinfo

alter table public.clubs add column if not exists training_info text check (training_info is null or char_length(training_info) <= 400);
create or replace function public.set_club_training(p_club uuid, p_info text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not (public.is_club_manager(p_club) or public.is_platform_admin()) then raise exception 'Keine Berechtigung' using errcode = '42501'; end if;
  update public.clubs set training_info = nullif(btrim(p_info), '') where id = p_club;
end $$;
revoke all on function public.set_club_training(uuid, text) from public, anon;
grant execute on function public.set_club_training(uuid, text) to authenticated;
create or replace function public.club_training_public(p_id uuid) returns text
language sql stable security definer set search_path = public as $$
  select c.training_info from public.clubs c
  where c.id = p_id and ((c.status = 'approved' and c.public_profile) or public.is_club_member(c.id))
$$;
revoke all on function public.club_training_public(uuid) from public;
grant execute on function public.club_training_public(uuid) to anon, authenticated;
