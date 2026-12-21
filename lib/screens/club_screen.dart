import 'package:flutter/material.dart';

import '../supabase_client.dart';

const federalStates = [
  'Baden-Württemberg', 'Bayern', 'Berlin', 'Brandenburg', 'Bremen', 'Hamburg', 'Hessen',
  'Mecklenburg-Vorpommern', 'Niedersachsen', 'Nordrhein-Westfalen', 'Rheinland-Pfalz',
  'Saarland', 'Sachsen', 'Sachsen-Anhalt', 'Schleswig-Holstein', 'Thüringen',
];

class ClubScreen extends StatefulWidget {
  const ClubScreen({super.key});
  @override
  State<ClubScreen> createState() => _ClubScreenState();
}

class _ClubScreenState extends State<ClubScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final uid = db.auth.currentUser!.id;
    final rows = await db
        .from('club_memberships')
        .select('role, clubs(id, name, city, federal_state, status)')
        .eq('user_id', uid);
    return List<Map<String, dynamic>>.from(rows);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _register() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const RegisterClubScreen()));
    if (ok == true) _reload();
  }

  String _statusText(String s) => switch (s) {
        'approved' => 'Freigegeben',
        'pending' => 'Wird geprüft',
        'rejected' => 'Abgelehnt',
        'suspended' => 'Gesperrt',
        _ => s,
      };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Der Vereinsbereich konnte nicht geladen werden.')));
        final list = snap.data ?? [];
        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Mein Verein', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          if (list.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Du hast noch keinen Verein. Reiche deinen Verein zur Prüfung ein. Nach der Freigabe kannst du Mannschaften anlegen und Spiele einstellen.')),
          ...list.map((m) {
            final c = Map<String, dynamic>.from(m['clubs'] as Map);
            final approved = c['status'] == 'approved';
            return Card(
              color: Colors.white,
              elevation: 0,
              child: ListTile(
                title: Text(c['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${c['city']}, ${c['federal_state']}\nStatus: ${_statusText(c['status'] as String)}'),
                isThreeLine: true,
                trailing: approved ? const Icon(Icons.chevron_right) : null,
                onTap: approved
                    ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClubDetailScreen(clubId: c['id'] as String, clubName: c['name'] as String, federalState: c['federal_state'] as String, city: c['city'] as String)))
                    : null,
              ),
            );
          }),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: _register, icon: const Icon(Icons.add), label: const Text('Verein registrieren')),
        ]);
      },
    );
  }
}

class RegisterClubScreen extends StatefulWidget {
  const RegisterClubScreen({super.key});
  @override
  State<RegisterClubScreen> createState() => _RegisterClubScreenState();
}

class _RegisterClubScreenState extends State<RegisterClubScreen> {
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _plz = TextEditingController();
  final _assoc = TextEditingController();
  final _web = TextEditingController();
  String? _state;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _plz.dispose();
    _assoc.dispose();
    _web.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _city.text.trim().isEmpty || _state == null) {
      setState(() => _error = 'Bitte Vereinsname, Ort und Bundesland angeben.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await db.from('clubs').insert({
        'name': _name.text.trim(),
        'city': _city.text.trim(),
        'federal_state': _state,
        if (_plz.text.trim().isNotEmpty) 'postal_code': _plz.text.trim(),
        if (_assoc.text.trim().isNotEmpty) 'association': _assoc.text.trim(),
        if (_web.text.trim().isNotEmpty) 'website': _web.text.trim(),
        'submitted_by': db.auth.currentUser!.id,
        'status': 'pending',
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      setState(() => _error = 'Das Speichern hat nicht geklappt. Du kannst höchstens drei Anträge gleichzeitig offen haben.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verein registrieren')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Vereinsname')),
        TextField(controller: _city, decoration: const InputDecoration(labelText: 'Ort')),
        TextField(controller: _plz, decoration: const InputDecoration(labelText: 'Postleitzahl (optional)'), keyboardType: TextInputType.number),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _state,
          decoration: const InputDecoration(labelText: 'Bundesland'),
          items: federalStates.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
          onChanged: (v) => setState(() => _state = v),
        ),
        TextField(controller: _assoc, decoration: const InputDecoration(labelText: 'Landesverband (optional)')),
        TextField(controller: _web, decoration: const InputDecoration(labelText: 'Webseite (optional)'), keyboardType: TextInputType.url),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Bitte warten …' : 'Zur Prüfung einreichen')),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!)),
        const SizedBox(height: 12),
        const Text('Dein Verein wird geprüft und danach freigegeben. Erst dann sind seine Spielgesuche für andere sichtbar.', style: TextStyle(color: Colors.black54, fontSize: 12)),
      ]),
    );
  }
}

class ClubDetailScreen extends StatefulWidget {
  const ClubDetailScreen({super.key, required this.clubId, required this.clubName, required this.federalState, required this.city});
  final String clubId, clubName, federalState, city;
  @override
  State<ClubDetailScreen> createState() => _ClubDetailScreenState();
}

