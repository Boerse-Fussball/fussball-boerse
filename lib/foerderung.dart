import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'mehr.dart';
import 'share.dart';
import 'theme.dart';

/// Stand der Programmdaten. Bei jeder Prüfung der Programme anpassen.
const foerderStand = '25.12.2026';

const foerderZwecke = <String>['Geräte', 'Training', 'Schiedsrichter und Ehrenamt', 'Platz und Vereinsheim', 'Barrierefreiheit'];

class FoerderProgramm {
  const FoerderProgramm({
    required this.titel,
    required this.geber,
    required this.zwecke,
    required this.kurz,
    required this.hoehe,
    required this.bedingungen,
    required this.weg,
    required this.url,
    this.land,
    this.frist,
    this.fristHinweis,
    this.quote,
    this.hoechstens,
    this.mindestkosten,
  });

  final String titel, geber, kurz, hoehe, weg, url;
  final List<String> zwecke, bedingungen;

  /// Bundesland oder null für bundesweit.
  final String? land;

  /// Zuletzt amtlich bestätigte Frist (JJJJ-MM-TT), null bei laufender Antragstellung.
  final String? frist;
  final String? fristHinweis;

  /// Höchster Förderanteil in Prozent, Obergrenze und Mindestkosten in Euro.
  final int? quote, hoechstens, mindestkosten;
}

