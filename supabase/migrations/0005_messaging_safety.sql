-- Nachrichten, Melden, Blockieren und Konto löschen.
-- Voraussetzung: Migrationen 0001 bis 0004 wurden bereits ausgeführt.

create index if not exists messages_conversation_idx on public.messages (conversation_id, created_at);

-- 1. Meldungen von Inhalten (Gesuche, Vereine, Unterhaltungen).
create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references auth.users(id) on delete set null,
  target_type text not null check (target_type in ('post', 'club', 'conversation')),
  target_id uuid not null,
  reason text not null check (char_length(reason) between 5 and 1000),
  created_at timestamptz not null default now()
);
create unique index reports_once_per_reporter_idx on public.reports (reporter_id, target_type, target_id);

alter table public.reports enable row level security;
create policy "signed-in users create reports" on public.reports
for insert to authenticated with check (reporter_id = auth.uid());
create policy "platform admins read reports" on public.reports
for select to authenticated using (public.is_platform_admin());

-- 2. Vereine blockieren.
create table public.club_blocks (
  blocker_club uuid not null references public.clubs(id) on delete cascade,
  blocked_club uuid not null references public.clubs(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_club, blocked_club),
  check (blocker_club <> blocked_club)
);

alter table public.club_blocks enable row level security;
create policy "club members read own blocks" on public.club_blocks
for select to authenticated using (public.is_club_member(blocker_club));
create policy "club members create blocks" on public.club_blocks
for insert to authenticated with check (public.is_club_member(blocker_club));
create policy "club members remove blocks" on public.club_blocks
for delete to authenticated using (public.is_club_member(blocker_club));

create or replace function public.clubs_blocked(club_one uuid, club_two uuid)
returns boolean language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.club_blocks b
    where (b.blocker_club = club_one and b.blocked_club = club_two)
       or (b.blocker_club = club_two and b.blocked_club = club_one)
  );
$$;
revoke all on function public.clubs_blocked(uuid, uuid) from public, anon;
grant execute on function public.clubs_blocked(uuid, uuid) to authenticated;

-- 3. Unterhaltungen und Nachrichten: blockierte Vereine können sich nicht schreiben.
drop policy if exists "approved clubs create conversations" on public.conversations;
create policy "approved clubs create conversations" on public.conversations
for insert to authenticated
with check (
  public.is_club_member(club_a)
  and exists (select 1 from public.clubs a where a.id = club_a and a.status = 'approved')
  and exists (select 1 from public.clubs b where b.id = club_b and b.status = 'approved')
  and (post_id is null or exists (select 1 from public.match_posts p where p.id = post_id and p.club_id = club_b))
  and not public.clubs_blocked(club_a, club_b)
);

drop policy if exists "approved conversation members send messages" on public.messages;
create policy "approved conversation members send messages" on public.messages
for insert to authenticated
with check (
  sender_id = auth.uid()
  and exists (
    select 1 from public.conversations c
    where c.id = conversation_id
      and (public.is_club_member(c.club_a) or public.is_club_member(c.club_b))
      and exists (select 1 from public.clubs a where a.id = c.club_a and a.status = 'approved')
      and exists (select 1 from public.clubs b where b.id = c.club_b and b.status = 'approved')
      and not public.clubs_blocked(c.club_a, c.club_b)
  )
);

-- 4. Konto löschen: entfernt das Konto und Vereine, die niemand anderes mehr verwaltet.
create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path = public
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'Nicht angemeldet.';
  end if;

  delete from public.clubs c
  where exists (select 1 from public.club_memberships m where m.club_id = c.id and m.user_id = uid)
    and not exists (select 1 from public.club_memberships o where o.club_id = c.id and o.user_id <> uid);

  delete from auth.users where id = uid;
end;
$$;
revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
