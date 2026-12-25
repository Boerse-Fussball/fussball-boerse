import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'share.dart';
import 'theme.dart';

String _err(Object e) => e is PostgrestException ? e.message : friendlyError(e);

const _wd = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
String _when(String iso) {
  final l = DateTime.parse(iso).toLocal();
  String p(int x) => x.toString().padLeft(2, '0');
  return '${_wd[l.weekday - 1]} ${p(l.day)}.${p(l.month)}. ${p(l.hour)}:${p(l.minute)} Uhr';
}

int _points(int g1, int g2, int r1, int r2) {
  if (g1 == r1 && g2 == r2) return 3;
  if (r1 != r2 && g1 - g2 == r1 - r2) return 2;
  if ((g1 - g2).sign == (r1 - r2).sign) return 1;
  return 0;
}

Future<List<String>?> _ask(BuildContext context, String title, List<List<String>> fields, String ok) {
  final ctrls = [for (final f in fields) TextEditingController(text: f.length > 2 ? f[2] : '')];
  return showDialog<List<String>>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < fields.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextField(controller: ctrls[i], decoration: InputDecoration(labelText: fields[i][0], hintText: fields[i][1], border: const OutlineInputBorder())),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => Navigator.pop(ctx, [for (final c in ctrls) c.text.trim()]), child: Text(ok)),
      ],
    ),
  );
}

class TippEntryCard extends StatelessWidget {
  const TippEntryCard({super.key});
  @override
  Widget build(BuildContext context) => AppCard(
        accent: AppColors.gold,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TippHubScreen())),
        child: Row(children: [
          const Icon(Icons.emoji_events_outlined, size: 32, color: AppColors.gold),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Tippspiel Bundesliga', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text('Tippe mit deinem Verein oder Freunden. Nur Punkte und Ehre, kein Geld.', style: TextStyle(color: AppColors.muted, fontSize: 13)),
            ]),
          ),
          const Icon(Icons.chevron_right),
        ]),
      );
}

class TippHubScreen extends StatefulWidget {
  const TippHubScreen({super.key});
  @override
  State<TippHubScreen> createState() => _TippHubState();
}