const foerderProgramme = <FoerderProgramm>[
  FoerderProgramm(
    titel: 'Breitensportentwicklung',
    geber: 'Landessportbund Sachsen',
    land: 'Sachsen',
    zwecke: ['Training'],
    kurz: 'Zuschuss für den Trainingsbetrieb, vor allem für lizenzierte Übungsleiter und Trainer sowie Übungsgruppen.',
    hoehe: 'Feste Pauschalen je nach Mitgliederzahl und Lizenzen. Für neue Lizenzen aus 2026 gibt es zusätzlich bis zu 200 €.',
    bedingungen: [
      'Gemeinnütziger Verein und Mitglied im Landessportbund',
      'Bestandsmeldung bis 31. Januar abgegeben',
      'Mindestbeitrag: 20 € für Kinder und Jugendliche, 40 € für Erwachsene',
      'Verwendungsnachweis des Vorjahres liegt bei',
    ],
    weg: 'Online im VereinsPortal des Landessportbundes. Antrag ausdrucken, unterschreiben und wieder hochladen.',
    url: 'https://www.sport-fuer-sachsen.de/sportfoerderung',
    frist: '2027-01-31',
  ),
  FoerderProgramm(
    titel: 'Erwerb eines Großsportgerätes',
    geber: 'Landessportbund Sachsen',
    land: 'Sachsen',
    zwecke: ['Geräte'],
    kurz: 'Zuschuss für ein größeres Sportgerät, das dem Verein gehört.',
    hoehe: 'In der Regel bis zu 50 %. Das Gerät kostet mindestens 1.000 € und meist höchstens 5.000 €.',
    bedingungen: [
      'Gemeinnütziger Verein und Mitglied im Landessportbund',
      'Drei vergleichbare Angebote',
      'Erst nach dem Antrag bestellen, Kauf zwischen 1. Januar und 31. Oktober',
      'Ab 5.000 € Gerätepreis ist eine Befürwortung des Landesfachverbands nötig',
      'Keine Kleingeräte, keine persönliche Ausrüstung, keine Einbaugeräte',
    ],
    weg: 'Online im VereinsPortal des Landessportbundes, zusammen mit den drei Angeboten.',
    url: 'https://www.sport-fuer-sachsen.de/sportfoerderung',
    frist: '2027-03-31',
    quote: 50,
    mindestkosten: 1000,
  ),
  FoerderProgramm(
    titel: 'Ehrenamt stärken im Sport',
    geber: 'Landessportbund Sachsen',
    land: 'Sachsen',
    zwecke: ['Schiedsrichter und Ehrenamt'],
    kurz: 'Ausbildung und Ausstattung für Schiedsrichter, nachrangig auch Ausstattung für Trainer und Übungsleiter.',
    hoehe: 'Bis zu 95 %, höchstens 1.000 € im Jahr. Bei über 500 Mitgliedern oder mit Engagementkonzept bis 2.000 €. Je nach Antragslage kann der Anteil niedriger sein.',
    bedingungen: [
      'Gemeinnütziger Verein und Mitglied im Landessportbund',
      'Beantragte Summe mindestens 100 €',
      'Erst nach dem Antrag beginnen, Abschluss und Nachweise bis 31. Oktober',
      'Keine Verpflegung, Übernachtung oder Fahrtkosten',
    ],
    weg: 'Online im VereinsPortal des Landessportbundes, mit unterschriebenem Antrag und Angebot.',
    url: 'https://www.sport-fuer-sachsen.de/sportfoerderung',
    frist: '2027-03-31',
    quote: 95,
    hoechstens: 1000,
  ),
  FoerderProgramm(
    titel: 'Wir für Sachsen',
    geber: 'Freistaat Sachsen, Bürgerstiftung Dresden',
    land: 'Sachsen',
    zwecke: ['Schiedsrichter und Ehrenamt'],
    kurz: 'Monatliche Aufwandsentschädigung für Ehrenamtliche. Der Verein beantragt sie und gibt sie weiter.',
    hoehe: '40 € im Monat je Person, soweit Haushaltsmittel da sind.',
    bedingungen: [
      'Mindestens 20 Stunden Ehrenamt im Monat',
      'Antrag immer im Herbst für das folgende Jahr',
    ],
    weg: 'Nur online über das Förderportal der Bürgerstiftung Dresden.',
    url: 'https://www.wfs-foerderportal.de/',
    frist: '2026-10-31',
  ),
  FoerderProgramm(
    titel: 'Sportstättenförderung',
    geber: 'Sächsische Aufbaubank (SAB)',
    land: 'Sachsen',
    zwecke: ['Platz und Vereinsheim'],
    kurz: 'Zuschuss für Bau, Sanierung und Modernisierung von Sportanlagen.',
    hoehe: 'Höchstens 50 %. Das Vorhaben muss mindestens 5.000 € kosten.',
    bedingungen: [
      'Gemeinnütziger Sportverein mit Sitz in Sachsen',
      'Mindestens 10 % Eigenmittel',
      'Nutzungs- oder Belegungsplan als Nachweis des Bedarfs',
      'Nicht vor dem Antrag beginnen. Ab 100.000 € erst nach dem Bescheid',
      'Keine Vereinsgaststätten, Tribünen oder Stellplätze',
    ],
    weg: 'Online im Förderportal der SAB. Der Landessportbund berät vorher.',
    url: 'https://www.sport-fuer-sachsen.de/sportstaetten/foerderung',
    fristHinweis: 'Bis 200.000 € ganzjährig, darüber bis 30. September für das Folgejahr',
    quote: 50,
    mindestkosten: 5000,
  ),
  FoerderProgramm(
    titel: 'Lieblingsplätze für alle',
    geber: 'Landkreis oder kreisfreie Stadt',
    land: 'Sachsen',
    zwecke: ['Barrierefreiheit', 'Platz und Vereinsheim'],
    kurz: 'Zuschuss zum Abbau von Barrieren, zum Beispiel Rampe oder barrierefreies WC in öffentlich zugänglichen Sportstätten.',
    hoehe: 'Bis zu 100 %, höchstens 25.000 € je Vorhaben.',
    bedingungen: [
      'Die Einrichtung ist öffentlich zugänglich',
      'Mieter und Pächter brauchen die Zustimmung des Eigentümers',
    ],
    weg: 'Beim Landkreis oder der kreisfreien Stadt. Die Fristen sind je Landkreis verschieden, angezeigt wird die des Landkreises Bautzen.',
    url: 'https://www.landkreis-bautzen.de/barrieren-abbauen-jetzt-foerderung-beantragen-17387.php',
    frist: '2026-11-30',
    quote: 100,
    hoechstens: 25000,
  ),
  FoerderProgramm(
    titel: 'Mikroförderprogramm Ehrenamt',
    geber: 'Deutsche Stiftung für Engagement und Ehrenamt',
    zwecke: ['Schiedsrichter und Ehrenamt'],
    kurz: 'Kleine Projekte, um Ehrenamtliche zu gewinnen und zu halten, zum Beispiel Werbung, Workshops oder ein Helfertag.',
    hoehe: 'Bis zu 1.500 € je Projekt.',
    bedingungen: [
      'Überwiegend ehrenamtlich getragene, gemeinnützige Organisation',
      'Schwerpunkt auf ländlichen und strukturschwachen Regionen',
      'Projekt bis Jahresende abgeschlossen',
    ],
    weg: 'Online im Förderportal der Stiftung, am besten sechs Wochen vor Beginn.',
    url: 'https://www.deutsche-stiftung-engagement-und-ehrenamt.de/mikrofoerderprogramm/',
    fristHinweis: 'Laufend im Jahr. 2026 war am 1. November Schluss, den Start für 2027 bitte auf der Seite prüfen',
    hoechstens: 1500,
  ),
];

