
-- 0029: Erfolge (Stufen und Abzeichen). Alles wird live aus echten Aktionen berechnet, nichts kann direkt geschrieben werden.
create or replace function public.my_achievements()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  u uuid := auth.uid();
  v_days int; v_prof int; v_acc int; v_rated int; v_picks int; v_rides int; v_aush int;
  v_trans int; v_org int; v_res int; v_recv int; v_fair numeric; v_punct numeric;
  pts int; lvl int; names text[] := array['Neuling','Stammspieler','Kapitän','Vereinslegende','Ehrenmitglied'];
  thr int[] := array[0,30,100,250,500];
  badges jsonb;
begin
  if u is null then raise exception 'Bitte zuerst anmelden'; end if;

  select coalesce(greatest(0, (current_date - p.created_at::date)),0) into v_days from profiles p where p.id = u;
  v_days := coalesce(v_days, 0);
  select count(*) into v_prof from player_profiles where user_id = u;
  select count(*) into v_acc from match_requests mr join match_posts mp on mp.id = mr.post_id
    where mr.status = 'accepted' and (mr.created_by = u or mp.created_by = u);
  select count(*) into v_rated from match_ratings where created_by = u;
  select count(*) into v_picks from tip_picks where user_id = u;
  select count(*) into v_rides from rides where created_by = u;
  select count(*) into v_aush from aushilfen where created_by = u;
  select count(*) into v_trans from transfer_posts where created_by = u;
  select (select count(*) from hall_events where created_by = u) + (select count(*) from pitch_offers where created_by = u) into v_org;
  select count(*) into v_res from results where created_by = u;
  select count(*), avg(r.fair), avg(r.punctual) into v_recv, v_fair, v_punct
    from match_ratings r where r.rated_club in (select club_id from club_memberships where user_id = u);

  pts := least(v_prof,1)*10 + least(v_acc,10)*15 + least(v_rated,20)*5 + least(v_picks,100)
       + least(v_rides,10)*5 + least(v_aush,10)*5 + least(v_trans,10)*3 + least(v_org,10)*5
       + least(v_res,20)*2 + least(v_days/7, 52);

  lvl := 1;
  for i in 1..5 loop if pts >= thr[i] then lvl := i; end if; end loop;

  select jsonb_agg(jsonb_build_object('id',id,'emoji',emoji,'name',name,'desc',descr,'cur',least(cur,target),'target',target,'done',cur >= target) order by ord)
  into badges from (values
    (1,'start','🌱','Erster Schritt','Du bist dabei.', 1, 1),
    (2,'profil','🧑','Spielerprofil','Lege dein Spielerprofil an.', v_prof, 1),
    (3,'team','🤝','Teamplayer','5 bestätigte Testspiele.', v_acc, 5),
    (4,'bewerter','⭐','Bewerter','5 Spiele bewertet.', v_rated, 5),
    (5,'fair','🕊️','Fairplay','Deine Vereine haben im Schnitt mindestens 4,5 bei Fairness (ab 3 Bewertungen).', case when v_recv >= 3 and v_fair >= 4.5 then 1 else 0 end, 1),
    (6,'puenktlich','⏰','Pünktlich','Deine Vereine haben im Schnitt mindestens 4,5 bei Pünktlichkeit (ab 3 Bewertungen).', case when v_recv >= 3 and v_punct >= 4.5 then 1 else 0 end, 1),
    (7,'tipper','🎯','Tipper','20 Tipps im Tippspiel abgegeben.', v_picks, 20),
    (8,'fahrer','🚗','Fahrer','5 Mitfahrgelegenheiten eingestellt.', v_rides, 5),
    (9,'helfer','🦺','Helfer','3 Aushilfen eingestellt.', v_aush, 3),
    (10,'organisator','📣','Organisator','Eine Halle, einen Platz oder ein Turnier eingestellt.', v_org, 1),
    (11,'treue1','🥉','1 Monat dabei','30 Tage Mitglied.', v_days, 30),
    (12,'treue6','🥈','6 Monate dabei','183 Tage Mitglied.', v_days, 183),
    (13,'treue12','🥇','1 Jahr dabei','365 Tage Mitglied.', v_days, 365),
    (14,'treue24','🏆','2 Jahre dabei','730 Tage Mitglied.', v_days, 730)
  ) as t(ord,id,emoji,name,descr,cur,target);

  return jsonb_build_object('points', pts, 'level', lvl, 'level_name', names[lvl],
    'level_from', thr[lvl],
    'next_name', case when lvl < 5 then names[lvl+1] else null end,
    'next_at', case when lvl < 5 then thr[lvl+1] else null end,
    'badges', badges);
end $$;

revoke all on function public.my_achievements() from public, anon;
grant execute on function public.my_achievements() to authenticated;
