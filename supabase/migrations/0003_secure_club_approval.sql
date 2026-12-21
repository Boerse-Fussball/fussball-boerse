-- Sicherheitskorrektur: Vereinsverantwortliche dürfen ihren Verein nicht selbst freischalten.
-- Diese Migration nach 0001 und 0002 ausführen.

-- Entfernt die bisherige Update-Policy, die Vereinsmanagern erlaubte,
-- den Status eines eigenen Vereins auf 'approved' zu setzen.
drop policy if exists "club admin updates own club" on public.clubs;

-- Änderungen an Vereinsdatensätzen sind vorerst ausschließlich Plattform-Admins erlaubt.
-- Ein späterer sicherer RPC kann Vereinsverantwortlichen gezielte Änderungen
-- an Stammdaten erlauben, ohne den Freigabestatus zugänglich zu machen.
create policy "platform admins update clubs" on public.clubs
for update to authenticated
using (public.is_platform_admin())
with check (public.is_platform_admin());

comment on policy "platform admins update clubs" on public.clubs is
'Nur Plattform-Administratoren dürfen Vereinsdatensätze einschließlich des Freigabestatus ändern.';