/// Nächste Frist. [sicher] ist falsch, wenn nur das Vorjahresdatum fortgeschrieben ist.
({DateTime datum, bool sicher})? naechsteFrist(FoerderProgramm p, DateTime now) {
  final f = p.frist;
  if (f == null) return null;
  final teile = f.split('-').map(int.parse).toList();
  final heute = DateTime.utc(now.year, now.month, now.day);
  var d = DateTime.utc(teile[0], teile[1], teile[2]);
  var sicher = true;
  while (d.isBefore(heute)) {
    d = DateTime.utc(d.year + 1, teile[1], teile[2]);
    sicher = false;
  }
  return (datum: d, sicher: sicher);
}

int tageBis(DateTime datum, DateTime now) => datum.difference(DateTime.utc(now.year, now.month, now.day)).inDays;

List<FoerderProgramm> passendeProgramme(String land, String? zweck, DateTime now) {
  final list = foerderProgramme.where((p) => (p.land == null || p.land == land) && (zweck == null || p.zwecke.contains(zweck))).toList();
  int rang(FoerderProgramm p) {
    final f = naechsteFrist(p, now);
    return f == null ? 1 << 30 : tageBis(f.datum, now);
  }

  list.sort((a, b) => rang(a).compareTo(rang(b)));
  return list;
}

String euro(int betrag) {
  final s = betrag.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '$b €';
}

/// Grobe Obergrenze der Förderung für die angegebenen Gesamtkosten.
String? schaetzung(FoerderProgramm p, int? kosten) {
  if (kosten == null || kosten <= 0) return null;
  if (p.mindestkosten != null && kosten < p.mindestkosten!) return 'Bei ${euro(kosten)} nicht möglich, nötig sind mindestens ${euro(p.mindestkosten!)}.';
  if (p.quote == null && p.hoechstens == null) return null;
  var max = p.quote == null ? kosten : kosten * p.quote! ~/ 100;
  if (p.hoechstens != null && max > p.hoechstens!) max = p.hoechstens!;
  return 'Bei ${euro(kosten)} Kosten bis zu etwa ${euro(max)}.';
}

int? leseEuro(String s) => int.tryParse(s.split(',').first.replaceAll(RegExp(r'[^0-9]'), ''));

String _datum(DateTime d) => '${zwei(d.day)}.${zwei(d.month)}.${d.year}';