class _TippHubState extends State<TippHubScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    if (db.auth.currentUser == null) return [];
    final rows = await db.from('tip_rounds').select('id, name, invite_code, owner').order('created_at');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  void _reload() => setState(() => _future = _load());

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _create() async {
    var suggestion = '';
    try {
      final cl = await db.from('club_memberships').select('clubs(name)').eq('user_id', db.auth.currentUser!.id).limit(1);
      if ((cl as List).isNotEmpty) suggestion = '${(cl.first['clubs'] as Map)['name']} Tippspiel';
    } catch (_) {}
    if (!mounted) return;
    final v = await _ask(context, 'Tipprunde anlegen', [
      ['Name der Runde', 'z. B. Tippspiel unseres Vereins', suggestion],
      ['Dein Spitzname', 'z. B. Waldi'],
    ], 'Anlegen');
    if (v == null || !mounted) return;
    if (v[0].length < 3 || v[0].length > 40 || v[1].length < 2 || v[1].length > 20) {
      _msg('Der Name braucht 3 bis 40 Zeichen, dein Spitzname 2 bis 20.');
      return;
    }
    try {
      final r = await db.rpc('create_tip_round', params: {'p_name': v[0], 'p_nickname': v[1]});
      final code = (r as List).isNotEmpty ? '${(r.first as Map)['invite_code']}' : '';
      _reload();
      _msg('Tipprunde angelegt. Einladungscode: $code');
    } catch (e) {
      _msg(_err(e));
    }
  }

  Future<void> _join() async {
    final v = await _ask(context, 'Mit Code beitreten', [
      ['Einladungscode', 'z. B. A1B2C3'],
      ['Dein Spitzname', 'z. B. Waldi'],
    ], 'Beitreten');
    if (v == null || !mounted) return;
    if (v[0].isEmpty || v[1].length < 2 || v[1].length > 20) {
      _msg('Bitte Code und einen Spitznamen mit 2 bis 20 Zeichen eingeben.');
      return;
    }
    try {
      await db.rpc('join_tip_round', params: {'p_code': v[0], 'p_nickname': v[1]});
      _reload();
      _msg('Du bist dabei.');
    } catch (e) {
      _msg(e is PostgrestException && e.code == '23505' ? 'Dieser Spitzname ist in der Runde schon vergeben.' : _err(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tippspiel')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (db.auth.currentUser == null) {
              return ListView(padding: const EdgeInsets.all(16), children: const [
                InfoBox(title: 'Bitte anmelden', body: 'Melde dich im Profil an, um Tipprunden anzulegen oder mitzutippen.'),
              ]);
            }
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))]);
            final rounds = snap.data ?? [];
            return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
              const InfoBox(
                title: 'So funktioniert es',
                body: 'Lege eine Tipprunde für deinen Verein oder deine Freunde an (der Name ist mit deinem Verein vorbelegt) und gib den Einladungscode an deinen Verein oder Freunde weiter. Tippe bis zum Anpfiff. Für ein exaktes Ergebnis gibt es 3 Punkte, für die richtige Tordifferenz 2 und für den richtigen Sieger oder ein Unentschieden 1. Es geht nur um Punkte und Ehre, nicht um Geld oder Preise. Ergebnisse: OpenLigaDB.',
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Runde anlegen'))),
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton.icon(onPressed: _join, icon: const Icon(Icons.vpn_key_outlined), label: const Text('Mit Code'))),
              ]),
              const SizedBox(height: 16),
              SectionTitle('Meine Tipprunden', trailing: '${rounds.length}'),
              if (rounds.isEmpty) const InfoBox(title: 'Noch keine Runde', body: 'Lege eine Runde an oder tritt mit einem Einladungscode bei.'),
              for (final r in rounds)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    accent: AppColors.gold,
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TippRoundScreen(round: r)));
                      if (mounted) _reload();
                    },
                    child: Row(children: [
                      const Icon(Icons.emoji_events_outlined, color: AppColors.gold),
                      const SizedBox(width: 12),
                      Expanded(child: Text('${r['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                      const Icon(Icons.chevron_right),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      );
}

class _DayData {
  _DayData(this.matches, this.mine, this.others, this.nicks);
  final List<Map<String, dynamic>> matches;
  final Map<int, Map<String, dynamic>> mine;
  final List<Map<String, dynamic>> others;
  final Map<String, String> nicks;
}

class TippRoundScreen extends StatefulWidget {
  const TippRoundScreen({super.key, required this.round});
  final Map<String, dynamic> round;
  @override
  State<TippRoundScreen> createState() => _TippRoundState();
}

class _TippRoundState extends State<TippRoundScreen> {
  int _season = 0;
  int _day = 1;
  bool _ready = false;
  bool _failed = false;
  bool _wholeSeason = true;
  String _league = 'bl1';
  Future<_DayData>? _dayFuture;
  Future<_DayData>? _customFuture;
  Future<List<Map<String, dynamic>>>? _rankFuture;
  final Map<int, TextEditingController> _c1 = {};
  final Map<int, TextEditingController> _c2 = {};

  String get _rid => '${widget.round['id']}';
  String get _uid => db.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    for (final c in [..._c1.values, ..._c2.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final s = await db.from('tip_matches').select('season').order('season', ascending: false).limit(1);
      _season = (s as List).isEmpty ? 0 : (s.first['season'] as int);
      final since = DateTime.now().toUtc().subtract(const Duration(hours: 3)).toIso8601String();
      final n = await db.from('tip_matches').select('matchday').eq('season', _season).eq('league', _league).gte('kickoff', since).order('kickoff').limit(1);
      if ((n as List).isNotEmpty) {
        _day = n.first['matchday'] as int;
      } else {
        final l = await db.from('tip_matches').select('matchday').eq('season', _season).eq('league', _league).order('matchday', ascending: false).limit(1);
        _day = (l as List).isEmpty ? 1 : (l.first['matchday'] as int);
      }
      if (!mounted) return;
      setState(() {
        _ready = true;
        _dayFuture = _loadDay();
        _customFuture = _loadCustom();
        _rankFuture = _loadRank();
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<_DayData> _loadDay() => _loadMatches(false);
  Future<_DayData> _loadCustom() => _loadMatches(true);

  Future<_DayData> _loadMatches(bool custom) async {
    final ms = custom
        ? await db.from('tip_matches').select().eq('round_id', _rid).order('kickoff')
        : await db.from('tip_matches').select().eq('season', _season).eq('matchday', _day).eq('league', _league).isFilter('round_id', null).order('kickoff');
    final matches = List<Map<String, dynamic>>.from(ms as List);
    final ids = [for (final m in matches) m['id'] as int];
    final ps = ids.isEmpty ? <dynamic>[] : await db.from('tip_picks').select('user_id, match_id, g1, g2').eq('round_id', _rid).inFilter('match_id', ids);
    final nk = await db.from('tip_members').select('user_id, nickname').eq('round_id', _rid);
    final mine = <int, Map<String, dynamic>>{};
    final others = <Map<String, dynamic>>[];
    for (final p in List<Map<String, dynamic>>.from(ps as List)) {
      if ('${p['user_id']}' == _uid) {
        mine[p['match_id'] as int] = p;
      } else {
        others.add(p);
      }
    }
    for (final m in matches) {
      final id = m['id'] as int;
      _c1.putIfAbsent(id, () => TextEditingController(text: mine[id] == null ? '' : '${mine[id]!['g1']}'));
      _c2.putIfAbsent(id, () => TextEditingController(text: mine[id] == null ? '' : '${mine[id]!['g2']}'));
    }
    return _DayData(matches, mine, others, {for (final n in List<Map<String, dynamic>>.from(nk as List)) '${n['user_id']}': '${n['nickname']}'});
  }

  Future<List<Map<String, dynamic>>> _loadRank() async {
    final r = await db.rpc('tip_ranking', params: {'p_round': _rid, 'p_matchday': _wholeSeason ? null : _day, 'p_league': _wholeSeason ? null : _league});
    return List<Map<String, dynamic>>.from(r as List);
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  void _go(int d) {
    if (d < 1 || d > 34) return;
    setState(() {
      _day = d;
      _dayFuture = _loadDay();
      if (!_wholeSeason) _rankFuture = _loadRank();
    });
  }

  Future<void> _save(_DayData data) async {
    final now = DateTime.now();
    final rows = <Map<String, dynamic>>[];
    for (final m in data.matches) {
      final id = m['id'] as int;
      if (!DateTime.parse('${m['kickoff']}').isAfter(now)) continue;
      final a = int.tryParse(_c1[id]!.text.trim());
      final b = int.tryParse(_c2[id]!.text.trim());
      if (a == null || b == null) continue;
      rows.add({'round_id': _rid, 'user_id': _uid, 'match_id': id, 'g1': a, 'g2': b});
    }
    if (rows.isEmpty) {
      _msg('Trage zuerst Tipps für kommende Spiele ein.');
      return;
    }
    try {
      await db.from('tip_picks').upsert(rows, onConflict: 'round_id,user_id,match_id');
      if (!mounted) return;
      _msg('${rows.length} ${rows.length == 1 ? 'Tipp' : 'Tipps'} gespeichert.');
      setState(() {
        _dayFuture = _loadDay();
        _customFuture = _loadCustom();
        _rankFuture = _loadRank();
      });
    } catch (e) {
      _msg(_err(e));
    }
  }

  bool get _isOwner => '${widget.round['owner']}' == _uid;

  void _refreshCustom() => setState(() {
        _customFuture = _loadCustom();
        _rankFuture = _loadRank();
      });

  Future<void> _addMatch() async {
    final v = await _ask(context, 'Spiel hinzufügen', [
      ['Heimmannschaft', 'z. B. SG Crostwitz'],
      ['Gastmannschaft', 'z. B. SV Beispiel'],
    ], 'Weiter');
    if (v == null || !mounted) return;
    if (v[0].isEmpty || v[1].isEmpty || v[0].length > 40 || v[1].length > 40) {
      _msg('Bitte beide Mannschaften mit höchstens 40 Zeichen eingeben.');
      return;
    }
    final day = await showDatePicker(context: context, initialDate: DateTime.now().add(const Duration(days: 1)), firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 15, minute: 0));
    if (time == null || !mounted) return;
    final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    try {
      await db.from('tip_matches').insert({'round_id': _rid, 'season': 0, 'matchday': 0, 'kickoff': at.toUtc().toIso8601String(), 'team1': v[0], 'team2': v[1]});
      if (mounted) _refreshCustom();
    } catch (e) {
      if (mounted) _msg(_err(e));
    }
  }

  Future<void> _enterResult(Map<String, dynamic> m) async {
    final v = await _ask(context, '${m['team1']} gegen ${m['team2']}', [
      ['Tore ${m['team1']}', '0', m['goals1'] == null ? '' : '${m['goals1']}'],
      ['Tore ${m['team2']}', '0', m['goals2'] == null ? '' : '${m['goals2']}'],
    ], 'Ergebnis speichern');
    if (v == null || !mounted) return;
    final a = int.tryParse(v[0]);
    final b = int.tryParse(v[1]);
    if (a == null || b == null || a < 0 || b < 0 || a > 99 || b > 99) {
      _msg('Bitte zwei Zahlen eintragen.');
      return;
    }
    try {
      await db.from('tip_matches').update({'goals1': a, 'goals2': b, 'finished': true}).eq('id', m['id'] as int);
      if (mounted) _refreshCustom();
    } catch (e) {
      if (mounted) _msg(_err(e));
    }
  }

  Future<void> _deleteMatch(Map<String, dynamic> m) async {
    try {
      await db.from('tip_matches').delete().eq('id', m['id'] as int);
      if (mounted) _refreshCustom();
    } catch (e) {
      if (mounted) _msg(_err(e));
    }
  }

  Future<void> _leave() async {
    final owner = '${widget.round['owner']}' == _uid;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(owner ? 'Tipprunde löschen?' : 'Tipprunde verlassen?'),
        content: Text(owner ? 'Die Runde und alle Tipps werden für alle Mitglieder gelöscht.' : 'Deine Tipps in dieser Runde werden gelöscht.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(owner ? 'Löschen' : 'Verlassen')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      if (owner) {
        await db.from('tip_rounds').delete().eq('id', _rid);
      } else {
        await db.from('tip_members').delete().eq('round_id', _rid).eq('user_id', _uid);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) _msg(_err(e));
    }
  }

  Widget _dayBar() => Row(children: [
        IconButton(onPressed: _day > 1 ? () => _go(_day - 1) : null, icon: const Icon(Icons.chevron_left)),
        Expanded(child: Text('$_day. Spieltag', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
        IconButton(onPressed: _day < 34 ? () => _go(_day + 1) : null, icon: const Icon(Icons.chevron_right)),
      ]);

  Widget _field(TextEditingController c, bool enabled) => SizedBox(
        width: 44,
        child: TextField(
          controller: c,
          enabled: enabled,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 2,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(counterText: '', isDense: true, border: OutlineInputBorder()),
        ),
      );

  Widget _match(Map<String, dynamic> m, _DayData d, {bool custom = false}) {
    final id = m['id'] as int;
    final started = !DateTime.parse('${m['kickoff']}').isAfter(DateTime.now());
    final finished = m['finished'] == true;
    final mine = d.mine[id];
    final r1 = m['goals1'] as int?;
    final r2 = m['goals2'] as int?;
    final others = d.others.where((p) => p['match_id'] == id).toList();
    String? status;
    if (finished && r1 != null && r2 != null) {
      status = 'Ergebnis $r1:$r2';
      status += mine == null ? ' · kein Tipp abgegeben' : ' · dein Tipp ${mine['g1']}:${mine['g2']} · +${_points(mine['g1'] as int, mine['g2'] as int, r1, r2)} Punkte';
    } else if (started) {
      status = mine == null ? 'Läuft. Kein Tipp abgegeben.' : 'Läuft · dein Tipp ${mine['g1']}:${mine['g2']}';
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_when('${m['kickoff']}'), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text('${m['team1']}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
            const SizedBox(width: 10),
            _field(_c1[id]!, !started),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text(':', style: TextStyle(fontWeight: FontWeight.w800))),
            _field(_c2[id]!, !started),
            const SizedBox(width: 10),
            Expanded(child: Text('${m['team2']}', style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
          if (status != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(status, style: TextStyle(color: accent(context), fontWeight: FontWeight.w600, fontSize: 13))),
          if (custom && _isOwner)
            Row(children: [
              if (started) TextButton(onPressed: () => _enterResult(m), child: Text(finished ? 'Ergebnis ändern' : 'Ergebnis eintragen')),
              TextButton(onPressed: () => _deleteMatch(m), child: const Text('Löschen')),
            ]),
          if (started && others.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(others.map((p) => '${d.nicks['${p['user_id']}'] ?? '?'} ${p['g1']}:${p['g2']}').join(' · '), style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ),
        ]),
      ),
    );
  }

  Widget _leagueBar() => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'bl1', label: Text('1. Bundesliga')), ButtonSegment(value: 'bl2', label: Text('2. Bundesliga'))],
          selected: {_league},
          onSelectionChanged: (s) {
            setState(() {
              _league = s.first;
              _ready = false;
            });
            _init();
          },
        ),
      );

  Widget _tipTab() {
    if (_failed) return ListView(padding: const EdgeInsets.all(16), children: const [InfoBox(title: 'Laden nicht möglich', body: 'Die Spiele konnten nicht geladen werden. Versuche es später noch einmal.')]);
    if (!_ready || _dayFuture == null) return const Center(child: CircularProgressIndicator());
    return FutureBuilder<_DayData>(
      future: _dayFuture,
      builder: (context, snap) {
        return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
          _leagueBar(),
          _dayBar(),
          if (snap.connectionState != ConnectionState.done)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (snap.hasError)
            InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))
          else if (snap.data!.matches.isEmpty)
            const InfoBox(title: 'Keine Spiele', body: 'Für diesen Spieltag gibt es noch keine Spiele.')
          else ...[
            for (final m in snap.data!.matches) _match(m, snap.data!),
            FilledButton.icon(onPressed: () => _save(snap.data!), icon: const Icon(Icons.check), label: const Text('Tipps speichern')),
            const SizedBox(height: 8),
            const Text('Tippen ist bis zum Anpfiff möglich. Die Tipps der anderen siehst du erst, wenn das Spiel begonnen hat.', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          ],
        ]);
      },
    );
  }

  Widget _customTab() {
    if (!_ready || _customFuture == null) return const Center(child: CircularProgressIndicator());
    return FutureBuilder<_DayData>(
      future: _customFuture,
      builder: (context, snap) {
        return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
          const InfoBox(
            title: 'Eigene Spiele',
            body: 'Hier trägt der Gründer der Runde eigene Spiele ein, zum Beispiel aus eurer Liga. Nach dem Spiel trägt er auch das Ergebnis ein. Die Punkte zählen für die Gesamtwertung der Runde.',
          ),
          const SizedBox(height: 10),
          if (_isOwner) FilledButton.icon(onPressed: _addMatch, icon: const Icon(Icons.add), label: const Text('Spiel hinzufügen')),
          const SizedBox(height: 10),
          if (snap.connectionState != ConnectionState.done)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (snap.hasError)
            InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))
          else if (snap.data!.matches.isEmpty)
            const InfoBox(title: 'Noch keine Spiele', body: 'Es sind noch keine eigenen Spiele eingetragen.')
          else ...[
            for (final m in snap.data!.matches) _match(m, snap.data!, custom: true),
            FilledButton.icon(onPressed: () => _save(snap.data!), icon: const Icon(Icons.check), label: const Text('Tipps speichern')),
          ],
        ]);
      },
    );
  }

  Widget _rankTab() {
    if (!_ready || _rankFuture == null) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
      Wrap(spacing: 8, children: [
        ChoiceChip(
            label: const Text('Gesamt'),
            selected: _wholeSeason,
            onSelected: (_) => setState(() {
                  _wholeSeason = true;
                  _rankFuture = _loadRank();
                })),
        ChoiceChip(
            label: Text('$_day. Spieltag'),
            selected: !_wholeSeason,
            onSelected: (_) => setState(() {
                  _wholeSeason = false;
                  _rankFuture = _loadRank();
                })),
      ]),
      const SizedBox(height: 12),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _rankFuture,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
          if (snap.hasError) return InfoBox(title: 'Laden nicht möglich', body: _err(snap.error!));
          final rows = snap.data ?? [];
          const medals = {1: '🥇', 2: '🥈', 3: '🥉'};
          return Column(children: [
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  accent: (r['pos'] as int) == 1 ? AppColors.gold : null,
                  child: Row(children: [
                    SizedBox(width: 40, child: Text(medals[r['pos'] as int] ?? '${r['pos']}.', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                    Expanded(child: Text('${r['nickname']}${(r['pos'] as int) == 1 && (r['points'] as int) > 0 ? ' 👑' : ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('${r['points']} Punkte', style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('${r['exact']} exakt · ${r['tips']} Tipps', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    ]),
                  ]),
                ),
              ),
          ]);
        },
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final code = '${widget.round['invite_code']}';
    final name = '${widget.round['name']}';
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(name),
          actions: [
            PopupMenuButton<String>(
              onSelected: (_) => _leave(),
              itemBuilder: (_) => [PopupMenuItem(value: 'leave', child: Text('${widget.round['owner']}' == _uid ? 'Tipprunde löschen' : 'Tipprunde verlassen'))],
            ),
          ],
          bottom: const TabBar(tabs: [Tab(text: 'Liga'), Tab(text: 'Eigene Spiele'), Tab(text: 'Rangliste')]),
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Einladungscode: $code', style: const TextStyle(fontWeight: FontWeight.w800)),
              children: [
                ShareButtons(text: '🏆 Tippe mit in meiner Tipprunde "$name" in der Fußball-Börse! Einladungscode: $code. Kostenlos, nur Punkte und Ehre: $siteUrl'),
                const SizedBox(height: 8),
              ],
            ),
          ),
          Expanded(child: TabBarView(children: [_tipTab(), _customTab(), _rankTab()])),
        ]),
      ),
    );
  }
}
