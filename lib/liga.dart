import 'package:flutter/material.dart';

import 'config.dart';
import 'mehr.dart';
import 'theme.dart';

String _wt(int w) => const ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'][w - 1];
String _zeit(DateTime d) => '${_wt(d.weekday)} ${zwei(d.day)}.${zwei(d.month)}.${d.year} · ${zwei(d.hour)}:${zwei(d.minute)} Uhr';

class LigaScreen extends StatefulWidget {
  const LigaScreen({super.key});
  @override
  State<LigaScreen> createState() => _LigaState();
}

class _LigaState extends State<LigaScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final r = await db.rpc('league_list');
    return List<Map<String, dynamic>>.from(r as List);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _create() async {
    if (db.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Melde dich im Profil an, um ein Spiel einzutragen.')));
      return;
    }
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const _CreateFixture()));
    if (ok == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ligen und Spielpläne')),
        floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Spiel eintragen')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))]);
            final rows = snap.data!;
            return RefreshIndicator(
              onRefresh: () async {
                _reload();
                try {
                  await _future;
                } catch (_) {}
              },
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), children: [
                const InfoBox(title: 'Fußball-Ligen', body: 'Hier sieht jeder, wann die Spiele seiner Liga stattfinden. Die Vereine tragen Spiele und Ergebnisse selbst ein, die Tabelle rechnet sich daraus von allein. Ohne Gewähr.'),
                const SizedBox(height: 10),
                if (rows.isEmpty) const InfoBox(title: 'Noch keine Liga', body: 'Mitglieder eines bestätigten Vereins tragen mit „Spiel eintragen“ das erste Spiel ein. Damit entsteht die Liga.'),
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LigaDetailScreen(league: '${r['league']}')));
                        if (mounted) _reload();
                      },
                      child: Row(children: [
                        const Icon(Icons.sports_soccer, color: AppColors.gold, size: 28),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${r['league']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                            Text('${r['games']} Spiele${r['next_kickoff'] != null ? ' · nächstes: ${_zeit(DateTime.parse('${r['next_kickoff']}').toLocal())}' : ''}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                          ]),
                        ),
                        const Icon(Icons.chevron_right),
                      ]),
                    ),
                  ),
              ]),
            );
          },
        ),
      );
}

class LigaDetailScreen extends StatefulWidget {
  const LigaDetailScreen({super.key, required this.league});
  final String league;
  @override
  State<LigaDetailScreen> createState() => _LigaDetailState();
}

class _LigaDetailState extends State<LigaDetailScreen> {
  late Future<_LD> _future = _load();