class FoerderEntryCard extends StatelessWidget {
  const FoerderEntryCard({super.key});
  @override
  Widget build(BuildContext context) => AppCard(
        accent: AppColors.gold,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FoerderScreen())),
        child: const Row(children: [
          Icon(Icons.savings_outlined, color: AppColors.gold, size: 30),
          SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Förderung und Sponsoren', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              Text('Fördergeld für deinen Verein finden, mit Fristen und Textvorlagen.'),
            ]),
          ),
          Icon(Icons.chevron_right),
        ]),
      );
}

class FoerderScreen extends StatefulWidget {
  const FoerderScreen({super.key, this.now});
  final DateTime? now;
  @override
  State<FoerderScreen> createState() => _FoerderScreenState();
}

class _FoerderScreenState extends State<FoerderScreen> {
  String _land = 'Sachsen';
  String? _zweck;
  final _kosten = TextEditingController();

  @override
  void dispose() {
    _kosten.dispose();
    super.dispose();
  }

  Widget _frist(FoerderProgramm p, DateTime now) {
    final f = naechsteFrist(p, now);
    if (f == null) return InfoPill(Icons.event_available_outlined, p.fristHinweis ?? 'Laufend');
    final n = tageBis(f.datum, now);
    final wann = n == 0 ? 'heute' : (n == 1 ? 'morgen' : 'noch $n Tage');
    return InfoPill(Icons.event_outlined, f.sicher ? 'Frist ${_datum(f.datum)}, $wann' : 'Voraussichtlich bis ${_datum(f.datum)}');
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now ?? DateTime.now();
    final kosten = leseEuro(_kosten.text);
    final liste = passendeProgramme(_land, _zweck, now);
    return Scaffold(
      appBar: AppBar(title: const Text('Förderung und Sponsoren')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        PickerField(label: 'Bundesland', value: _land, options: bundeslaender, onSelected: (v) => setState(() => _land = v)),
        const SizedBox(height: 14),
        const Text('Wofür braucht ihr Geld?', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          ChoiceChip(label: const Text('Alles'), selected: _zweck == null, onSelected: (_) => setState(() => _zweck = null)),
          for (final z in foerderZwecke) ChoiceChip(label: Text(z), selected: _zweck == z, onSelected: (_) => setState(() => _zweck = z)),
        ]),
        const SizedBox(height: 14),
        TextField(
          controller: _kosten,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Geschätzte Kosten in Euro (freiwillig)', border: OutlineInputBorder()),
        ),
        SectionTitle('Passende Programme', trailing: '${liste.length}'),
        if (_land != 'Sachsen')
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: InfoBox(
              title: 'Landesprogramme gibt es hier bisher nur für Sachsen',
              body: 'Für dein Bundesland siehst du nur bundesweite Programme. Frag zusätzlich bei deinem Landessportbund und deinem Kreissportbund nach.',
            ),
          ),
        if (liste.isEmpty) const InfoBox(title: 'Nichts gefunden', body: 'Wähle „Alles“ oder versuche es mit einer Sponsorenanfrage.'),
        for (final p in liste)
          AppCard(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FoerderDetailScreen(programm: p, kosten: _kosten.text, frist: _frist(p, now)))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.titel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text(p.geber, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              const SizedBox(height: 6),
              Text(p.kurz),
              if (schaetzung(p, kosten) != null)
                Padding(padding: const EdgeInsets.only(top: 6), child: Text(schaetzung(p, kosten)!, style: const TextStyle(fontWeight: FontWeight.w700))),
              const SizedBox(height: 10),
              _frist(p, now),
            ]),
          ),
        const SectionTitle('Sponsoren ansprechen'),
        AppCard(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FoerderTextScreen(kosten: _kosten.text))),
          child: const Row(children: [
            Icon(Icons.handshake_outlined, color: AppColors.gold, size: 28),
            SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sponsorenanfrage schreiben', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text('Fertiger Brief für Firmen in eurer Nähe.'),
              ]),
            ),
            Icon(Icons.chevron_right),
          ]),
        ),
        const SizedBox(height: 8),
        const InfoBox(
          title: 'Ohne Gewähr',
          body: 'Stand der Angaben: $foerderStand. Fristen und Beträge können sich ändern, es gilt immer die Seite des Fördergebers. Auf Förderung besteht kein Anspruch.',
        ),
      ]),
    );
  }
}

