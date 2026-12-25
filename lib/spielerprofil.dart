import 'package:flutter/material.dart';

import 'config.dart';
import 'sports.dart';
import 'theme.dart';

const _ageGroups = ['Jugend', 'Herren', 'Damen', 'Ü32', 'Ü40', 'Ü50'];

class MyPlayerProfileScreen extends StatefulWidget {
  const MyPlayerProfileScreen({super.key});
  @override
  State<MyPlayerProfileScreen> createState() => _MyProfileState();
}

class _MyProfileState extends State<MyPlayerProfileScreen> {
  final _nick = TextEditingController();
  final _pos = TextEditingController();
  final _city = TextEditingController();
  final _prev = TextEditingController();
  final _note = TextEditingController();
  final _contact = TextEditingController();
  String? _age;
  String _sport = 'Fußball';
  bool _available = true;
  bool _visible = false;
  bool _exists = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_nick, _pos, _city, _prev, _note, _contact]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final r = await db.from('player_profiles').select().eq('user_id', uid).maybeSingle();
      if (r != null) {
        _exists = true;
        _nick.text = '${r['nick']}';
        _pos.text = '${r['position'] ?? ''}';
        _city.text = '${r['city'] ?? ''}';
        _prev.text = '${r['prev_clubs'] ?? ''}';
        _note.text = '${r['note'] ?? ''}';
        _contact.text = '${r['contact'] ?? ''}';
        _age = r['age_group'] as String?;
        _sport = '${r['sport'] ?? 'Fußball'}';
        _available = r['available'] != false;
        _visible = r['visible'] == true;
      } else {
        _sport = sportNotifier.value == allSports ? 'Fußball' : sportNotifier.value;
      }
    } catch (e) {
      _error = friendlyError(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  String? _n(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (_nick.text.trim().isEmpty) {
      setState(() => _error = 'Bitte gib einen Vornamen oder Spitznamen an.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final data = {
      'nick': _nick.text.trim(),
      'sport': _sport,
      'position': _n(_pos),
      'age_group': _age,
      'city': _n(_city),
      'prev_clubs': _n(_prev),
      'note': _n(_note),
      'contact': _n(_contact),
      'available': _available,
      'visible': _visible,
    };
    try {
      if (_exists) {
        await db.from('player_profiles').update({...data, 'updated_at': DateTime.now().toUtc().toIso8601String()}).eq('user_id', db.auth.currentUser!.id);
      } else {
        await db.from('player_profiles').insert(data);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Spielerprofil gespeichert.')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  Future<void> _delete() async {
    try {
      await db.from('player_profiles').delete().eq('user_id', db.auth.currentUser!.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mein Spielerprofil')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : db.auth.currentUser == null
                ? ListView(padding: const EdgeInsets.all(16), children: const [InfoBox(title: 'Bitte anmelden', body: 'Melde dich im Profil an, um ein Spielerprofil anzulegen.')])
                : ListView(padding: const EdgeInsets.all(16), children: [
                    const InfoBox(
                      title: 'So funktioniert es',
                      body: 'Dein Profil ist nur für angemeldete Nutzer sichtbar, und nur wenn du es unten freigibst. Gib nichts an, was du nicht teilen möchtest. Unter 18 Jahren bitte nur mit Zustimmung der Eltern und ohne private Kontaktdaten.',
                    ),
                    const SizedBox(height: 14),
                    TextField(controller: _nick, decoration: const InputDecoration(labelText: 'Vorname oder Spitzname *', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    PickerField(label: 'Sportart', value: _sport, options: sportList, onSelected: (v) => setState(() => _sport = v)),
                    const SizedBox(height: 12),
                    TextField(controller: _pos, decoration: const InputDecoration(labelText: 'Position (z. B. Torwart, Innenverteidiger)', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    PickerField(label: 'Altersgruppe', value: _age, options: _ageGroups, onSelected: (v) => setState(() => _age = v)),
                    const SizedBox(height: 12),
                    TextField(controller: _city, decoration: const InputDecoration(labelText: 'Ort oder Region', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: _prev, maxLines: 3, decoration: const InputDecoration(labelText: 'Bisherige Vereine', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: _note, maxLines: 3, decoration: const InputDecoration(labelText: 'Kurz über dich', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    TextField(controller: _contact, decoration: const InputDecoration(labelText: 'Kontakt (freiwillig, z. B. E-Mail)', border: OutlineInputBorder())),
                    SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Ich suche einen Verein'), subtitle: const Text('Nur dann erscheinst du in der Spielersuche.'), value: _available, onChanged: (v) => setState(() => _available = v)),
                    SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Profil für andere sichtbar'), subtitle: const Text('Angemeldete Nutzer können dein Profil sehen.'), value: _visible, onChanged: (v) => setState(() => _visible = v)),
                    if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Wird gespeichert ...' : 'Profil speichern')),
                    if (_exists) TextButton(onPressed: _delete, child: const Text('Profil löschen')),
                  ]),
      );
}

class PlayerSearchScreen extends StatefulWidget {
  const PlayerSearchScreen({super.key});
  @override
  State<PlayerSearchScreen> createState() => _SearchState();
}

class _SearchState extends State<PlayerSearchScreen> {
  final _q = TextEditingController();
  late Future<List<Map<String, dynamic>>> _future = _load();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    var query = db.from('player_profiles').select('nick, sport, position, age_group, city, prev_clubs, note, contact, user_id').eq('visible', true).eq('available', true);
    if (sportNotifier.value != allSports) query = query.eq('sport', sportNotifier.value);
    final rows = await query.order('updated_at', ascending: false).limit(100);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Spieler finden · ${sportNotifier.value}')),
        body: db.auth.currentUser == null
            ? ListView(padding: const EdgeInsets.all(16), children: const [InfoBox(title: 'Bitte anmelden', body: 'Die Spielersuche ist für angemeldete Nutzer da. Melde dich im Profil an.')])
            : FutureBuilder<List<Map<String, dynamic>>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
                  if (snap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))]);
                  final q = _q.text.trim().toLowerCase();
                  final rows = [
                    for (final r in snap.data!)
                      if (q.isEmpty || '${r['position']} ${r['city']} ${r['age_group']} ${r['nick']}'.toLowerCase().contains(q)) r
                  ];
                  return ListView(padding: const EdgeInsets.all(16), children: [
                    TextField(controller: _q, onChanged: (_) => setState(() {}), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Position, Ort oder Altersgruppe', border: OutlineInputBorder())),
                    const SizedBox(height: 12),
                    if (rows.isEmpty) const InfoBox(title: 'Niemand gefunden', body: 'Noch hat niemand in dieser Sportart ein Profil freigegeben.'),
                    for (final r in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${r['nick']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                            Text([for (final k in ['position', 'age_group', 'city']) if (r[k] != null && '${r[k]}'.isNotEmpty) '${r[k]}'].join(' · ')),
                            if (r['prev_clubs'] != null && '${r['prev_clubs']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Bisher: ${r['prev_clubs']}')),
                            if (r['note'] != null && '${r['note']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${r['note']}')),
                            if (r['contact'] != null && '${r['contact']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: SelectableText('Kontakt: ${r['contact']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                          ]),
                        ),
                      ),
                  ]);
                },
              ),
      );
}
