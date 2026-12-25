import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin.dart';
import 'config.dart';
import 'theme.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _message;
  StreamSubscription<AuthState>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = db.auth.onAuthStateChange.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.length < 8) {
      setState(() => _message = 'Bitte E-Mail-Adresse und ein Passwort mit mindestens 8 Zeichen eingeben.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      if (_register) {
        final res = await db.auth.signUp(email: email, password: password, data: {'display_name': _name.text.trim()});
        if (res.session == null) {
          message = 'Fast geschafft: Bitte bestätige deine E-Mail-Adresse über den Link in der Nachricht, die wir dir geschickt haben. Danach kannst du dich anmelden.';
        }
      } else {
        await db.auth.signInWithPassword(email: email, password: password);
      }
      await ensureProfile();
    } on AuthException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Das hat nicht geklappt. Prüfe deine Internetverbindung.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _message = 'Bitte gib oben zuerst deine E-Mail-Adresse ein.');
      return;
    }
    try {
      await db.auth.resetPasswordForEmail(email, redirectTo: 'https://boerse-fussball.github.io/fussball-boerse/app/');
      if (!mounted) return;
      setState(() => _message = 'Wenn die Adresse bekannt ist, haben wir dir eine Nachricht zum Zurücksetzen geschickt.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Das hat nicht geklappt. Prüfe deine Internetverbindung.');
    }
  }

  void _openLegal(String title, List<List<String>> sections) {
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => LegalScreen(title: title, sections: sections)));
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konto endgültig löschen?'),
        content: const Text('Dein Konto wird gelöscht. Vereine, die nur du verwaltest, werden samt Mannschaften, Spielgesuchen und Nachrichten entfernt. Das lässt sich nicht rückgängig machen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Endgültig löschen')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final uid = db.auth.currentUser?.id;
      if (uid != null) {
        final rows = await db.from('transfer_posts').select('image_paths').eq('created_by', uid);
        final imgs = <String>[
          for (final r in (rows as List))
            for (final p in ((r as Map)['image_paths'] as List? ?? const [])) '$p',
        ];
        if (imgs.isNotEmpty) await db.storage.from('transfer-images').remove(imgs);
      }
    } catch (_) {}
    try {
      await db.rpc('delete_my_account');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      return;
    }
    try {
      await db.auth.signOut();
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dein Konto wurde gelöscht.')));
  }

  List<Widget> _authForm() => [
        InfoBox(
          title: _register ? 'Konto erstellen' : 'Anmelden',
          body: _register ? 'Mit einem Konto kannst du deinen Verein registrieren und Spiele veröffentlichen.' : 'Melde dich an, um deinen Verein zu verwalten und Spiele zu veröffentlichen.',
        ),
        const SizedBox(height: 16),
        if (_register) ...[
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Dein Name', border: OutlineInputBorder())),
          const SizedBox(height: 12),
        ],
        TextField(controller: _email, keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: const InputDecoration(labelText: 'E-Mail-Adresse', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: _password, obscureText: true, decoration: const InputDecoration(labelText: 'Passwort (mindestens 8 Zeichen)', border: OutlineInputBorder())),
        if (_message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_message!, style: const TextStyle(height: 1.35))),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Bitte warten ...' : (_register ? 'Konto erstellen' : 'Anmelden'))),
        TextButton(onPressed: () => setState(() {
              _register = !_register;
              _message = null;
            }), child: Text(_register ? 'Ich habe schon ein Konto' : 'Neu hier? Konto erstellen')),
        if (!_register) TextButton(onPressed: _resetPassword, child: const Text('Passwort vergessen')),
      ];

  List<Widget> _account(User user) {
    final meta = user.userMetadata?['display_name'];
    final name = (meta is String && meta.trim().isNotEmpty) ? meta : null;
    return [
      Card(child: ListTile(leading: const Icon(Icons.person_outline), title: Text(name ?? 'Angemeldet'), subtitle: Text(user.email ?? ''))),
      const SizedBox(height: 8),
      if (user.appMetadata['platform_admin'] == true)
        Card(child: ListTile(leading: const Icon(Icons.admin_panel_settings_outlined), title: const Text('Administration'), subtitle: const Text('Vereine prüfen, Meldungen ansehen'), onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const AdminScreen())))),
      Card(child: ListTile(leading: const Icon(Icons.logout), title: const Text('Abmelden'), onTap: () => db.auth.signOut())),
      Card(child: ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Konto löschen'), onTap: _confirmDelete)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final user = db.auth.currentUser;
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Profil & Zugang', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      if (user == null) ..._authForm() else ..._account(user),
      const SizedBox(height: 16),
      const ThemePicker(),
      const SizedBox(height: 8),
      Card(child: ListTile(leading: const Icon(Icons.info_outline), title: const Text('Impressum'), onTap: () => _openLegal('Impressum', impressumSections))),
      Card(child: ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('Datenschutz'), onTap: () => _openLegal('Datenschutz', datenschutzSections))),
    ]);
  }
}

