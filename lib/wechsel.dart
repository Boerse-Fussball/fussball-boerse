import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'config.dart';
import 'sports.dart';
import 'theme.dart';

/// Landesverbände je Bundesland (Fußball). Wo es mehrere gibt, richtet sich der
/// Verband nach der Region des Vereins.
const verbandProLand = <String, String>{
  'Baden-Württemberg': 'Badischer Fußballverband, Südbadischer Fußball-Verband oder Württembergischer Fußballverband (je nach Region)',
  'Bayern': 'Bayerischer Fußball-Verband (BFV)',
  'Berlin': 'Berliner Fußball-Verband (BFV)',
  'Brandenburg': 'Fußball-Landesverband Brandenburg (FLB)',
  'Bremen': 'Bremer Fußball-Verband (BFV)',
  'Hamburg': 'Hamburger Fußball-Verband (HFV)',
  'Hessen': 'Hessischer Fußball-Verband (HFV)',
  'Mecklenburg-Vorpommern': 'Landesfußballverband Mecklenburg-Vorpommern (LFV M-V)',
  'Niedersachsen': 'Niedersächsischer Fußballverband (NFV)',
  'Nordrhein-Westfalen': 'Fußballverband Niederrhein, Fußball-Verband Mittelrhein oder Fußball- und Leichtathletik-Verband Westfalen (je nach Region)',
  'Rheinland-Pfalz': 'Fußballverband Rheinland oder Südwestdeutscher Fußballverband (je nach Region)',
  'Saarland': 'Saarländischer Fußballverband (SFV)',
  'Sachsen': 'Sächsischer Fußball-Verband (SFV)',
  'Sachsen-Anhalt': 'Fußballverband Sachsen-Anhalt (FSA)',
  'Schleswig-Holstein': 'Schleswig-Holsteinischer Fußballverband (SHFV)',
  'Thüringen': 'Thüringer Fußball-Verband (TFV)',
};

class _Deadline {
  _Deadline(this.date, this.title, this.hint);
  final DateTime date;
  final String title;
  final String hint;
}

List<_Deadline> _upcoming(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final all = <_Deadline>[];
  for (final y in [now.year, now.year + 1]) {
    all.add(_Deadline(DateTime(y, 1, 31), 'Winter: Antrag auf Spielerlaubnis', 'Letzter Tag der Wechselperiode II. Der neue Verein muss den Antrag bis dahin einreichen.'));
    all.add(_Deadline(DateTime(y, 6, 30), 'Sommer: Abmeldung', 'Bis hierhin musst du dich abmelden, damit du in der Wechselperiode I (1.7.–31.8.) wechseln kannst.'));
    all.add(_Deadline(DateTime(y, 8, 31), 'Sommer: Antrag auf Spielerlaubnis', 'Letzter Tag der Wechselperiode I. Der neue Verein muss den Antrag bis dahin einreichen.'));
    all.add(_Deadline(DateTime(y, 12, 31), 'Winter: Abmeldung', 'Bis hierhin musst du dich abmelden, damit du in der Wechselperiode II (1.–31.1.) wechseln kannst.'));
  }
  all.removeWhere((d) => d.date.isBefore(today));
  all.sort((a, b) => a.date.compareTo(b.date));
  return all.take(3).toList();
}

