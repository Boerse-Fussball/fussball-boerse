import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'manage.dart';
import 'events.dart';
import 'pitches.dart';
import 'sports.dart';

String clubStatusLabel(String status) {
  switch (status) {
    case 'approved':
      return 'Aktiv';
    case 'pending':
      return 'Freigabe ausstehend';
    case 'rejected':
      return 'Abgelehnt';
    case 'suspended':
      return 'Gesperrt';
    default:
      return status;
  }
}

class ClubTab extends StatefulWidget {
  const ClubTab({super.key});
  @override
  State<ClubTab> createState() => _ClubTabState();
}

class _ClubTabState extends State<ClubTab> {
  late Future<List<Map<String, dynamic>>> _future;
  StreamSubscription<AuthState>? _sub;

  @override
  void initState() {
    super.initState();
    _future = _load();
    _sub = db.auth.onAuthStateChange.listen((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _refresh() => setState(() => _future = _load());

  Future<List<Map<String, dynamic>>> _load() async {
    final user = db.auth.currentUser;
    if (user == null) return <Map<String, dynamic>>[];
    final rows = await db.from('club_memberships').select('role, clubs(id, name, city, federal_state, status)').eq('user_id', user.id);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> _register() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const ClubRegistrationScreen()));
    if (ok == true && mounted) {
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verein angelegt. Du kannst jetzt Mannschaften anlegen und Spiele veröffentlichen.')));
    }
  }

  Future<void> _editClub(String clubId) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EditClubScreen(clubId: clubId)));
    if (ok == true && mounted) _refresh();
  }

  void _openTeams(String clubId, String clubName) {
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => TeamsManageScreen(clubId: clubId, clubName: clubName)));
  }

  @override
  Widget build(BuildContext context) {
    if (db.auth.currentUser == null) {
      return ListView(padding: const EdgeInsets.all(16), children: const [
        Text('Mein Verein', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        SizedBox(height: 12),
        InfoBox(title: 'Anmeldung nötig', body: 'Melde dich im Bereich Profil an, um deinen Verein zu registrieren und Spielgesuche zu veröffentlichen.'),
      ]);
    }
    return RefreshIndicator(
      onRefresh: () async {
        _refresh();
        try {
          await _future;
        } catch (_) {}
      },
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          final children = <Widget>[
            const Text('Mein Verein', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
          ];
          if (snap.connectionState != ConnectionState.done) {
            children.add(const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())));
          } else if (snap.hasError) {
            children.add(const InfoBox(title: 'Laden nicht möglich', body: 'Prüfe deine Internetverbindung und ziehe die Seite zum Aktualisieren nach unten.'));
          } else {
            final rows = snap.data ?? <Map<String, dynamic>>[];
            if (rows.isEmpty) {
              children.add(const InfoBox(title: 'Noch kein Verein', body: 'Registriere deinen Verein. Er ist sofort aktiv, dann kannst du Mannschaften anlegen und Spiele veröffentlichen.'));
            }
            for (final row in rows) {
              children.add(_clubCard(row));
            }
          }
          children.add(const SizedBox(height: 12));
          children.add(FilledButton.icon(onPressed: _register, icon: const Icon(Icons.add), label: const Text('Verein registrieren')));
          children.add(const SizedBox(height: 8));
          children.add(OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const MineScreen())),
            icon: const Icon(Icons.list_alt_outlined),
            label: const Text('Meine Einträge verwalten'),
          ));
          children.add(const SizedBox(height: 8));
          children.add(OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const PitchMarketScreen())),
            icon: const Icon(Icons.stadium_outlined),
            label: const Text('Platzbörse: Platz anbieten oder mieten'),
          ));
          children.add(const SizedBox(height: 8));
          children.add(OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const HallEventsScreen())),
            icon: const Icon(Icons.emoji_events_outlined),
            label: const Text('Hallen-Events: Turnier oder Gaudi anlegen'),
          ));
          return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: children);
        },
      ),
    );
  }

  Widget _clubCard(Map<String, dynamic> row) {
    final club = row['clubs'];
    if (club is! Map) return const SizedBox.shrink();
    final role = row['role'] as String? ?? '';
    final status = club['status'] as String? ?? '';
    final canManage = status == 'approved' && (role == 'owner' || role == 'manager');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${club['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 4),
          Text('${club['city']} · ${club['federal_state']}'),
          const SizedBox(height: 8),
          Chip(label: Text(clubStatusLabel(status))),
          if (status == 'pending')
            const Padding(padding: EdgeInsets.only(top: 8), child: Text('Dein Verein wird kurz geprüft. Bis dahin kannst du noch keine Mannschaften anlegen.')),
          if (status == 'suspended')
            const Padding(padding: EdgeInsets.only(top: 8), child: Text('Dein Verein wurde gesperrt. Bei Fragen melde dich über das Impressum.')),
          if (canManage)
            Wrap(alignment: WrapAlignment.end, spacing: 4, children: [
              TextButton.icon(onPressed: () => _editClub('${club['id']}'), icon: const Icon(Icons.edit_outlined), label: const Text('Bearbeiten')),
              TextButton.icon(onPressed: () => _openTeams('${club['id']}', '${club['name']}'), icon: const Icon(Icons.groups_outlined), label: const Text('Mannschaften')),
            ]),
        ]),
      ),
    );
  }
}