class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.title, required this.sections});
  final String title;
  final List<List<String>> sections;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          for (final s in sections) ...[
            Text(s[0], style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(s[1], style: const TextStyle(height: 1.4)),
            const SizedBox(height: 16),
          ],
        ]),
      );
}

// Hinweis: Texte vor einer größeren Verbreitung rechtlich prüfen lassen.
const impressumSections = <List<String>>[
  ['Hinweis', 'Stand: Dezember 2026.'],
  ['Datenquellen', 'Die Koordinaten der Postleitzahlen für die Umkreissuche stammen von GeoNames (geonames.org) und stehen unter der Lizenz Creative Commons Attribution 4.0.'],
  ['Anbieter (Angaben gemäß § 5 DDG)', 'Waldemar Adamowicz\nVirchowstrasse 23\n02977 Hoyerswerda'],
  ['Kontakt', 'E-Mail: foresti@web.de'],
  ['Inhalte von Nutzern', 'Spielgesuche und Vereinsangaben werden von Nutzern eingestellt. Auf Hinweise zu rechtswidrigen Inhalten reagieren wir und entfernen sie.'],
  ['Vermittlung', 'Die App vermittelt Kontakte zwischen Vereinen. Eine offizielle Verlegung von Pflichtspielen wird durch die App nicht genehmigt. Dafür gelten die Regeln des zuständigen Fußballverbandes.'],
];