  Future<_LD> _load() async {
    final all = await db.from('league_fixtures').select('id, club_id, league, kickoff, home_team, away_team, venue, goals_home, goals_away').order('kickoff').limit(1000);
    final key = widget.league.toLowerCase();
    final fx = [for (final r in all as List) if ('${r['league']}'.toLowerCase() == key) Map<String, dynamic>.from(r as Map)];
    final t = await db.rpc('league_table', params: {'p_league': widget.league});
    final clubs = await myApprovedClubs();
    return _LD(fx, List<Map<String, dynamic>>.from(t as List), {for (final c in clubs) c['id']!});
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _edit(Map<String, dynamic> f) async {
    final gh = TextEditingController(text: f['goals_home'] == null ? '' : '${f['goals_home']}');
    final ga = TextEditingController(text: f['goals_away'] == null ? '' : '${f['goals_away']}');
    final res = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${f['home_team']} – ${f['away_team']}'),
        content: Row(children: [
          Expanded(child: TextField(controller: gh, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tore Heim'))),
          const SizedBox(width: 12),
          Expanded(child: TextField(controller: ga, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tore Gast'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'del'), child: const Text('Spiel löschen')),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: const Text('Ergebnis speichern')),
        ],
      ),
    );
    try {
      if (res == 'del') {
        await db.from('league_fixtures').delete().eq('id', f['id']);
      } else if (res == 'save') {
        final h = int.tryParse(gh.text.trim());
        final a = int.tryParse(ga.text.trim());
        if (h == null || a == null) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bitte beide Torzahlen eintragen.')));
          return;
        }
        await db.from('league_fixtures').update({'goals_home': h, 'goals_away': a}).eq('id', f['id']);
      } else {
        return;
      }
      if (mounted) _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(title: Text(widget.league), bottom: const TabBar(tabs: [Tab(text: 'Spielplan'), Tab(text: 'Tabelle')])),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              if (db.auth.currentUser == null) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Melde dich im Profil an, um ein Spiel einzutragen.')));
                return;
              }
              final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => _CreateFixture(league: widget.league)));
              if (ok == true && mounted) _reload();
            },
            icon: const Icon(Icons.add),
            label: const Text('Spiel eintragen'),
          ),
          body: FutureBuilder<_LD>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
              if (snap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))]);
              final d = snap.data!;
              final now = DateTime.now();
              final future = [for (final f in d.fixtures) if (f['goals_home'] == null && DateTime.parse('${f['kickoff']}').toLocal().isAfter(now.subtract(const Duration(hours: 3)))) f];
              final played = [for (final f in d.fixtures) if (!future.contains(f)) f].reversed.toList();
              Widget card(Map<String, dynamic> f) {
                final k = DateTime.parse('${f['kickoff']}').toLocal();
                final mine = d.mine.contains('${f['club_id']}');
                final has = f['goals_home'] != null;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    onTap: mine ? () => _edit(f) : null,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${_zeit(k)}${f['venue'] != null && '${f['venue']}'.isNotEmpty ? ' · ${f['venue']}' : ''}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                      const SizedBox(height: 6),
                      Row(children: [
                        Expanded(child: Text('${f['home_team']}', style: const TextStyle(fontWeight: FontWeight.w700), textAlign: TextAlign.right)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(has ? '${f['goals_home']} : ${f['goals_away']}' : '– : –', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                        ),
                        Expanded(child: Text('${f['away_team']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                      ]),
                      if (mine) const Align(alignment: Alignment.centerRight, child: Text('Tippen: Ergebnis eintragen oder löschen', style: TextStyle(fontSize: 11, color: AppColors.muted))),
                    ]),
                  ),
                );
              }

              final plan = RefreshIndicator(
                onRefresh: () async {
                  _reload();
                  try {
                    await _future;
                  } catch (_) {}
                },
                child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), children: [
                  if (future.isNotEmpty) const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Kommende Spiele', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                  for (final f in future) card(f),
                  if (played.isNotEmpty) const Padding(padding: EdgeInsets.only(top: 8, bottom: 8), child: Text('Gespielt', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                  for (final f in played) card(f),
                ]),
              );
              final tab = ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), children: [
                if (d.table.isEmpty) const InfoBox(title: 'Noch keine Tabelle', body: 'Sobald Ergebnisse eingetragen sind, erscheint hier die Tabelle. Sieg 3 Punkte, Unentschieden 1 Punkt.'),
                if (d.table.isNotEmpty)
                  AppCard(
                    child: Column(children: [
                      const Row(children: [
                        SizedBox(width: 24, child: Text('#', style: TextStyle(fontSize: 12, color: AppColors.muted))),
                        Expanded(child: Text('Mannschaft', style: TextStyle(fontSize: 12, color: AppColors.muted))),
                        SizedBox(width: 26, child: Text('Sp', style: TextStyle(fontSize: 12, color: AppColors.muted), textAlign: TextAlign.center)),
                        SizedBox(width: 50, child: Text('Tore', style: TextStyle(fontSize: 12, color: AppColors.muted), textAlign: TextAlign.center)),
                        SizedBox(width: 30, child: Text('Pkt', style: TextStyle(fontSize: 12, color: AppColors.muted), textAlign: TextAlign.right)),
                      ]),
                      const Divider(),
                      for (var i = 0; i < d.table.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(children: [
                            SizedBox(width: 24, child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w700))),
                            Expanded(child: Text('${d.table[i]['team']}', style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
                            SizedBox(width: 26, child: Text('${d.table[i]['played']}', textAlign: TextAlign.center)),
                            SizedBox(width: 50, child: Text('${d.table[i]['gf']}:${d.table[i]['ga']}', textAlign: TextAlign.center)),
                            SizedBox(width: 30, child: Text('${d.table[i]['points']}', style: const TextStyle(fontWeight: FontWeight.w900), textAlign: TextAlign.right)),
                          ]),
                        ),
                    ]),
                  ),
              ]);
              return TabBarView(children: [plan, tab]);
            },
          ),
        ),
      );
}

