# Fußball-Börse Deutschland

Bundesweite App, über die Fußballvereine Testspiele und Ersatzgegner finden. Die App ist kostenlos und enthält keine Bezahlfunktion.

## Aufbau

- `lib/` Flutter-App (Start, Suche, Verein, Profil, Impressum, Datenschutz)
- `supabase/migrations/` Datenbank mit Zugriffsregeln (0001 bis 0005)
- `.github/workflows/build-apk.yml` baut die Android-APK in GitHub

## Was die App kann

- Registrierung und Anmeldung mit E-Mail und Passwort
- Verein zur Prüfung einreichen, danach Mannschaften anlegen
- Spielgesuche veröffentlichen und bundesweit suchen
- Impressum und Datenschutz als Entwurf (Platzhalter in `lib/auth_legal.dart` ausfüllen)

Ebenfalls enthalten: Nachrichten zwischen Vereinen, Melden und Blockieren, Konto löschen und ein Administrationsbereich zum Freigeben von Vereinen. Telefonnummern und andere Kontaktdaten werden bewusst nicht angezeigt; Kontakt läuft über die Nachrichten.

## APK bauen

Im Reiter **Actions** den Workflow **APK bauen** über **Run workflow** starten. Die APK liegt danach unter **Releases**. Der Paketname `de.fussballboerse` im Workflow ist ein Platzhalter und muss vor einer Veröffentlichung im Play Store geändert werden.

## Vereine freigeben

Neue Vereine haben den Status `pending`. Als Betreiber gibst du sie im Supabase SQL Editor frei (dort gibt es kein Admin-Token, deshalb direkt in der Tabelle):

```sql
-- offene Anträge ansehen
select c.id, c.name, c.city, c.federal_state, c.created_at, u.email
from public.clubs c left join auth.users u on u.id = c.submitted_by
where c.status = 'pending' order by c.created_at;

-- freigeben
update public.clubs set status = 'approved', reviewed_at = now() where id = '...';

-- ablehnen oder sperren
update public.clubs set status = 'rejected' where id = '...';
```

## Vor einer öffentlichen Verbreitung

- E-Mail-Versand in Supabase mit eigenem SMTP-Server einrichten (der Standard-Versand ist stark begrenzt) und die Weiterleitungs-Adresse für Bestätigungslinks setzen.
- Impressum und Datenschutz ausfüllen und rechtlich prüfen lassen.
- Eigene Konto-Löschfunktion ergänzen (Play Store verlangt sie).
- Melden und Blockieren von Nutzerinhalten ergänzen.
- Ein signiertes App-Bundle bauen (`flutter build appbundle --release`) und eine eigene Paket-ID wählen.

## Administrator festlegen

Nach deiner eigenen Registrierung machst du dein Konto im Supabase SQL Editor zum Administrator. Danach in der App abmelden und wieder anmelden. Im Bereich Profil erscheint dann die Administration, mit der du Vereine freigibst oder ablehnst und gemeldete Inhalte siehst.

```sql
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"platform_admin": true}'::jsonb
where email = 'deine@mail.de';
```