const datenschutzSections = <List<String>>[
  ['Hinweis', 'Stand: Dezember 2026.'],
  ['Umkreissuche und Darstellung', 'Für die Umkreissuche kannst du deine Postleitzahl eingeben. Sie und dein gewähltes Farbdesign werden nur lokal auf deinem Gerät gespeichert und nicht an uns übertragen. Die Entfernung wird auf deinem Gerät aus den Postleitzahlen berechnet. Die Postleitzahl eines Vereins ist eine freiwillige Angabe des Vereins und sichtbar, sobald der Verein freigegeben ist.'],
  ['Verantwortlicher', 'Waldemar Adamowicz, Virchowstrasse 23, 02977 Hoyerswerda, E-Mail: foresti@web.de'],
  ['Welche Daten wir verarbeiten', 'E-Mail-Adresse, Passwort (nur als geschützter Hashwert), dein Name, Angaben zu deinem Verein und deinen Mannschaften sowie die von dir veröffentlichten Spielgesuche, Nachrichten an andere Vereine und Meldungen, die du abgibst. Im Transfermarkt zusätzlich Position, Altersgruppe, Spielklasse, Ort, eine Beschreibung und eine freiwillige Kontaktangabe, aber keinen Namen.'],
  ['Zweck und Rechtsgrundlage', 'Wir verarbeiten die Daten, um dein Konto bereitzustellen und Vereine miteinander zu vernetzen (Art. 6 Abs. 1 lit. b DSGVO).'],
  ['Besucherzählung', 'Wir zählen anonym, wie oft die App oder Seite geöffnet wird und wie viele Geräte pro Tag zugreifen. Gespeichert werden nur Zahlen pro Tag und Plattform (zum Beispiel Android oder Web), keine IP-Adressen, keine Nutzerkennungen und keine Verknüpfung mit deinem Konto. Auf deinem Gerät merkt sich die App dafür nur das Datum der letzten Zählung.'],
  ['Aushilfen, Merkliste und Tipp-Erinnerungen', 'Einträge unter Aushilfen (Schiedsrichter, Helfer, Spieler) sind für alle sichtbar, solange sie offen sind. Sie enthalten Verein, Datum, Ort und deinen Hinweistext, keine Kontaktdaten. Deine Merkliste ist nur für dich sichtbar. Für das Tippspiel legen wir dir Erinnerungen in der Glocke an, wenn Tipps für bald beginnende Spiele fehlen. Alles lässt sich löschen, und mit dem Löschen deines Kontos wird es entfernt.'],
  ['Öffentliche Vereinsseiten', 'Für jeden Verein, der freigegeben ist, erzeugen wir eine öffentliche Seite mit Vereinsname, Ort, Bundesland, Sportart, Zahl vereinbarter Spiele und den offenen Gesuchen. Kontaktdaten und Namen von Personen werden nicht gezeigt. Vereinsverantwortliche können die Seite jederzeit unter Verein bearbeiten abschalten. Sie verschwindet dann spätestens mit der nächsten täglichen Aktualisierung.'],
  ['Spielanfragen und Mitteilungen', 'Wenn dein Verein ein Spiel anfragt oder eine Anfrage beantwortet, speichern wir die Anfrage mit Datum, Verein und deiner optionalen Nachricht. Mitglieder der beiden beteiligten Vereine sehen sie. Zu neuen Nachrichten und Antworten legen wir dir kurze Mitteilungen an, die nur du siehst. Du kannst sie jederzeit löschen. Mit dem Löschen deines Kontos werden sie entfernt. Der Kalender-Knopf öffnet Google Kalender mit den Spieldaten, dabei wird nichts von uns gesendet.'],
  ['Tippspiel', 'Im Tippspiel speichern wir deinen frei gewählten Spitznamen, die Tipprunden, in denen du Mitglied bist, und deine Tipps. Mitglieder derselben Runde sehen deinen Spitznamen, deine Platzierung und deine Tipps, sobald das jeweilige Spiel begonnen hat. Beim Verlassen einer Runde oder beim Löschen deines Kontos werden deine Tipps gelöscht. Die Spielergebnisse holen wir automatisch von OpenLigaDB. Dabei werden keine Daten von dir übertragen. Es geht nur um Punkte und Ehre, es gibt keine Einsätze und keine Preise.'],
  ['Dienstleister', 'Für Datenbank und Anmeldung nutzen wir Supabase. Die Daten liegen auf Servern in Frankfurt am Main (EU).'],
  ['Sichtbarkeit', 'Spielgesuche aktiver Vereine sind für alle Nutzer sichtbar. Wir kontrollieren Vereine im Nachhinein und sperren sie bei Verstößen. Platzangebote der Platzbörse und Hallen-Events sind nur für angemeldete Nutzer sichtbar; Hallen-Events werden nach dem Veranstaltungstag nicht mehr angezeigt. Flyer und Bilder, die Vereine zu Events hochladen, sind ebenfalls nur für angemeldete Nutzer sichtbar und werden mit dem Event gelöscht. Das Gleiche gilt für Bilder, die Spieler zu ihrem Gesuch hochladen, zum Beispiel ihren Werdegang: Sie sind nur für angemeldete Nutzer sichtbar und werden mit dem Gesuch oder mit deinem Konto gelöscht. Deine E-Mail-Adresse und dein Name sind für andere Nutzer nicht sichtbar. Nachrichten sehen nur die Mitglieder der beiden beteiligten Vereine. Transfer-Gesuche sind nur für angemeldete Nutzer sichtbar und werden spätestens nach 90 Tagen nicht mehr angezeigt.'],
  ['Speicherdauer', 'Wir speichern deine Daten, solange dein Konto besteht. Nach einer Löschung deines Kontos werden deine Spielgesuche und Nachrichten anonymisiert. Vereine, die nur du verwaltet hast, werden samt Inhalt gelöscht. Meldungen speichern wir nur so lange, wie es für ihre Bearbeitung nötig ist.'],
  ['Deine Rechte', 'Du hast das Recht auf Auskunft, Berichtigung, Löschung, Einschränkung der Verarbeitung, Datenübertragbarkeit und Widerspruch. Schreibe dazu an die oben genannte E-Mail-Adresse.'],
  ['Beschwerderecht', 'Du kannst dich bei einer Datenschutz-Aufsichtsbehörde beschweren, zum Beispiel bei der Behörde deines Bundeslandes.'],
];