class ClubRegistrationScreen extends StatefulWidget {
  const ClubRegistrationScreen({super.key});
  @override
  State<ClubRegistrationScreen> createState() => _ClubRegistrationScreenState();
}

class _ClubRegistrationScreenState extends State<ClubRegistrationScreen> {
  final _name = TextEditingController();
  final _association = TextEditingController();
  final _city = TextEditingController();
  final _postal = TextEditingController();
  final _website = TextEditingController();
  String? _state;
  String _sport = defaultSport();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _association.dispose();
    _city.dispose();
    _postal.dispose();
    _website.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final user = db.auth.currentUser;
    if (user == null) return;
    if (_name.text.trim().isEmpty || _city.text.trim().isEmpty || _state == null) {
      setState(() => _error = 'Bitte Vereinsname, Ort und Bundesland ausfüllen.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    String? website = _website.text.trim();
    if (website.isEmpty) website = null;
    String? association = _association.text.trim();
    if (association.isEmpty) association = null;
    String? postal = _postal.text.trim();
    if (postal.isEmpty) postal = null;
    try {
      await db.from('clubs').insert({
        'name': _name.text.trim(),
        'association': association,
        'federal_state': _state,
        'city': _city.text.trim(),
        'postal_code': postal,
        'website': website,
        'submitted_by': user.id,
        'sport': _sport,
      });
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Verein registrieren')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const InfoBox(title: 'So geht es weiter', body: 'Dein Verein ist sofort aktiv. Wir kontrollieren Vereine im Nachhinein und können sie bei Verstößen sperren. Du wirst automatisch Inhaber des Vereins.'),
          const SizedBox(height: 16),
          PickerField(label: 'Sportart *', value: _sport, options: sportList, onSelected: (v) => setState(() => _sport = v)),
          const SizedBox(height: 12),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Vereinsname *', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _association, decoration: const InputDecoration(labelText: 'Landesverband (optional)', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          PickerField(label: 'Bundesland *', value: _state, options: bundeslaender, onSelected: (v) => setState(() => _state = v)),
          const SizedBox(height: 12),
          TextField(controller: _city, decoration: const InputDecoration(labelText: 'Ort *', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _postal, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Postleitzahl (empfohlen für die Umkreissuche)', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          TextField(controller: _website, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Webseite (optional)', border: OutlineInputBorder())),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Wird gespeichert ...' : 'Verein anlegen')),
        ]),
      );
}

class TeamsScreen extends StatefulWidget {
  const TeamsScreen({super.key, required this.clubId, required this.clubName});
  final String clubId, clubName;
  @override
  State<TeamsScreen> createState() => _TeamsScreenState();
}

class _TeamsScreenState extends State<TeamsScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await db.from('teams').select('id, name, age_group').eq('club_id', widget.clubId).order('name');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> _add() async {
    final result = await showDialog<List<String>>(context: context, builder: (_) => const _TeamDialog());
    if (result == null) return;
    try {
      await db.from('teams').insert({'club_id': widget.clubId, 'name': result[0], 'age_group': result[1]});
      if (!mounted) return;
      setState(() => _future = _load());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Mannschaften · ${widget.clubName}')),
        floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Mannschaft')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return const Padding(padding: EdgeInsets.all(16), child: InfoBox(title: 'Laden nicht möglich', body: 'Prüfe deine Internetverbindung.'));
            final teams = snap.data ?? <Map<String, dynamic>>[];
            if (teams.isEmpty) {
              return const Padding(padding: EdgeInsets.all(16), child: InfoBox(title: 'Noch keine Mannschaft', body: 'Lege eine Mannschaft an, zum Beispiel Herren oder A-Junioren. Dann kannst du Spiele veröffentlichen.'));
            }
            return ListView(padding: const EdgeInsets.all(16), children: [
              for (final t in teams) Card(child: ListTile(leading: const Icon(Icons.groups_outlined), title: Text('${t['name']}'), subtitle: Text('${t['age_group']}'))),
            ]);
          },
        ),
      );
}

class _TeamDialog extends StatefulWidget {
  const _TeamDialog();
  @override
  State<_TeamDialog> createState() => _TeamDialogState();
}