class FoerderDetailScreen extends StatelessWidget {
  const FoerderDetailScreen({super.key, required this.programm, required this.kosten, required this.frist});
  final FoerderProgramm programm;
  final String kosten;
  final Widget frist;

  Future<void> _oeffnen(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!await launchUrl(Uri.parse(programm.url), mode: LaunchMode.externalApplication)) throw Exception('nicht geöffnet');
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text('Die Seite ließ sich nicht öffnen: ${programm.url}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = programm;
    final s = schaetzung(p, leseEuro(kosten));
    const kopf = TextStyle(fontSize: 16, fontWeight: FontWeight.w800);
    return Scaffold(
      appBar: AppBar(title: const Text('Förderprogramm')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(p.titel, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        Text(p.geber, style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 12),
        Align(alignment: Alignment.centerLeft, child: frist),
        const SizedBox(height: 12),
        Text(p.kurz),
        const SizedBox(height: 18),
        const Text('Wie viel?', style: kopf),
        const SizedBox(height: 4),
        Text(p.hoehe),
        if (s != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s, style: const TextStyle(fontWeight: FontWeight.w700))),
        const SizedBox(height: 18),
        const Text('Was ihr braucht', style: kopf),
        const SizedBox(height: 4),
        for (final b in p.bedingungen)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  '), Expanded(child: Text(b))]),
          ),
        const SizedBox(height: 14),
        const Text('So beantragt ihr es', style: kopf),
        const SizedBox(height: 4),
        Text(p.weg),
        const SizedBox(height: 20),
        FilledButton.icon(onPressed: () => _oeffnen(context), icon: const Icon(Icons.open_in_new), label: const Text('Seite des Fördergebers öffnen')),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => FoerderTextScreen(programm: p, kosten: kosten))),
          icon: const Icon(Icons.edit_note),
          label: const Text('Begründung vorbereiten'),
        ),
        const SizedBox(height: 14),
        const Text('Stand: $foerderStand, ohne Gewähr.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
      ]),
    );
  }
}

/// Baut die Begründung für einen Förderantrag oder, ohne [programm], den Sponsorenbrief.
String foerderText({FoerderProgramm? programm, required String verein, required String ort, required String mitglieder, required String vorhaben, required String nutzen, required String kosten, required String name}) {
  String v(String s, String leer) => s.trim().isEmpty ? leer : s.trim();
  final k = leseEuro(kosten);
  final summe = k == null ? '[Kosten]' : euro(k);
  final wer = '${v(verein, '[Verein]')} aus ${v(ort, '[Ort]')}';
  final zahl = mitglieder.trim().isEmpty ? '' : ' Wir haben ${mitglieder.trim()} Mitglieder.';
  final was = v(vorhaben, '[Vorhaben]');
  final wozu = v(nutzen, '[Nutzen für Mitglieder und Ort]');
  if (programm != null) {
    return 'Begründung zum Antrag „${programm.titel}“\n\n'
        'Antragsteller: $wer\n'
        'Vorhaben: $was\n'
        'Gesamtkosten: $summe\n\n'
        'Über uns\nWir sind $wer.$zahl\n\n'
        'Warum wir das Vorhaben brauchen\n$wozu\n\n'
        'Finanzierung\nDie Gesamtkosten betragen voraussichtlich $summe. Ohne Zuschuss können wir das Vorhaben nicht oder nur später umsetzen. '
        'Den Teil, den die Förderung nicht deckt, bringen wir so auf: [Eigenmittel, Spenden oder Eigenleistung].\n\n'
        'Ansprechpartner: ${v(name, '[Name und Funktion]')}';
  }
  return 'Betreff: Unterstützung für ${v(verein, '[Verein]')}\n\n'
      'Sehr geehrte Damen und Herren,\n\n'
      'ich schreibe Ihnen für $wer.$zahl\n\n'
      'Wir planen folgendes Vorhaben: $was. Es kostet voraussichtlich $summe.\n\n'
      '$wozu\n\n'
      'Können Sie sich vorstellen, uns als Sponsor zu unterstützen? Schon ein Teilbetrag hilft uns weiter. '
      'Im Gegenzug können wir zum Beispiel Ihr Logo auf einem Banner am Platz oder auf unserer Vereinsseite zeigen.\n\n'
      'Ich stelle Ihnen das Vorhaben gern persönlich vor und freue mich auf Ihre Antwort.\n\n'
      'Mit sportlichen Grüßen\n${v(name, '[Name und Funktion]')}\n${v(verein, '[Verein]')}';
}

