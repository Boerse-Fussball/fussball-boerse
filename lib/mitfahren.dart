import 'package:flutter/material.dart';

import 'config.dart';
import 'mehr.dart';
import 'messages.dart';
import 'theme.dart';

const _kinds = {'offer': 'Plätze frei', 'search': 'Mitfahrt gesucht'};

class RidesScreen extends StatefulWidget {
  const RidesScreen({super.key});
  @override
  State<RidesScreen> createState() => _RidesState();
}

class _RidesState extends State<RidesScreen> {
  late Future<_RideData> _future = _load();

  Future<_RideData> _load() async {
    final rows = await db
        .from('rides')
        .select('id, club_id, kind, event_title, from_city, to_city, ride_date, kickoff, seats, note, clubs(name)')
        .eq('status', 'open')
        .gte('ride_date', isoDate(DateTime.now()))
        .order('ride_date')
        .limit(100);
    final mine = <String>{};
    final uid = db.auth.currentUser?.id;
    if (uid != null) {
      final m = await db.from('club_memberships').select('club_id').eq('user_id', uid);
      for (final r in m as List) {
        mine.add('${r['club_id']}');
      }
    }
    return _RideData(List<Map<String, dynamic>>.from(rows as List), mine);
  }

  void _reload() => setState(() => _future = _load());
  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _delete(String id) async {
    try {
      await db.from('rides').delete().eq('id', id);
      if (mounted) _reload();
    } catch (e) {
      if (mounted) _msg(friendlyError(e));
    }
  }

  Future<void> _create() async {
    if (db.auth.currentUser == null) {
      _msg('Melde dich im Profil an, um eine Fahrt einzutragen.');
      return;
    }
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const _CreateRide()));
    if (ok == true && mounted) {
      _msg('Fahrt eingetragen.');
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mitfahrbörse')),
        floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add), label: const Text('Fahrt eintragen')),
        body: FutureBuilder<_RideData>(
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
                const InfoBox(title: 'Fahrgemeinschaften', body: 'Biete freie Plätze an oder suche eine Mitfahrt zu Auswärtsspielen. Absprachen und Kosten klärt ihr direkt über den Chat. Gib hier keine Privatadressen an.'),
                const SizedBox(height: 12),
                if (rows.isEmpty) const InfoBox(title: 'Noch nichts eingetragen', body: 'Tippe auf „Fahrt eintragen“, um Plätze anzubieten oder eine Mitfahrt zu suchen.'),
                for (final r in rows) _card(r, snap.data!.mine),
              ]),
            );
          },
        ),
      );

  Widget _card(Map<String, dynamic> r, Set<String> mine) {
    final clubName = '${(r['clubs'] as Map?)?['name'] ?? 'Verein'}';
    final isMine = mine.contains('${r['club_id']}');
    final k = r['kickoff'] as String?;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        accent: isMine ? AppColors.green : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(r['kind'] == 'offer' ? Icons.directions_car : Icons.hail, color: AppColors.gold),
            const SizedBox(width: 10),
            Expanded(child: Text('${_kinds[r['kind']] ?? 'Fahrt'}${r['seats'] != null && r['kind'] == 'offer' ? ' (${r['seats']})' : ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            if (isMine) const TagChip('Euer Eintrag', color: AppColors.green),
          ]),
          const SizedBox(height: 4),
          Text('${r['from_city']} → ${r['to_city']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('${germanDate('${r['ride_date']}')}${k != null && k.length >= 5 ? ' · ${k.substring(0, 5)} Uhr' : ''} · $clubName'),
          if (r['event_title'] != null && '${r['event_title']}'.isNotEmpty) Text('${r['event_title']}'),
          if (r['note'] != null && '${r['note']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${r['note']}')),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            if (!isMine)
              FilledButton.icon(
                onPressed: () => startConversation(context, otherClubId: '${r['club_id']}', otherClubName: clubName),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Nachricht senden'),
              ),
            if (isMine) TextButton(onPressed: () => _delete('${r['id']}'), child: const Text('Löschen')),
          ]),
        ]),
      ),
    );
  }
}