String _d(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

String _inDays(DateTime date, DateTime now) {
  final n = date.difference(DateTime(now.year, now.month, now.day)).inDays;
  if (n == 0) return 'heute';
  if (n == 1) return 'morgen';
  return 'in $n Tagen';
}

const _letterKinds = <String>[
  'Abmeldung beim alten Verein',
  'Bitte um Zustimmung zum Wechsel',
  'Kündigung der Mitgliedschaft',
  'Anfrage beim neuen Verein',
];

class WechselRatgeberScreen extends StatefulWidget {
  const WechselRatgeberScreen({super.key});

  @override
  State<WechselRatgeberScreen> createState() => _WechselRatgeberScreenState();
}

class _WechselRatgeberScreenState extends State<WechselRatgeberScreen> {
  final _name = TextEditingController();
  final _born = TextEditingController();
  final _street = TextEditingController();
  final _city = TextEditingController();
  final _oldClub = TextEditingController();
  final _newClub = TextEditingController();
  final _team = TextEditingController();
  final _lastGame = TextEditingController();
  String _kind = _letterKinds.first;
  String? _land;
  bool _minor = false;
  String? _message;

  @override
  void dispose() {
    for (final c in [_name, _born, _street, _city, _oldClub, _newClub, _team, _lastGame]) {
      c.dispose();
    }
    super.dispose();
  }

  String _v(TextEditingController c, String fallback) => c.text.trim().isEmpty ? fallback : c.text.trim();

  String _letter() {
    final now = DateTime.now();
    final name = _v(_name, '[Dein Name]');
    final sport = sportNotifier.value;
    final ort = _city.text.trim().replaceFirst(RegExp(r'^\d{4,5}\s*'), '');
    final dateline = '${ort.isEmpty ? '[Ort]' : ort}, den ${_d(now)}';
    final sender = '$name\n${_v(_street, '[Straße und Hausnummer]')}\n${_v(_city, '[PLZ und Ort]')}';
    final born = _v(_born, '[Geburtsdatum]');
    final team = _team.text.trim().isEmpty ? '' : ', Mannschaft/Altersklasse: ${_team.text.trim()}';
    final last = _lastGame.text.trim().isEmpty ? '' : '\nMein letztes Spiel für Ihren Verein war am ${_lastGame.text.trim()}.';
    final oldClub = _v(_oldClub, '[bisheriger Verein]');
    final newClub = _v(_newClub, '[neuer Verein]');
    final sign = _minor
        ? '\n\n\n______________________          ______________________\nUnterschrift Spieler/in          Unterschrift Erziehungsberechtigte(r)'
        : '\n\n\n______________________\nUnterschrift';
    switch (_kind) {
      case 'Abmeldung beim alten Verein':
        return '$sender\n\nEINSCHREIBEN\n\n$oldClub\n\n$dateline\n\n'
            'Betreff: Abmeldung als Spieler/in ($sport)\n\n'
            'Sehr geehrte Damen und Herren,\n\n'
            'hiermit melde ich mich mit sofortiger Wirkung als Spieler/in bei Ihrem Verein ab und beantrage damit die Aufhebung meiner Spielberechtigung bei Ihnen.\n\n'
            'Name: $name\nGeburtsdatum: $born\nSportart: $sport$team$last\n\n'
            'Ich bitte Sie, die Abmeldung innerhalb der vorgeschriebenen Frist von 14 Tagen zu bearbeiten, mir den Eingang dieses Schreibens zu bestätigen und die erforderlichen Eintragungen vorzunehmen beziehungsweise den Spielerpass freizugeben.\n\n'
            'Mit sportlichen Grüßen$sign';
      case 'Bitte um Zustimmung zum Wechsel':
        return '$sender\n\n$oldClub\n\n$dateline\n\n'
            'Betreff: Bitte um Zustimmung zum Vereinswechsel\n\n'
            'Sehr geehrte Damen und Herren,\n\n'
            'ich möchte zum nächstmöglichen Zeitpunkt zum Verein $newClub wechseln und habe mich bei Ihnen abgemeldet beziehungsweise melde mich mit diesem Schreiben ab.\n\n'
            'Damit ich beim neuen Verein sofort spielberechtigt bin, bitte ich Sie um Ihre Zustimmung zum Vereinswechsel und um den Verzicht auf eine Ablöse oder Entschädigung. Ich danke Ihnen für die gemeinsame Zeit und die Unterstützung.\n\n'
            'Name: $name\nGeburtsdatum: $born\nSportart: $sport$team$last\n\n'
            'Bitte teilen Sie mir Ihre Entscheidung in den nächsten Tagen schriftlich mit.\n\n'
            'Mit sportlichen Grüßen$sign';
      case 'Kündigung der Mitgliedschaft':
        return '$sender\n\nEINSCHREIBEN\n\n$oldClub\n– Vorstand / Geschäftsstelle –\n\n$dateline\n\n'
            'Betreff: Kündigung meiner Vereinsmitgliedschaft\n\n'
            'Sehr geehrte Damen und Herren,\n\n'
            'hiermit kündige ich meine Mitgliedschaft in Ihrem Verein fristgerecht zum nächstmöglichen Termin gemäß Satzung.\n\n'
            'Name: $name\nGeburtsdatum: $born\n\n'
            'Bitte bestätigen Sie mir die Kündigung und das Beendigungsdatum schriftlich. Eventuelle Einzugsermächtigungen für den Mitgliedsbeitrag widerrufe ich zum Ende der Mitgliedschaft.\n\n'
            'Mit freundlichen Grüßen$sign';
      default:
        return '$sender\n\n$newClub\n\n$dateline\n\n'
            'Betreff: Anfrage zum Vereinswechsel ($sport)\n\n'
            'Sehr geehrte Damen und Herren,\n\n'
            'ich spiele aktuell bei $oldClub und möchte zur nächsten Wechselperiode gern zu Ihrem Verein wechseln. Gern komme ich zu einem Probetraining vorbei.\n\n'
            'Name: $name\nGeburtsdatum: $born\nSportart: $sport$team\n\n'
            'Bitte teilen Sie mir mit, welche Unterlagen Sie für den Antrag auf Spielerlaubnis benötigen und bis wann Sie diesen bei Ihrem Landesverband einreichen müssen.\n\n'
            'Mit sportlichen Grüßen$sign';
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _letter()));
    if (!mounted) return;
    setState(() => _message = 'Der Brief liegt in der Zwischenablage. Füge ihn in ein Textprogramm oder eine Nachricht ein.');
  }

  Widget _field(TextEditingController c, String label, {String? hint, TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(controller: c, keyboardType: type, onChanged: (_) => setState(() => _message = null), decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder())),
      );

  Widget _step(int n, String title, String body) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(radius: 13, backgroundColor: accent(context), child: Text('$n', style: TextStyle(color: AppColors.onNeon == Colors.black && isDark(context) ? Colors.black : Colors.white, fontWeight: FontWeight.w800, fontSize: 13))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(body, style: const TextStyle(fontSize: 13.5, height: 1.35)),
          ])),
        ]),
      );

  Widget _rule(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.check_circle_outline, size: 17, color: accent(context))),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13.5, height: 1.35))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final deadlines = _upcoming(now);
    final football = sportNotifier.value == 'Fußball';
    return Scaffold(
      appBar: AppBar(title: const Text('Vereinswechsel-Ratgeber')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
        if (!football)
          InfoBox(title: 'Fristen gelten für den Fußball', body: 'Die Fristen und Regeln auf dieser Seite beschreiben den Fußball. ${sportNotifier.value} hat einen eigenen Fachverband mit eigenen Regeln. Frage dort nach der Passstelle oder Spielberechtigung. Die Briefvorlagen kannst du trotzdem nutzen.'),
        const SectionTitle('Nächste Fristen'),
        for (final d in deadlines)
          AppCard(
            child: Row(children: [
              Container(
                width: 56,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(color: fieldColor(context), borderRadius: BorderRadius.circular(12)),
                child: Column(children: [
                  Text('${d.date.day}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  Text(['Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'][d.date.month - 1], style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ]),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${_d(d.date)} · ${_inDays(d.date, now)}', style: TextStyle(color: accent(context), fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 2),
                Text(d.hint, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
              ])),
            ]),
          ),
        const SectionTitle('So wechselst du Schritt für Schritt'),
        AppCard(child: Column(children: [
          _step(1, 'Sprich mit deinem Trainer', 'Sag es dem Verein offen. Das vermeidet Streit und erleichtert die Zustimmung.'),
          _step(2, 'Neuen Verein finden', 'Probetraining ausmachen und klären, ob der neue Verein dich aufnimmt.'),
          _step(3, 'Schriftlich abmelden', 'Nutze die Vorlage unten und schicke sie per Einschreiben an deinen alten Verein. Bewahre den Beleg auf. Meist zählt der Poststempel.'),
          _step(4, 'Neuen Verein beauftragen', 'Der neue Verein stellt den Antrag auf Spielerlaubnis bei der Passstelle des Landesverbands, innerhalb der Wechselperiode.'),
          _step(5, 'Zustimmung klären', 'Stimmt der alte Verein zu, darfst du meist sofort spielen. Ohne Zustimmung gelten Wartefristen oder eine Entschädigung.'),
          _step(6, 'Erst spielen, wenn die Erlaubnis da ist', 'Warte auf die Bestätigung der Spielerlaubnis. Ein Einsatz ohne Berechtigung kann bestraft werden.'),
        ])),
        const SectionTitle('Die wichtigsten Regeln (Fußball, Amateure)'),
        AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _rule('Es gibt zwei Wechselperioden: Sommer vom 1. Juli bis 31. August, Winter vom 1. bis 31. Januar.'),
          _rule('Abmeldung: für den Sommer bis 30. Juni, für den Winter bis 31. Dezember. Die Form legt dein Landesverband fest, meist Einschreiben (Poststempel) oder online über den neuen Verein.'),
          _rule('Der alte Verein muss eine Abmeldung innerhalb von 14 Tagen bearbeiten. Tut er das nicht, kann er sein Recht auf Zustimmung verlieren.'),
          _rule('Der neue Verein beantragt die Spielerlaubnis bis zum Ende der Wechselperiode (31.8. oder 31.1.).'),
          _rule('Stimmt der alte Verein zu, gibt es in der Regel sofort die Spielberechtigung. Ohne Zustimmung gelten Wartefristen. Im Sommer kann die Zustimmung durch eine Entschädigung ersetzt werden.'),
          _rule('Hast du seit mindestens sechs Monaten kein Spiel mehr bestritten (auch kein Freundschaftsspiel oder Turnier), entfällt die Wartefrist.'),
          _rule('Das Abmeldedatum darf nicht vor deinem letzten Einsatz liegen. Rückdatieren wird nicht anerkannt.'),
          _rule('Für Jugendliche und Vertragsspieler gelten abweichende Regeln. Frage dort bei deinem Landesverband nach.'),
        ])),
        const SectionTitle('Dein Landesverband'),
        AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PickerField(label: 'Bundesland', value: _land, options: bundeslaender, onSelected: (v) => setState(() => _land = v)),
          if (_land != null) ...[
            const SizedBox(height: 12),
            Text(verbandProLand[_land] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('Suche auf der Webseite des Verbands nach „Passstelle“ oder „Vereinswechsel“. Dort stehen die genauen Fristen, Gebühren und das Online-Portal.', style: TextStyle(fontSize: 13, color: AppColors.muted)),
          ],
        ])),
        const SectionTitle('Briefvorlage erstellen'),
        AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PickerField(label: 'Welcher Brief?', value: _kind, options: _letterKinds, onSelected: (v) => setState(() {
                _kind = v;
                _message = null;
              })),
          const SizedBox(height: 14),
          _field(_name, 'Dein Name'),
          _field(_born, 'Geburtsdatum', hint: 'TT.MM.JJJJ', type: TextInputType.datetime),
          _field(_street, 'Straße und Hausnummer'),
          _field(_city, 'PLZ und Ort'),
          _field(_oldClub, 'Bisheriger Verein'),
          _field(_newClub, 'Neuer Verein'),
          _field(_team, 'Mannschaft oder Altersklasse (optional)'),
          if (_kind == 'Abmeldung beim alten Verein' || _kind == 'Bitte um Zustimmung zum Wechsel') _field(_lastGame, 'Datum deines letzten Spiels (optional)', hint: 'TT.MM.JJJJ'),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _minor,
            onChanged: (v) => setState(() => _minor = v ?? false),
            title: const Text('Ich bin unter 18 Jahre alt', style: TextStyle(fontSize: 14)),
            subtitle: const Text('Dann unterschreiben auch die Erziehungsberechtigten.', style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: fieldColor(context), borderRadius: BorderRadius.circular(12)),
            child: SelectableText(_letter(), style: const TextStyle(fontSize: 13, height: 1.4)),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _copy, icon: const Icon(Icons.copy), label: const Text('Brief kopieren')),
          if (_message != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_message!, style: TextStyle(color: accent(context), fontSize: 13))),
          const SizedBox(height: 6),
          const Text('Deine Angaben bleiben auf deinem Gerät und werden nicht gespeichert. Drucke den Brief aus, unterschreibe ihn und schicke ihn per Einschreiben.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
        ])),
        const SizedBox(height: 4),
        const InfoBox(title: 'Wichtiger Hinweis', body: 'Grundlage sind die DFB-Spielordnung und Hinweise mehrerer Landesverbände (zuletzt Saison 2025/26). Die Regeln und Fristen können sich ändern und unterscheiden sich je nach Landesverband und Altersklasse. Das ist keine Rechtsberatung. Maßgeblich ist die Spielordnung deines Landesverbands.'),
      ]),
    );
  }
}