class _TeamDialogState extends State<_TeamDialog> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  bool _showError = false;

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Mannschaft anlegen'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _name, decoration: InputDecoration(labelText: 'Name (z. B. Erste Herren)', errorText: _showError && _name.text.trim().isEmpty ? 'Pflichtfeld' : null)),
          TextField(controller: _age, decoration: InputDecoration(labelText: 'Altersklasse (z. B. Herren)', errorText: _showError && _age.text.trim().isEmpty ? 'Pflichtfeld' : null)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(
            onPressed: () {
              if (_name.text.trim().isEmpty || _age.text.trim().isEmpty) {
                setState(() => _showError = true);
                return;
              }
              Navigator.pop(context, <String>[_name.text.trim(), _age.text.trim()]);
            },
            child: const Text('Anlegen'),
          ),
        ],
      );
}

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});
  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  late Future<List<Map<String, dynamic>>> _teamsFuture;
  List<Map<String, dynamic>> _teams = <Map<String, dynamic>>[];
  final _city = TextEditingController();
  final _notes = TextEditingController();
  String? _teamLabel;
  String? _state;
  String _kind = 'opponent_needed';
  DateTime? _date;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _teamsFuture = _loadTeams().then((t) {
      _teams = t;
      return t;
    });
  }

  @override
  void dispose() {
    _city.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadTeams() async {
    final user = db.auth.currentUser;
    if (user == null) return <Map<String, dynamic>>[];
    final memberships = await db.from('club_memberships').select('club_id, clubs(name, status)').eq('user_id', user.id);
    final approved = <String>[];
    for (final m in (memberships as List)) {
      final club = m['clubs'];
      if (club is Map && club['status'] == 'approved') approved.add('${m['club_id']}');
    }
    if (approved.isEmpty) return <Map<String, dynamic>>[];
    final teams = await db.from('teams').select('id, name, age_group, club_id, clubs(name)').inFilter('club_id', approved);
    return List<Map<String, dynamic>>.from(teams as List);
  }

  String _label(Map<String, dynamic> t) {
    final c = t['clubs'];
    final clubName = c is Map ? '${c['name']}' : '';
    return '$clubName – ${t['name']} (${t['age_group']})';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: _date ?? now.add(const Duration(days: 7)), firstDate: now, lastDate: now.add(const Duration(days: 365)));
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    final user = db.auth.currentUser;
    if (user == null) return;
    if (_teamLabel == null || _date == null || _city.text.trim().isEmpty || _state == null) {
      setState(() => _error = 'Bitte Mannschaft, Termin, Ort und Bundesland ausfüllen.');
      return;
    }
    final team = _teams.firstWhere((t) => _label(t) == _teamLabel);
    final notes = _notes.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await db.from('match_posts').insert({
        'club_id': team['club_id'],
        'team_id': team['id'],
        'kind': _kind,
        'match_date': isoDate(_date!),
        'venue_city': _city.text.trim(),
        'federal_state': _state,
        'notes': notes.isEmpty ? null : notes,
        'created_by': user.id,
      });
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Spiel veröffentlichen')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _teamsFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return const Padding(padding: EdgeInsets.all(16), child: InfoBox(title: 'Laden nicht möglich', body: 'Prüfe deine Internetverbindung.'));
            if (_teams.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: InfoBox(title: 'Noch nicht möglich', body: 'Du brauchst einen aktiven Verein mit mindestens einer Mannschaft. Registriere deinen Verein im Bereich Verein und lege dort eine Mannschaft an.'),
              );
            }
            return ListView(padding: const EdgeInsets.all(16), children: [
              PickerField(label: 'Mannschaft', value: _teamLabel, options: _teams.map(_label).toList(), onSelected: (v) => setState(() => _teamLabel = v)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                ChoiceChip(label: const Text('Gegner gesucht'), selected: _kind == 'opponent_needed', onSelected: (_) => setState(() => _kind = 'opponent_needed')),
                ChoiceChip(label: const Text('Spiel angeboten'), selected: _kind == 'match_offered', onSelected: (_) => setState(() => _kind = 'match_offered')),
              ]),
              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.calendar_month_outlined), label: Text(_date == null ? 'Termin wählen' : germanDate(isoDate(_date!)))),
              const SizedBox(height: 12),
              TextField(controller: _city, decoration: const InputDecoration(labelText: 'Spielort *', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              PickerField(label: 'Bundesland *', value: _state, options: bundeslaender, onSelected: (v) => setState(() => _state = v)),
              const SizedBox(height: 12),
              TextField(controller: _notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Hinweise (optional)', border: OutlineInputBorder())),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
              const SizedBox(height: 16),
              FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Wird gesendet ...' : 'Veröffentlichen')),
            ]);
          },
        ),
      );
}