class _RideData {
  _RideData(this.rows, this.mine);
  final List<Map<String, dynamic>> rows;
  final Set<String> mine;
}

class _CreateRide extends StatefulWidget {
  const _CreateRide();
  @override
  State<_CreateRide> createState() => _CreateRideState();
}

class _CreateRideState extends State<_CreateRide> {
  List<Map<String, dynamic>> _clubs = [];
  bool _loading = true;
  bool _busy = false;
  String? _club;
  String _kind = 'offer';
  DateTime? _date;
  TimeOfDay? _time;
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _event = TextEditingController();
  final _seats = TextEditingController(text: '3');
  final _note = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    for (final c in [_from, _to, _event, _seats, _note]) {
      c.dispose();
    }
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
          _from.text = list.first['city'] as String;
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
    if (_club == null || _date == null || _from.text.trim().isEmpty || _to.text.trim().isEmpty) {
      setState(() => _error = 'Bitte Verein, Datum, Start und Ziel angeben.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await db.from('rides').insert({
        'club_id': _club,
        'kind': _kind,
        'event_title': _event.text.trim().isEmpty ? null : _event.text.trim(),
        'from_city': _from.text.trim(),
        'to_city': _to.text.trim(),
        'ride_date': isoDate(_date!),
        'kickoff': _time == null ? null : '${zwei(_time!.hour)}:${zwei(_time!.minute)}:00',
        'seats': _kind == 'offer' ? int.tryParse(_seats.text.trim()) : null,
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
        appBar: AppBar(title: const Text('Fahrt eintragen')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _clubs.isEmpty
                ? ListView(padding: const EdgeInsets.all(16), children: const [InfoBox(title: 'Kein Verein', body: 'Fahrten können Mitglieder eines bestätigten Vereins eintragen. Lege im Reiter „Verein“ deinen Verein an.')])
                : ListView(padding: const EdgeInsets.all(16), children: [
                    PickerField(
                      label: 'Dein Verein',
                      value: _clubs.firstWhere((c) => c['id'] == _club)['name'] as String,
                      options: [for (final c in _clubs) c['name'] as String],
                      onSelected: (n) => setState(() {
                        final c = _clubs.firstWhere((c) => c['name'] == n);
                        _club = c['id'] as String;
                        _from.text = c['city'] as String;
                      }),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: [for (final e in _kinds.entries) ButtonSegment(value: e.key, label: Text(e.value))],
                      selected: {_kind},
                      onSelectionChanged: (s) => setState(() => _kind = s.first),
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: _event, decoration: const InputDecoration(labelText: 'Anlass (optional, z. B. Auswärtsspiel in Bautzen)', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: _from, decoration: const InputDecoration(labelText: 'Start (Ort)', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: _to, decoration: const InputDecoration(labelText: 'Ziel (Ort)', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                            if (d != null) setState(() => _date = d);
                          },
                          icon: const Icon(Icons.event),
                          label: Text(_date == null ? 'Datum wählen' : germanDate(isoDate(_date!))),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 12, minute: 0));
                            if (t != null) setState(() => _time = t);
                          },
                          icon: const Icon(Icons.schedule),
                          label: Text(_time == null ? 'Abfahrt (optional)' : '${zwei(_time!.hour)}:${zwei(_time!.minute)} Uhr'),
                        ),
                      ),
                    ]),
                    if (_kind == 'offer') ...[
                      const SizedBox(height: 12),
                      TextField(controller: _seats, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Freie Plätze', border: OutlineInputBorder())),
                    ],
                    const SizedBox(height: 12),
                    TextField(controller: _note, maxLines: 2, decoration: const InputDecoration(labelText: 'Hinweis (optional, keine Privatadresse)', border: OutlineInputBorder())),
                    if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Wird gespeichert ...' : 'Fahrt speichern')),
                  ]),
      );
}