class FoerderTextScreen extends StatefulWidget {
  const FoerderTextScreen({super.key, this.programm, this.kosten = ''});
  final FoerderProgramm? programm;
  final String kosten;
  @override
  State<FoerderTextScreen> createState() => _FoerderTextState();
}

class _FoerderTextState extends State<FoerderTextScreen> {
  final _verein = TextEditingController();
  final _ort = TextEditingController();
  final _mitglieder = TextEditingController();
  final _vorhaben = TextEditingController();
  final _nutzen = TextEditingController();
  final _name = TextEditingController();
  late final _kosten = TextEditingController(text: widget.kosten);

  @override
  void initState() {
    super.initState();
    _vorbelegen();
  }

  Future<void> _vorbelegen() async {
    try {
      final clubs = await myApprovedClubs();
      if (!mounted || clubs.isEmpty) return;
      setState(() {
        if (_verein.text.isEmpty) _verein.text = clubs.first['name'] as String;
        if (_ort.text.isEmpty) _ort.text = clubs.first['city'] as String;
      });
    } catch (_) {
      // Ohne Anmeldung oder Netz bleiben die Felder leer.
    }
  }

  @override
  void dispose() {
    for (final c in [_verein, _ort, _mitglieder, _vorhaben, _nutzen, _name, _kosten]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _feld(TextEditingController c, String label, {bool zahl = false, int zeilen = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          maxLines: zeilen,
          keyboardType: zahl ? TextInputType.number : (zeilen > 1 ? TextInputType.multiline : TextInputType.text),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = widget.programm;
    final text = foerderText(
      programm: p,
      verein: _verein.text,
      ort: _ort.text,
      mitglieder: _mitglieder.text,
      vorhaben: _vorhaben.text,
      nutzen: _nutzen.text,
      kosten: _kosten.text,
      name: _name.text,
    );
    return Scaffold(
      appBar: AppBar(title: Text(p == null ? 'Sponsorenanfrage' : 'Begründung vorbereiten')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(p == null ? 'Fülle die Felder aus, der Brief entsteht darunter.' : 'Für „${p.titel}“. Den Text kannst du in den Antrag übernehmen, er ersetzt das Formular nicht.'),
        const SizedBox(height: 14),
        _feld(_verein, 'Verein'),
        _feld(_ort, 'Ort'),
        _feld(_mitglieder, 'Zahl der Mitglieder (freiwillig)', zahl: true),
        _feld(_vorhaben, 'Vorhaben, z. B. zwei neue Jugendtore'),
        _feld(_kosten, 'Kosten in Euro', zahl: true),
        _feld(_nutzen, 'Warum ist das wichtig? Wer hat etwas davon?', zeilen: 3),
        _feld(_name, 'Dein Name und deine Funktion'),
        const SectionTitle('Dein Text'),
        AppCard(child: SelectableText(text, style: const TextStyle(height: 1.4))),
        ShareButtons(text: text),
        const SizedBox(height: 14),
        const Text('Deine Eingaben bleiben auf diesem Gerät und werden nicht gespeichert.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
      ]),
    );
  }
}
