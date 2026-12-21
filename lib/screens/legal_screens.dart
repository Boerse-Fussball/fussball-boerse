import 'package:flutter/material.dart';

// WICHTIG: Diese Texte sind Platzhalter und KEINE rechtsgültige Fassung.
// Trage deine echten Angaben ein und lasse die Texte vor der Veröffentlichung
// rechtlich prüfen (zum Beispiel über einen Anwalt oder einen anerkannten Generator).

const _contactName = '[NAME EINTRAGEN]';
const _contactStreet = '[STRASSE UND HAUSNUMMER EINTRAGEN]';
const _contactCity = '[PLZ UND ORT EINTRAGEN]';
const _contactEmail = '[E-MAIL-ADRESSE EINTRAGEN]';

class _TextPage extends StatelessWidget {
  const _TextPage({required this.title, required this.paragraphs});
  final String title;
  final List<String> paragraphs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: paragraphs.map((p) => Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(p, style: const TextStyle(height: 1.4)))).toList(),
      ),
    );
  }
}

class ImprintScreen extends StatelessWidget {
  const ImprintScreen({super.key});
  @override
  Widget build(BuildContext context) => const _TextPage(title: 'Impressum', paragraphs: [
        'ENTWURF – bitte vor der Veröffentlichung mit deinen echten Angaben ausfüllen und prüfen lassen.',
        'Angaben gemäß § 5 DDG',
        '$_contactName\n$_contactStreet\n$_contactCity',
        'Kontakt: $_contactEmail',
      ]);
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});
  @override
  Widget build(BuildContext context) => const _TextPage(title: 'Datenschutzerklärung', paragraphs: [
        'ENTWURF – kein rechtsgültiger Text. Vor der Veröffentlichung rechtlich prüfen lassen.',
        'Verantwortlicher: $_contactName, $_contactStreet, $_contactCity, $_contactEmail',
        'Welche Daten wir verarbeiten: Bei der Registrierung speichern wir deine E-Mail-Adresse, dein Passwort (nur verschlüsselt) und deinen Namen. Wenn du einen Verein registrierst, speichern wir die Angaben zum Verein, seine Mannschaften und die Spielgesuche, die du einstellst.',
        'Wofür: Wir nutzen die Daten, um dein Konto zu führen, Vereine zu prüfen und Spielgesuche anzuzeigen.',
        'Wo: Die Daten liegen bei unserem Dienstleister Supabase auf Servern in Frankfurt am Main (EU).',
        'Sichtbarkeit: Vereinsname, Ort und Spielgesuche freigegebener Vereine sind für alle sichtbar. Deine E-Mail-Adresse sehen andere Nutzer nicht.',
        'Deine Rechte: Du kannst Auskunft, Berichtigung und Löschung deiner Daten verlangen und dich bei einer Datenschutzbehörde beschweren.',
        'Speicherdauer: Wir speichern deine Daten, solange dein Konto besteht. Nach einer Löschung werden Nachrichten und Gesuche anonymisiert.',
      ]);
}

class DeleteAccountScreen extends StatelessWidget {
  const DeleteAccountScreen({super.key});
  @override
  Widget build(BuildContext context) => const _TextPage(title: 'Konto löschen', paragraphs: [
        'Du kannst die Löschung deines Kontos und deiner Daten jederzeit verlangen.',
        'Schreibe dazu eine E-Mail an $_contactEmail und nenne die E-Mail-Adresse deines Kontos. Wir löschen dein Konto dann in angemessener Frist.',
      ]);
}
