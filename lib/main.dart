import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_legal.dart';
import 'club.dart';
import 'messages.dart';
import 'config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  runApp(const FussballBoerseApp());
}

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
      builder: (context, child) => ColoredBox(
        color: const Color(0xFFE9EEEB),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: child),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class Offer {
  Offer({required this.id, required this.clubId, required this.club, required this.team, required this.city, required this.state, required this.date, required this.kindLabel, required this.notes});

  factory Offer.fromMap(Map<String, dynamic> m) {
    final club = m['clubs'];
    final team = m['teams'];
    final kind = m['kind'] as String? ?? '';
    return Offer(
      id: '${m['id']}',
      clubId: '${m['club_id']}',
      club: club is Map ? (club['name'] as String? ?? 'Verein') : 'Verein',
      team: team is Map ? '${team['name']} (${team['age_group']})' : '',
      city: m['venue_city'] as String? ?? '',
      state: m['federal_state'] as String? ?? '',
      date: germanDate(m['match_date'] as String? ?? ''),
      kindLabel: kind == 'opponent_needed' ? 'Gegner gesucht' : (kind == 'match_offered' ? 'Spiel angeboten' : 'Anfrage'),
      notes: m['notes'] as String? ?? '',
    );
  }

  final String id, clubId, club, team, city, state, date, kindLabel, notes;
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
  late Future<List<Offer>> _future;
  StreamSubscription<AuthState>? _sub;

  @override
  void initState() {
    super.initState();
    _future = _loadOffers();
    ensureProfile();
    _sub = db.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedIn) ensureProfile();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<List<Offer>> _loadOffers() async {
    final rows = await db
        .from('match_posts')
        .select('id, club_id, kind, match_date, venue_city, federal_state, notes, clubs(name), teams(name, age_group)')
        .eq('status', 'open')
        .gte('match_date', isoDate(DateTime.now()))
        .order('match_date');
    return (rows as List).map((r) => Offer.fromMap(r as Map<String, dynamic>)).toList();
  }

  void _reload() => setState(() => _future = _loadOffers());

  bool _matches(Offer o) {
    final text = '${o.club} ${o.team} ${o.city} ${o.state} ${o.notes}'.toLowerCase();
    return text.contains(_query.toLowerCase()) && (_kind == 'Alle' || o.kindLabel == _kind);
  }

  Future<void> _newOffer() async {
    if (db.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bitte melde dich zuerst im Bereich Profil an.')));
      setState(() => _tab = 4);
      return;
    }
    final created = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const CreatePostScreen()));
    if (created == true && mounted) {
      _reload();
      setState(() => _tab = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(children: [
          CircleAvatar(backgroundColor: Color(0xFF087A45), child: Icon(Icons.sports_soccer, color: Colors.white)),
          SizedBox(width: 10),
          Expanded(child: Text('FUSSBALL-BÖRSE\nDEUTSCHLAND', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, height: 1.05, letterSpacing: .35))),
        ]),
      ),
      body: IndexedStack(index: _tab, children: [
        _offersView(search: false),
        _offersView(search: true),
        const ClubTab(),
        const MessagesTab(),
        const ProfileTab(),
      ]),
      floatingActionButton: _tab == 0 || _tab == 1
          ? FloatingActionButton.extended(onPressed: _newOffer, icon: const Icon(Icons.add), label: const Text('Spiel anbieten'))
          : null,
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

  Widget _offersView({required bool search}) => RefreshIndicator(
        onRefresh: () async {
          _reload();
          try {
            await _future;
          } catch (_) {}
        },
        child: FutureBuilder<List<Offer>>(
          future: _future,
          builder: (context, snap) {
            final children = <Widget>[];
            if (search) {
              children.addAll(_searchHeader());
            } else {
              children.add(_hero());
              children.add(const SizedBox(height: 22));
            }
            if (snap.connectionState != ConnectionState.done) {
              children.add(const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())));
            } else if (snap.hasError) {
              children.add(const InfoBox(title: 'Laden nicht möglich', body: 'Die Einträge konnten nicht geladen werden. Prüfe deine Internetverbindung und ziehe die Liste zum Aktualisieren nach unten.'));
            } else {
              var offers = snap.data ?? <Offer>[];
              if (search) offers = offers.where(_matches).toList();
              if (offers.isEmpty) {
                children.add(InfoBox(
                  title: 'Noch keine Spielgesuche',
                  body: search ? 'Keine passenden Einträge gefunden. Ändere Suchbegriff oder Filter.' : 'Sobald freigegebene Vereine Spiele einstellen, erscheinen sie hier.',
                ));
              } else {
                if (!search) {
                  children.add(Row(children: [
                    const Expanded(child: Text('Aktuelle Spielgesuche', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
                    Text('${offers.length} Einträge', style: const TextStyle(color: Colors.black54)),
                  ]));
                  children.add(const SizedBox(height: 10));
                }
                children.addAll(offers.map(_offerCard));
              }
            }
            return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: children);
          },
        ),
      );

  Widget _hero() => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), gradient: const LinearGradient(colors: [Color(0xFF075B37), Color(0xFF11965A)])),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('DEIN NÄCHSTER GEGNER\nIST NUR EINEN KLICK ENTFERNT.', style: TextStyle(color: Colors.white, fontSize: 21, height: 1.2, fontWeight: FontWeight.w900)),
          SizedBox(height: 10),
          Text('Die Fußballbörse für Vereine in ganz Deutschland.', style: TextStyle(color: Colors.white, fontSize: 14)),
        ]),
      );

  List<Widget> _searchHeader() => [
        const Text('Deutschlandweite Suche', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        TextField(
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Verein, Ort oder Bundesland', filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: ['Alle', 'Gegner gesucht', 'Spiel angeboten'].map((k) => ChoiceChip(label: Text(k), selected: _kind == k, onSelected: (_) => setState(() => _kind = k))).toList()),
        const SizedBox(height: 16),
      ];

  Widget _offerCard(Offer o) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(o.club, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))), _tag(o.kindLabel)]),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.groups_outlined, size: 17, color: Colors.black54),
              const SizedBox(width: 6),
              Flexible(child: Text(o.team)),
              const SizedBox(width: 14),
              const Icon(Icons.location_on_outlined, size: 17, color: Colors.black54),
              const SizedBox(width: 4),
              Expanded(child: Text('${o.city} · ${o.state}')),
            ]),
            const SizedBox(height: 6),
            Row(children: [const Icon(Icons.calendar_month_outlined, size: 17, color: Colors.black54), const SizedBox(width: 6), Text(o.date)]),
            if (o.notes.isNotEmpty) ...[const SizedBox(height: 9), Text(o.notes)],
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () => _showDetails(o), icon: const Icon(Icons.arrow_forward), label: const Text('Details / Kontakt'))),
          ]),
        ),
      );

  Widget _tag(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: text == 'Gegner gesucht' ? const Color(0xFFE6F4EC) : const Color(0xFFEAF0FA), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: text == 'Gegner gesucht' ? const Color(0xFF087A45) : const Color(0xFF345B91))),
      );

  void _showDetails(Offer o) => showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(o.club),
          content: Text('${o.kindLabel}\n${o.team}\n${o.city} · ${o.state}\nTermin: ${o.date}\n\n${o.notes}'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                reportContent(context, 'post', o.id);
              },
              child: const Text('Melden'),
            ),
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Schließen')),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                startConversation(context, otherClubId: o.clubId, otherClubName: o.club, postId: o.id);
              },
              child: const Text('Nachricht senden'),
            ),
          ],
        ),
      );
}
