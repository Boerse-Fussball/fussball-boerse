# Fußball-Börse Deutschland – Flutter-Starterprojekt

Dies ist der erste echte Quellcode-Baustein für die bundesweite Android-App. Enthalten sind eine lokal lauffähige Flutter-Oberfläche und ein erster Supabase-Datenbankentwurf.

## Aktueller Stand

- Flutter-Oberfläche mit Start, Suche, Verein, Nachrichten und Profil.
- Beispieldaten für bundesweite Spielgesuche.
- Suchfeld und Filter für „Gegner gesucht“ / „Spiel angeboten“.
- Formular zum lokalen Anlegen eines Spieleintrags.
- SQL-Grundschema für Profile, Vereine, Freigabestatus, Mitgliedschaften, Mannschaften, Spielangebote und Nachrichten.
- Row Level Security (RLS) als Sicherheitsgrundlage.

**Noch nicht enthalten:** echte Anmeldung, E-Mail-Verifizierung, Backend-Verbindung, Push-Nachrichten, produktive Admin-Freigabe, Datenschutz-/Impressumsseiten. Die Einträge im Flutter-Prototyp bleiben derzeit nur im Arbeitsspeicher des Geräts.

## APK über GitHub bauen

Im Reiter **Actions** den Workflow **APK bauen** über **Run workflow** starten. Nach einigen Minuten liegt die APK unter **Releases** (`app-release.apk`). Der Paketname `de.fussballboerse` in `.github/workflows/build-apk.yml` ist ein Platzhalter und muss vor einer Veröffentlichung im Play Store geändert werden.

## Voraussetzungen

- Flutter SDK (stable)
- Android Studio mit Android SDK oder ein Android-Gerät mit aktiviertem Entwicklerzugriff
- Für den späteren Onlinebetrieb: Supabase-Projekt

## Lokal starten

```bash
flutter pub get
flutter run
```

## Android-APK lokal bauen

```bash
flutter build apk --release
```

Die APK liegt anschließend unter `build/app/outputs/flutter-apk/app-release.apk`.

## Supabase vorbereiten

1. Supabase-Projekt erstellen.
2. Alle vier Migrationen aus `supabase/migrations/` der Reihe nach (0001 bis 0004) im SQL Editor ausführen.
3. Administratorrolle ausschließlich serverseitig über `app_metadata` vergeben; niemals über ein vom Client beschreibbares Profilfeld.
4. Vor einem öffentlichen Start RLS-Policies, Rollenvergabe, Kontaktfreigaben, Missbrauchsschutz und Löschkonzept fachlich und sicherheitstechnisch prüfen.

## Festgelegte Produktregeln

- Geltungsbereich: ganz Deutschland.
- Alle Fußballvereine können eine Registrierung beantragen.
- Neue Vereine starten mit Status `pending` und benötigen eine Freigabe.
- Nach Freigabe kann der Verein Ansprechpartner und Mannschaften selbst verwalten.
- Die Plattform vermittelt Kontakte. Eine offizielle Verlegung von Pflichtspielen wird nicht durch die App genehmigt; dafür gelten die Regeln des zuständigen Verbandes.

Falls die Plattformordner fehlen, einmal im Projektverzeichnis ausführen:

```bash
flutter create --platforms=android .
```

## Migrationen 0002 und 0003: Admin-Freigabe

Diese ergänzen:

- eine Admin-Funktion `review_club(...)` zum Freischalten, Ablehnen oder Sperren,
- ein Prüfprotokoll `club_reviews`,
- eine Prüfung, dass nur freigegebene Vereine öffentliche Spielgesuche erstellen,
- eine Prüfung, dass Nachrichten-Unterhaltungen nur zwischen freigegebenen Vereinen begonnen werden,
- eine Einschränkung, damit Vereinsverantwortliche nicht selbst weitere Inhaber ernennen.

Migration 0003 schließt eine Sicherheitslücke: Vereinsverantwortliche können den Freigabestatus ihres eigenen Vereins nicht mehr selbst ändern. Bis eine gezielte sichere Bearbeitungsfunktion ergänzt ist, können Vereinsstammdaten nur Plattform-Admins ändern. Die Admin-Rolle muss weiterhin vertrauenswürdig serverseitig in `app_metadata` gesetzt werden. Niemals einen öffentlichen Admin-Schalter in die App einbauen.

**Wichtig:** Das ist ein Entwicklungsstand. Vor echtem Betrieb sind die Policies und Rollen mit Testkonten zu prüfen; außerdem fehlen noch die Flutter-Anbindung, E-Mail-Verifizierung, Datenschutz-/Impressumsseiten, Missbrauchsmeldungen und Push-Mitteilungen.

## Migration 0004: Sicherheitshärtung

Behebt Lücken, die beim Test der Migrationen 0001 bis 0003 gefunden wurden:

- Manager können Inhaber nicht mehr entfernen; Inhaber vergeben Manager- und Trainerrollen, Manager nur Trainerrollen.
- Öffentliche Spielgesuche nur von freigegebenen Vereinen; gesperrte Vereine können weder Gesuche ändern noch Nachrichten senden.
- Mannschaften lassen sich erst nach Freigabe des Vereins verwalten (wie oben beschrieben).
- Unterhaltungen: Gesuch muss zum Gegenüber gehören, keine Duplikate.
- Vereinsanträge: keine gefälschten Prüfvermerke, höchstens 3 offene Anträge pro Nutzer.
- Kontolöschung (DSGVO): Verweise auf Nutzer werden auf NULL gesetzt, statt das Löschen zu blockieren. Nachrichten und Gesuche bleiben anonymisiert erhalten; die Löschfrist dafür muss im Datenschutzkonzept festgelegt werden.
- `submitted_by` und `reviewed_by` sind für Clients nicht mehr lesbar. **In der App bei `clubs` immer die Spalten ausdrücklich auflisten, kein `select *`.** Admins nutzen `admin_list_clubs()`.

Hinweis: Ein entzogenes Admin-Recht gilt bis zum Ablauf des Anmelde-Tokens weiter. Nach dem Entzug die Sitzungen des Nutzers in Supabase beenden.

## Hinweise zum Android-Build

- Sobald die App Supabase nutzt: In `android/app/src/main/AndroidManifest.xml` die Zeile `<uses-permission android:name="android.permission.INTERNET"/>` ergänzen. Sie fehlt in Release-Builds sonst.
- Für den Play Store ein signiertes App-Bundle bauen (`flutter build appbundle --release`) und einen eigenen Signaturschlüssel verwenden.
- Vor der Veröffentlichung nötig: Datenschutzerklärung, Impressum, Konto-Löschfunktion in der App sowie Melden und Blockieren von Nutzerinhalten.
