import 'package:flutter/material.dart';

void main() => runApp(const FussballBoerseApp());

class FussballBoerseApp extends StatelessWidget {
  const FussballBoerseApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF087A45);
    return MaterialApp(
      title: 'Fußball-Börse Deutschland',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: green, brightness: Brightness.light),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F7F6),
        appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: Color(0xFF17231D)),
        cardTheme: CardThemeData(color: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
      ),
      home: const HomeScreen(),
    );
  }
}

class MatchOffer {
  MatchOffer({required this.club, required this.team, required this.region, required this.date, required this.kind, required this.note});
  final String club, team, region, date, kind, note;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  String _query = '';
  String _kind = 'Alle';
  final List<MatchOffer> _offers = [
    MatchOffer(club: 'SV Beispielstadt', team: 'Herren', region: 'Sachsen · Dresden', date: '10.01.2027', kind: 'Gegner gesucht', note: 'Testspiel am Wochenende, Heim oder auswärts möglich.'),
    MatchOffer(club: 'FC Musterheim', team: 'A-Junioren', region: 'Berlin · Süd', date: '16.01.2027', kind: 'Spiel angeboten', note: 'Kunstrasen vorhanden. Anstoß nach Absprache.'),
    MatchOffer(club: 'TSV Nord', team: 'Frauen', region: 'Hamburg · Nord', date: '23.01.2027', kind: 'Gegner gesucht', note: 'Wir suchen einen freundlichen Vergleich auf Augenhöhe.'),
  ];

  List<MatchOffer> get _filtered => _offers.where((o) {
    final text = '${o.club} ${o.team} ${o.region} ${o.note}'.toLowerCase();
    return text.contains(_query.toLowerCase()) && (_kind == 'Alle' || o.kind == _kind);
  }).toList();