class _LD {
  _LD(this.fixtures, this.table, this.mine);
  final List<Map<String, dynamic>> fixtures;
  final List<Map<String, dynamic>> table;
  final Set<String> mine;
}

class _CreateFixture extends StatefulWidget {
  const _CreateFixture({this.league});
  final String? league;
  @override
  State<_CreateFixture> createState() => _CreateFixtureState();
}

class _CreateFixtureState extends State<_CreateFixture> {
  List<Map<String, dynamic>> _clubs = [];
  bool _loading = true;
  bool _busy = false;
  String? _club;
  DateTime _date = DateTime.now().add(const Duration(days: 7));
  TimeOfDay _time = const TimeOfDay(hour: 15, minute: 0);
  final _league = TextEditingController();
  final _home = TextEditingController();
  final _away = TextEditingController();
  final _venue = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _league.text = widget.league ?? '';
    _init();
  }

  @override
  void dispose() {
    _league.dispose();
    _home.dispose();
    _away.dispose();
    _venue.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final list = await myApprovedClubs();
      if (!mounted) return;
      setState(() {
        _clubs = list;
        _loading = false;
        if (list.isNotEmpty) {
          _club = list.first['id'];
          _home.text = list.first['name']!;
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  Future<void> _save() async {
    if (_club == null || _league.text.trim().length < 2 || _home.text.trim().length < 2 || _away.text.trim().length < 2) {
      setState(() => _error = 'Bitte Liga, Heim- und Gastmannschaft ausfüllen.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final k = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
      await db.from('league_fixtures').insert({
        'club_id': _club,
        'sport': 'Fußball',
        'league': _league.text.trim(),
        'kickoff': k.toUtc().toIso8601String(),
        'home_team': _home.text.trim(),
        'away_team': _away.text.trim(),
        'venue': _venue.text.trim().isEmpty ? null : _venue.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      final s = '$e';
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s.contains('23505') || s.contains('duplicate') ? 'Dieses Spiel ist an diesem Tag schon eingetragen.' : friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Spiel eintragen')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _clubs.isEmpty
                ? ListView(padding: const EdgeInsets.all(16), children: const [InfoBox(title: 'Kein Verein', body: 'Spiele können nur Mitglieder eines bestätigten Vereins eintragen. Lege im Reiter „Verein“ deinen Verein an.')])
                : ListView(padding: const EdgeInsets.all(16), children: [
                    PickerField(
                      label: 'Dein Verein',
                      value: _clubs.firstWhere((c) => c['id'] == _club)['name']!,
                      options: [for (final c in _clubs) c['name']!],
                      onSelected: (n) => setState(() {
                        final c = _clubs.firstWhere((c) => c['name'] == n);
                        _club = c['id'];
                        _home.text = n;
                      }),
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: _league, decoration: const InputDecoration(labelText: 'Liga, zum Beispiel Kreisliga A Staffel 1', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime.now().subtract(const Duration(days: 120)), lastDate: DateTime.now().add(const Duration(days: 400)));
                            if (d != null) setState(() => _date = d);
                          },
                          icon: const Icon(Icons.event),
                          label: Text('${zwei(_date.day)}.${zwei(_date.month)}.${_date.year}'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final t = await showTimePicker(context: context, initialTime: _time);
                            if (t != null) setState(() => _time = t);
                          },
                          icon: const Icon(Icons.schedule),
                          label: Text('${zwei(_time.hour)}:${zwei(_time.minute)} Uhr'),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    TextField(controller: _home, decoration: const InputDecoration(labelText: 'Heimmannschaft', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: _away, decoration: const InputDecoration(labelText: 'Gastmannschaft', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: _venue, decoration: const InputDecoration(labelText: 'Spielort (optional)', border: OutlineInputBorder())),
                    const SizedBox(height: 8),
                    const Text('Bitte nur echte Spiele eintragen und die Mannschaften immer gleich schreiben, damit die Tabelle stimmt. Das Ergebnis trägst du später durch Antippen des Spiels ein.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Wird gespeichert ...' : 'Spiel speichern')),
                  ]),
      );
}