class _ClubDetailScreenState extends State<ClubDetailScreen> {
  late Future<List<Map<String, dynamic>>> _teams = _loadTeams();

  Future<List<Map<String, dynamic>>> _loadTeams() async {
    final rows = await db.from('teams').select('id, name, age_group').eq('club_id', widget.clubId).order('name');
    return List<Map<String, dynamic>>.from(rows);
  }

  void _reload() => setState(() => _teams = _loadTeams());

  Future<void> _addTeam() async {
    final nameCtl = TextEditingController();
    final ageCtl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mannschaft anlegen'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameCtl, decoration: const InputDecoration(labelText: 'Name (z. B. 1. Herren)')),
          TextField(controller: ageCtl, decoration: const InputDecoration(labelText: 'Altersklasse (z. B. Herren, U17)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Speichern')),
        ],
      ),
    );
    final name = nameCtl.text.trim();
    final age = ageCtl.text.trim();
    nameCtl.dispose();
    ageCtl.dispose();
    if (ok != true || name.isEmpty || age.isEmpty) return;
    try {
      await db.from('teams').insert({'club_id': widget.clubId, 'name': name, 'age_group': age});
      _reload();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Die Mannschaft konnte nicht angelegt werden.')));
    }
  }

  Future<void> _newOffer(List<Map<String, dynamic>> teams) async {
    if (teams.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lege zuerst eine Mannschaft an.')));
      return;
    }
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => NewOfferScreen(clubId: widget.clubId, teams: teams, federalState: widget.federalState, city: widget.city),
    ));
    if (ok == true && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dein Spielgesuch ist veröffentlicht.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.clubName)),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _teams,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final teams = snap.data ?? [];
          return ListView(padding: const EdgeInsets.all(16), children: [
            const Text('Mannschaften', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (teams.isEmpty) const Text('Noch keine Mannschaft angelegt.'),
            ...teams.map((t) => ListTile(contentPadding: EdgeInsets.zero, title: Text(t['name'] as String), subtitle: Text(t['age_group'] as String))),
            OutlinedButton.icon(onPressed: _addTeam, icon: const Icon(Icons.add), label: const Text('Mannschaft anlegen')),
            const SizedBox(height: 20),
            FilledButton.icon(onPressed: () => _newOffer(teams), icon: const Icon(Icons.sports_soccer), label: const Text('Spiel einstellen')),
          ]);
        },
      ),
    );
  }
}

class NewOfferScreen extends StatefulWidget {
  const NewOfferScreen({super.key, required this.clubId, required this.teams, required this.federalState, required this.city});
  final String clubId, federalState, city;
  final List<Map<String, dynamic>> teams;
  @override
  State<NewOfferScreen> createState() => _NewOfferScreenState();
}

class _NewOfferScreenState extends State<NewOfferScreen> {
  String? _teamId;
  String _kind = 'opponent_needed';
  DateTime? _date;
  late final _city = TextEditingController(text: widget.city);
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _city.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: now.add(const Duration(days: 14)), firstDate: now, lastDate: now.add(const Duration(days: 730)));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    if (_teamId == null || _date == null || _city.text.trim().isEmpty) {
      setState(() => _error = 'Bitte Mannschaft, Datum und Ort angeben.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await db.from('match_posts').insert({
        'club_id': widget.clubId,
        'team_id': _teamId,
        'kind': _kind,
        'match_date': _date!.toIso8601String().substring(0, 10),
        'venue_city': _city.text.trim(),
        'federal_state': widget.federalState,
        if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
        'created_by': db.auth.currentUser!.id,
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      setState(() => _error = 'Das Gesuch konnte nicht gespeichert werden. Dein Verein muss freigegeben sein.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _date;
    return Scaffold(
      appBar: AppBar(title: const Text('Spiel einstellen')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        DropdownButtonFormField<String>(
          value: _teamId,
          decoration: const InputDecoration(labelText: 'Mannschaft'),
          items: widget.teams.map((t) => DropdownMenuItem(value: t['id'] as String, child: Text('${t['name']} (${t['age_group']})'))).toList(),
          onChanged: (v) => setState(() => _teamId = v),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          ChoiceChip(label: const Text('Gegner gesucht'), selected: _kind == 'opponent_needed', onSelected: (_) => setState(() => _kind = 'opponent_needed')),
          ChoiceChip(label: const Text('Spiel angeboten'), selected: _kind == 'match_offered', onSelected: (_) => setState(() => _kind = 'match_offered')),
        ]),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _pickDate,
          icon: const Icon(Icons.calendar_month),
          label: Text(d == null ? 'Datum wählen' : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}'),
        ),
        TextField(controller: _city, decoration: const InputDecoration(labelText: 'Spielort')),
        TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Hinweise (optional)'), maxLines: 3),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Bitte warten …' : 'Veröffentlichen')),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!)),
      ]),
    );
  }
}
