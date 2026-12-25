import 'package:flutter/material.dart';

import 'config.dart';
import 'messages.dart';
import 'theme.dart';

const _kinds = {
  'referee': 'Schiedsrichter gesucht',
  'helper': 'Helfer gesucht',
  'player_needed': 'Spieler gesucht',
  'player_offered': 'Spieler verfügbar',
};

const _kindIcons = {
  'referee': Icons.sports,
  'helper': Icons.volunteer_activism_outlined,
  'player_needed': Icons.person_search_outlined,
  'player_offered': Icons.person_add_alt_outlined,
};

String _p(int x) => x.toString().padLeft(2, '0');

class AushilfenEntryCard extends StatelessWidget {
  const AushilfenEntryCard({super.key});
  @override
  Widget build(BuildContext context) => AppCard(
        accent: AppColors.gold,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AushilfenScreen())),
        child: const Row(children: [
          Icon(Icons.handshake_outlined, color: AppColors.gold, size: 30),
          SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Aushilfen', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              Text('Schiedsrichter, Helfer und Spieler für ein Spiel finden oder anbieten.'),
            ]),
          ),
          Icon(Icons.chevron_right),
        ]),
      );
}

class AushilfenScreen extends StatefulWidget {
  const AushilfenScreen({super.key});
  @override
  State<AushilfenScreen> createState() => _AushilfenState();
}

class _AushilfenState extends State<AushilfenScreen> {
  String? _filter;
  late Future<_AData> _future = _load();

  Future<_AData> _load() async {
    final now = DateTime.now();
    final today = '${now.year}-${_p(now.month)}-${_p(now.day)}';
    final rows = await db
        .from('aushilfen')
        .select('id, club_id, kind, match_date, kickoff, city, note, status, clubs(name, city, sport)')
        .eq('status', 'open')
        .gte('match_date', today)
        .order('match_date')
        .limit(100);
    final mine = <String>{};
    final uid = db.auth.currentUser?.id;
    if (uid != null) {
      final m = await db.from('club_memberships').select('club_id').eq('user_id', uid);
      for (final r in m as List) {
        mine.add('${r['club_id']}');
      }
    }
    return _AData(List<Map<String, dynamic>>.from(rows as List), mine);
  }

  void _reload() => setState(() => _future = _load());
  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _close(String id) async {
    try {
      await db.from('aushilfen').update({'status': 'closed'}).eq('id', id);
      if (mounted) _reload();
    } catch (e) {
      if (mounted) _msg(friendlyError(e));
    }
  }

  Future<void> _delete(String id) async {
    try {
      await db.from('aushilfen').delete().eq('id', id);
      if (mounted) _reload();
    } catch (e) {
      if (mounted) _msg(friendlyError(e));
    }
  }

  Future<void> _create() async {
    if (db.auth.currentUser == null) {
      _msg('Melde dich im Profil an, um einen Eintrag zu erstellen.');
      return;
    }
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const _CreateAushilfe()));
    if (ok == true && mounted) {
      _msg('Eintrag veröffentlicht.');
      _reload();
    }
  }

  Widget _card(Map<String, dynamic> r, Set<String> mine) {
    final club = r['clubs'] as Map?;
    final clubName = '${club?['name'] ?? 'Verein'}';
    final isMine = mine.contains('${r['club_id']}');
    final d = '${r['match_date']}'.split('-');
    final k = r['kickoff'] as String?;
    final when = '${d[2]}.${d[1]}.${d[0]}${k != null && k.length >= 5 ? ' · ${k.substring(0, 5)} Uhr' : ''}';
    final kind = '${r['kind']}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        accent: isMine ? AppColors.green : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(_kindIcons[kind] ?? Icons.handshake_outlined, color: AppColors.gold),
            const SizedBox(width: 10),
            Expanded(child: Text(_kinds[kind] ?? 'Aushilfe', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            if (isMine) const TagChip('Euer Eintrag', color: AppColors.green),
          ]),
          const SizedBox(height: 4),
          Text(clubName, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('$when${r['city'] != null && '${r['city']}'.isNotEmpty ? ' · ${r['city']}' : ''}${club?['sport'] != null ? ' · ${club!['sport']}' : ''}'),
          if (r['note'] != null && '${r['note']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${r['note']}')),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            if (!isMine)
              FilledButton.icon(
                onPressed: () => startConversation(context, otherClubId: '${r['club_id']}', otherClubName: clubName),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Nachricht senden'),
              ),
            if (isMine) OutlinedButton(onPressed: () => _close('${r['id']}'), child: const Text('Erledigt')),
            if (isMine) TextButton(onPressed: () => _delete('${r['id']}'), child: const Text('Löschen')),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Aushilfen')),
        floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Eintragen')),
        body: FutureBuilder<_AData>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))]);
            final all = snap.data!.rows;
            final rows = _filter == null ? all : all.where((r) => r['kind'] == _filter).toList();
            return RefreshIndicator(
              onRefresh: () async {
                _reload();
                try {
                  await _future;
                } catch (_) {}
              },
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), children: [
                Wrap(spacing: 8, runSpacing: 4, children: [
                  ChoiceChip(label: const Text('Alle'), selected: _filter == null, onSelected: (_) => setState(() => _filter = null)),
                  for (final e in _kinds.entries)
                    ChoiceChip(label: Text(e.value), selected: _filter == e.key, onSelected: (_) => setState(() => _filter = e.key)),
                ]),
                const SizedBox(height: 12),
                if (rows.isEmpty) const InfoBox(title: 'Noch nichts eingetragen', body: 'Tippe auf Eintragen, wenn dein Verein einen Schiedsrichter, Helfer oder Spieler sucht oder anbietet.'),
                for (final r in rows) _card(r, snap.data!.mine),
              ]),
            );
          },
        ),
      );
}