  @override
  Widget build(BuildContext context) {
    final pages = [
      _homePage(),
      _searchPage(),
      _clubPage(),
      _messagesPage(),
      _profilePage(),
    ];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(children: [
          CircleAvatar(backgroundColor: Color(0xFF087A45), child: Icon(Icons.sports_soccer, color: Colors.white)),
          SizedBox(width: 10),
          Expanded(child: Text('FUSSBALL-BÖRSE\nDEUTSCHLAND', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, height: 1.05, letterSpacing: .35))),
        ]),
        actions: [IconButton(onPressed: () => _showInfo(), icon: const Icon(Icons.info_outline), tooltip: 'Projektinfo')],
      ),
      body: IndexedStack(index: _tab, children: pages),
      floatingActionButton: _tab == 0 || _tab == 1 ? FloatingActionButton.extended(onPressed: _showCreateOffer, icon: const Icon(Icons.add), label: const Text('Spiel anbieten')) : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Start'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Suchen'),
          NavigationDestination(icon: Icon(Icons.shield_outlined), selectedIcon: Icon(Icons.shield), label: 'Verein'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat), label: 'Nachrichten'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }

  Widget _homePage() => ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
    Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), gradient: const LinearGradient(colors: [Color(0xFF075B37), Color(0xFF11965A)])),
      child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('DEIN NÄCHSTER GEGNER\nIST NUR EINEN KLICK ENTFERNT.', style: TextStyle(color: Colors.white, fontSize: 21, height: 1.2, fontWeight: FontWeight.w900)),
        SizedBox(height: 10), Text('Die Fußballbörse für Vereine in ganz Deutschland.', style: TextStyle(color: Colors.white, fontSize: 14)),
      ]),
    ),
    const SizedBox(height: 22),
    Row(children: [const Expanded(child: Text('Aktuelle Spielgesuche', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))), Text('${_offers.length} Einträge', style: const TextStyle(color: Colors.black54))]),
    const SizedBox(height: 10),
    ..._offers.map(_offerCard),
    const SizedBox(height: 12),
    _notice('Hinweis zum Start', 'Die angezeigten Einträge sind Beispieldaten. Registrierung, echte Vermittlung und Nachrichten werden im nächsten Entwicklungsschritt mit dem Server verbunden.'),
  ]);

  Widget _searchPage() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('Deutschlandweite Suche', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
    const SizedBox(height: 12),
    TextField(decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Verein, Ort oder Bundesland', filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)), onChanged: (v) => setState(() => _query = v)),
    const SizedBox(height: 12),
    Wrap(spacing: 8, children: ['Alle', 'Gegner gesucht', 'Spiel angeboten'].map((k) => ChoiceChip(label: Text(k), selected: _kind == k, onSelected: (_) => setState(() => _kind = k))).toList()),
    const SizedBox(height: 16),
    ..._filtered.map(_offerCard),
    if (_filtered.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('Keine passenden Einträge gefunden. Ändere deinen Suchbegriff oder Filter.')),
  ]);

  Widget _clubPage() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('Mein Verein', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
    const SizedBox(height: 12),
    _notice('Vereinsbereich – vorbereitet', 'Nach Freischaltung durch den Administrator kann ein Verein hier Ansprechpartner verwalten, Mannschaften anlegen und eigene Spielgesuche veröffentlichen.'),
    const SizedBox(height: 12),
    _actionTile(Icons.verified_user_outlined, 'Vereinsregistrierung', 'Verein zur Prüfung einreichen'),
    _actionTile(Icons.groups_outlined, 'Mannschaften', 'Herren, Frauen, Jugend und weitere Teams'),
    _actionTile(Icons.contact_phone_outlined, 'Ansprechpartner', 'Trainer und Vereinskontakte verwalten'),
  ]);

  Widget _messagesPage() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('Nachrichten', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
    const SizedBox(height: 12),
    _notice('Noch keine Nachrichten', 'Sobald die Benutzerkonten und die Serververbindung eingerichtet sind, können Vereine hier direkt miteinander schreiben.'),
  ]);

  Widget _profilePage() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('Profil & Zugang', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
    const SizedBox(height: 12),
    _actionTile(Icons.login, 'Anmelden / Registrieren', 'Benutzerkonto für Vereinsverantwortliche'),
    _actionTile(Icons.admin_panel_settings_outlined, 'Administratorbereich', 'Vereine prüfen und freischalten – nur für Admins'),
    _notice('Datenschutz', 'Kontaktdaten sollen nur angemeldeten und berechtigten Vereinsmitgliedern angezeigt werden.'),
  ]);

  Widget _offerCard(MatchOffer offer) => Card(margin: const EdgeInsets.only(bottom: 10), child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [Expanded(child: Text(offer.club, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))), _tag(offer.kind)]),
    const SizedBox(height: 8),
    Row(children: [const Icon(Icons.groups_outlined, size: 17, color: Colors.black54), const SizedBox(width: 6), Text(offer.team), const SizedBox(width: 14), const Icon(Icons.location_on_outlined, size: 17, color: Colors.black54), const SizedBox(width: 4), Expanded(child: Text(offer.region))]),
    const SizedBox(height: 6),
    Row(children: [const Icon(Icons.calendar_month_outlined, size: 17, color: Colors.black54), const SizedBox(width: 6), Text(offer.date)]),
    const SizedBox(height: 9), Text(offer.note, style: const TextStyle(color: Colors.black87)),
    const SizedBox(height: 10),
    Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () => _showInfo(), icon: const Icon(Icons.arrow_forward), label: const Text('Details / Kontakt'))),
  ])));

  Widget _tag(String text) => Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: text == 'Gegner gesucht' ? const Color(0xFFE6F4EC) : const Color(0xFFEAF0FA), borderRadius: BorderRadius.circular(20)), child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: text == 'Gegner gesucht' ? const Color(0xFF087A45) : const Color(0xFF345B91))));

  Widget _notice(String title, String body) => Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFFEAF3EE), borderRadius: BorderRadius.circular(16)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 6), Text(body, style: const TextStyle(height: 1.35))]));

  Widget _actionTile(IconData icon, String title, String subtitle) => Card(child: ListTile(leading: CircleAvatar(backgroundColor: const Color(0xFFE6F4EC), child: Icon(icon, color: const Color(0xFF087A45))), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right), onTap: _showInfo));

  Future<void> _showCreateOffer() async {
    final result = await showDialog<MatchOffer>(context: context, builder: (_) => const _CreateOfferDialog());
    if (result != null && mounted) setState(() { _offers.insert(0, result); _tab = 0; });
  }

  void _showInfo() => showDialog<void>(context: context, builder: (context) => AlertDialog(title: const Text('Projektstatus'), content: const Text('Dies ist der erste lokale App-Prototyp. Die Einträge werden nur auf diesem Gerät im Arbeitsspeicher gehalten. Es gibt noch keine echte Anmeldung, Datenbank, Nachrichtenübertragung oder Administratorfreigabe.'), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Schließen'))]));
}

class _CreateOfferDialog extends StatefulWidget {
  const _CreateOfferDialog();
  @override
  State<_CreateOfferDialog> createState() => _CreateOfferDialogState();
}

class _CreateOfferDialogState extends State<_CreateOfferDialog> {
  final _club = TextEditingController();
  final _team = TextEditingController();
  final _region = TextEditingController();
  final _date = TextEditingController();
  final _note = TextEditingController();
  String _kind = 'Gegner gesucht';
  bool _showErrors = false;

  @override
  void dispose() {
    _club.dispose();
    _team.dispose();
    _region.dispose();
    _date.dispose();
    _note.dispose();
    super.dispose();
  }

  String? _required(TextEditingController c) => _showErrors && c.text.trim().isEmpty ? 'Pflichtfeld' : null;

  void _submit() {
    final complete = [_club, _team, _region, _date].every((c) => c.text.trim().isNotEmpty);
    if (!complete) {
      setState(() => _showErrors = true);
      return;
    }
    Navigator.pop(
      context,
      MatchOffer(
        club: _club.text.trim(),
        team: _team.text.trim(),
        region: _region.text.trim(),
        date: _date.text.trim(),
        kind: _kind,
        note: _note.text.trim().isEmpty ? 'Weitere Angaben folgen.' : _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Spiel veröffentlichen'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: _club, decoration: InputDecoration(labelText: 'Vereinsname', errorText: _required(_club))),
            TextField(controller: _team, decoration: InputDecoration(labelText: 'Mannschaft / Altersklasse', errorText: _required(_team))),
            TextField(controller: _region, decoration: InputDecoration(labelText: 'Ort / Bundesland', errorText: _required(_region))),
            TextField(controller: _date, decoration: InputDecoration(labelText: 'Wunschtermin (z. B. 10.01.2027)', errorText: _required(_date))),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: ['Gegner gesucht', 'Spiel angeboten']
                  .map((k) => ChoiceChip(label: Text(k), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)))
                  .toList(),
            ),
            TextField(controller: _note, decoration: const InputDecoration(labelText: 'Nachricht / Hinweise'), maxLines: 2),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(onPressed: _submit, child: const Text('Hinzufügen')),
        ],
      );
}
