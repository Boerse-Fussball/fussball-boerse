import 'package:flutter/material.dart';

import 'config.dart';
import 'mehr.dart';
import 'sports.dart';
import 'theme.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});
  @override
  State<ResultsScreen> createState() => _ResultsState();
}

class _ResultsState extends State<ResultsScreen> {
  late Future<_RData> _future = _load();

  Future<_RData> _load() async {
    var query = db.from('results').select('id, club_id, league, played_on, home_team, away_team, goals_home, goals_away, sport');
    if (sportNotifier.value != allSports) query = query.eq('sport', sportNotifier.value);
    final rows = await query.order('played_on', ascending: false).limit(80);
    final mine = <String>{};
    final uid = db.auth.currentUser?.id;
    if (uid != null) {
      final m = await db.from('club_memberships').select('club_id').eq('user_id', uid);
      for (final r in m as List) {
        mine.add('${r['club_id']}');
      }
    }
    return _RData(List<Map<String, dynamic>>.from(rows as List), mine);
  }

  void _reload() => setState(() => _future = _load());
  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _delete(String id) async {
    try {
      await db.from('results').delete().eq('id', id);
      if (mounted) _reload();
    } catch (e) {
      if (mounted) _msg(friendlyError(e));
    }
  }

  Future<void> _create() async {
    if (db.auth.currentUser == null) {
      _msg('Melde dich im Profil an, um ein Ergebnis einzutragen.');
      return;
    }
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const _CreateResult()));
    if (ok == true && mounted) {
      _msg('Ergebnis eingetragen.');
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Ergebnisse · ${sportNotifier.value}')),
        floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Ergebnis eintragen')),
        body: FutureBuilder<_RData>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))]);
            final rows = snap.data!.rows;
            return RefreshIndicator(
              onRefresh: () async {
                _reload();
                try {
                  await _future;
                } catch (_) {}
              },
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), children: [
                if (rows.isEmpty) const InfoBox(title: 'Noch keine Ergebnisse', body: 'Vereine tragen hier ihre Spielergebnisse ein. Tippe auf „Ergebnis eintragen“, um das erste zu melden.'),
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${germanDate('${r['played_on']}')}${r['league'] != null && '${r['league']}'.isNotEmpty ? ' · ${r['league']}' : ''}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                        const SizedBox(height: 6),
                        Row(children: [
                          Expanded(child: Text('${r['home_team']}', style: const TextStyle(fontWeight: FontWeight.w700), textAlign: TextAlign.right)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text('${r['goals_home']} : ${r['goals_away']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                          ),
                          Expanded(child: Text('${r['away_team']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                        ]),
                        if (snap.data!.mine.contains('${r['club_id']}')) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _delete('${r['id']}'), child: const Text('Löschen'))),
                      ]),
                    ),
                  ),
              ]),
            );
          },
        ),
      );
}

class _RData {
  _RData(this.rows, this.mine);
  final List<Map<String, dynamic>> rows;
  final Set<String> mine;
}

class _CreateResult extends StatefulWidget {
  const _CreateResult();
  @override
  State<_CreateResult> createState() => _CreateResultState();
}

class _CreateResultState extends State<_CreateResult> {
  List<Map<String, dynamic>> _clubs = [];
  bool _loading = true;
  bool _busy = false;
  String? _club;
  DateTime _date = DateTime.now();
  final _home = TextEditingController();
  final _away = TextEditingController();
  final _gh = TextEditingController();
  final _ga = TextEditingController();
  final _league = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _home.dispose();
    _away.dispose();
    _gh.dispose();
    _ga.dispose();
    _league.dispose();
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
          _club = list.first['id'] as String;
          _home.text = list.first['name'] as String;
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
    final h = int.tryParse(_gh.text.trim());
    final a = int.tryParse(_ga.text.trim());
    if (_club == null || _home.text.trim().isEmpty || _away.text.trim().isEmpty || h == null || a == null) {
      setState(() => _error = 'Bitte beide Mannschaften und beide Torzahlen ausfüllen.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final club = _clubs.firstWhere((c) => c['id'] == _club);
      await db.from('results').insert({
        'club_id': _club,
        'sport': club['sport'],
        'league': _league.text.trim().isEmpty ? null : _league.text.trim(),
        'played_on': isoDate(_date),
        'home_team': _home.text.trim(),
        'away_team': _away.text.trim(),
        'goals_home': h,
        'goals_away': a,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ergebnis eintragen')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _clubs.isEmpty
                ? ListView(padding: const EdgeInsets.all(16), children: const [InfoBox(title: 'Kein Verein', body: 'Ergebnisse können nur Mitglieder eines bestätigten Vereins eintragen. Lege im Reiter „Verein“ deinen Verein an.')])
                : ListView(padding: const EdgeInsets.all(16), children: [
                    PickerField(
                      label: 'Dein Verein',
                      value: _clubs.firstWhere((c) => c['id'] == _club)['name'] as String,
                      options: [for (final c in _clubs) c['name'] as String],
                      onSelected: (n) => setState(() {
                        final c = _clubs.firstWhere((c) => c['name'] == n);
                        _club = c['id'] as String;
                        _home.text = n;
                      }),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime.now().subtract(const Duration(days: 60)), lastDate: DateTime.now());
                        if (d != null) setState(() => _date = d);
                      },
                      icon: const Icon(Icons.event),
                      label: Text('Spieltag: ${germanDate(isoDate(_date))}'),
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: _league, decoration: const InputDecoration(labelText: 'Liga oder Wettbewerb (optional)', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: _home, decoration: const InputDecoration(labelText: 'Heimmannschaft', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: _away, decoration: const InputDecoration(labelText: 'Gastmannschaft', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: TextField(controller: _gh, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tore Heim', border: OutlineInputBorder()))),
                      const SizedBox(width: 12),
                      Expanded(child: TextField(controller: _ga, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tore Gast', border: OutlineInputBorder()))),
                    ]),
                    const SizedBox(height: 8),
                    const Text('Bitte nur echte Ergebnisse eintragen. Du kannst sie später wieder löschen.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Wird gespeichert ...' : 'Ergebnis speichern')),
                  ]),
      );
}