class _AData {
  _AData(this.rows, this.mine);
  final List<Map<String, dynamic>> rows;
  final Set<String> mine;
}

class _CreateAushilfe extends StatefulWidget {
  const _CreateAushilfe();
  @override
  State<_CreateAushilfe> createState() => _CreateState();
}

class _CreateState extends State<_CreateAushilfe> {
  List<Map<String, dynamic>> _clubs = [];
  bool _loading = true;
  bool _busy = false;
  String? _club;
  String _kind = 'referee';
  DateTime? _date;
  TimeOfDay? _time;
  final _city = TextEditingController();
  final _note = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _city.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final rows = await db.from('club_memberships').select('club_id, clubs(name, city, sport, status)').eq('user_id', db.auth.currentUser!.id);
      final list = <Map<String, dynamic>>[];
      for (final r in rows as List) {
        final c = r['clubs'];
        if (c is Map && c['status'] == 'approved') list.add({'id': '${r['club_id']}', 'name': '${c['name']}', 'city': '${c['city'] ?? ''}', 'sport': '${c['sport'] ?? 'Fußball'}'});
      }
      if (!mounted) return;
      setState(() {
        _clubs = list;
        _loading = false;
        if (list.isNotEmpty) {
          _club = list.first['id'] as String;
          _city.text = list.first['city'] as String;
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
    if (_club == null || _date == null) {
      setState(() => _error = 'Bitte Verein und Datum wählen.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final club = _clubs.firstWhere((c) => c['id'] == _club);
      final d = _date!;
      await db.from('aushilfen').insert({
        'club_id': _club,
        'kind': _kind,
        'sport': club['sport'],
        'match_date': '${d.year}-${_p(d.month)}-${_p(d.day)}',
        'kickoff': _time == null ? null : '${_p(_time!.hour)}:${_p(_time!.minute)}:00',
        'city': _city.text.trim().isEmpty ? null : _city.text.trim(),
        'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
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
        appBar: AppBar(title: const Text('Neuer Eintrag')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _clubs.isEmpty
                ? ListView(padding: const EdgeInsets.all(16), children: const [InfoBox(title: 'Verein nötig', body: 'Lege zuerst einen Verein an. Danach kannst du Aushilfen eintragen.')])
                : ListView(padding: const EdgeInsets.all(16), children: [
                    if (_clubs.length > 1) ...[
                      DropdownButtonFormField<String>(
                        value: _club,
                        decoration: const InputDecoration(labelText: 'Verein', border: OutlineInputBorder()),
                        items: [for (final c in _clubs) DropdownMenuItem(value: c['id'] as String, child: Text('${c['name']}'))],
                        onChanged: (v) => setState(() => _club = v),
                      ),
                      const SizedBox(height: 12),
                    ],
                    DropdownButtonFormField<String>(
                      value: _kind,
                      decoration: const InputDecoration(labelText: 'Was?', border: OutlineInputBorder()),
                      items: [for (final e in _kinds.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                      onChanged: (v) => setState(() => _kind = v ?? _kind),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final now = DateTime.now();
                        final d = await showDatePicker(context: context, initialDate: _date ?? now, firstDate: now, lastDate: now.add(const Duration(days: 365)));
                        if (d != null) setState(() => _date = d);
                      },
                      icon: const Icon(Icons.event),
                      label: Text(_date == null ? 'Datum wählen *' : '${_p(_date!.day)}.${_p(_date!.month)}.${_date!.year}'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 15, minute: 0));
                        if (t != null) setState(() => _time = t);
                      },
                      icon: const Icon(Icons.schedule),
                      label: Text(_time == null ? 'Uhrzeit (optional)' : '${_p(_time!.hour)}:${_p(_time!.minute)} Uhr'),
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: _city, maxLength: 80, decoration: const InputDecoration(labelText: 'Ort', border: OutlineInputBorder())),
                    const SizedBox(height: 4),
                    TextField(controller: _note, maxLength: 300, maxLines: 3, decoration: const InputDecoration(labelText: 'Hinweis (optional)', hintText: 'z. B. Kreisliga-Spiel, Anstoß 15 Uhr', border: OutlineInputBorder())),
                    if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Wird gespeichert ...' : 'Veröffentlichen')),
                  ]),
      );
}
