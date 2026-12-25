import 'package:flutter/material.dart';

import 'config.dart';
import 'sports.dart';
import 'models.dart';
import 'theme.dart';
import 'transfers.dart';

String? _nullIfEmpty(String s) {
  final t = s.trim();
  return t.isEmpty ? null : t;
}

void _snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirmDeleteOffer(BuildContext context, Offer o) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Spielgesuch löschen?'),
      content: Text('Das Gesuch von ${o.club} am ${o.date} wird endgültig gelöscht.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Löschen')),
      ],
    ),
  );
  if (ok != true) return false;
  try {
    final rows = await db.from('match_posts').delete().eq('id', o.id).select('id');
    if ((rows as List).isEmpty) throw StateError('nichts gelöscht');
    return true;
  } catch (e) {
    if (context.mounted) _snack(context, friendlyError(e));
    return false;
  }
}

class EditPostScreen extends StatefulWidget {
  const EditPostScreen({super.key, required this.offer});
  final Offer offer;
  @override
  State<EditPostScreen> createState() => _EditPostScreenState();
}

class _EditPostScreenState extends State<EditPostScreen> {
  late final TextEditingController _city = TextEditingController(text: widget.offer.city);
  late final TextEditingController _notes = TextEditingController(text: widget.offer.notes);
  late String _kind = widget.offer.rawKind;
  late String? _state = widget.offer.state;
  late DateTime? _date = DateTime.tryParse(widget.offer.isoDate);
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
    final today = DateTime(now.year, now.month, now.day);
    final current = _date ?? today.add(const Duration(days: 7));
    final first = current.isBefore(today) ? current : today;
    final picked = await showDatePicker(context: context, initialDate: current, firstDate: first, lastDate: today.add(const Duration(days: 730)));
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (_date == null || _city.text.trim().isEmpty || _state == null) {
      setState(() => _error = 'Bitte Termin, Ort und Bundesland ausfüllen.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final rows = await db
          .from('match_posts')
          .update({
            'kind': _kind,
            'match_date': isoDate(_date!),
            'venue_city': _city.text.trim(),
            'federal_state': _state,
            'notes': _nullIfEmpty(_notes.text),
          })
          .eq('id', widget.offer.id)
          .select('id');
      if ((rows as List).isEmpty) throw StateError('nichts geändert');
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
        appBar: AppBar(title: const Text('Spielgesuch bearbeiten')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          AppCard(
            child: Row(children: [
              Crest(widget.offer.club),
              const SizedBox(width: 12),
              Expanded(child: Text('${widget.offer.club}\n${widget.offer.team}', style: const TextStyle(fontWeight: FontWeight.w700))),
            ]),
          ),
          Wrap(spacing: 8, children: [
            ChoiceChip(label: const Text('Gegner gesucht'), selected: _kind == 'opponent_needed', onSelected: (_) => setState(() => _kind = 'opponent_needed')),
            ChoiceChip(label: const Text('Spiel angeboten'), selected: _kind == 'match_offered', onSelected: (_) => setState(() => _kind = 'match_offered')),
          ]),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(_date == null ? 'Termin wählen' : germanDate(isoDate(_date!))),
          ),
          const SizedBox(height: 12),
          TextField(controller: _city, decoration: const InputDecoration(labelText: 'Spielort *', border: OutlineInputBorder())),
          const SizedBox(height: 12),
          PickerField(label: 'Bundesland *', value: _state, options: bundeslaender, onSelected: (v) => setState(() => _state = v)),
          const SizedBox(height: 12),
          TextField(controller: _notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Hinweise (optional)', border: OutlineInputBorder())),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Wird gespeichert ...' : 'Änderungen speichern')),
        ]),
      );
}

class _MineData {
  _MineData(this.offers, this.transfers);
  final List<Offer> offers;
  final List<Transfer> transfers;
}

class MineScreen extends StatefulWidget {
  const MineScreen({super.key});
  @override
  State<MineScreen> createState() => _MineScreenState();
}

class _MineScreenState extends State<MineScreen> {
  late Future<_MineData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_MineData> _load() async {
    final user = db.auth.currentUser;
    if (user == null) return _MineData(<Offer>[], <Transfer>[]);
    final memberships = await db.from('club_memberships').select('club_id').eq('user_id', user.id);
    final ids = [for (final m in (memberships as List)) '${m['club_id']}'];
    var offers = <Offer>[];
    if (ids.isNotEmpty) {
      final rows = await db.from('match_posts').select(offerColumns).inFilter('club_id', ids).order('match_date');
      offers = (rows as List).map((r) => Offer.fromMap(r as Map<String, dynamic>)).toList();
    }
    final trows = await db.from('transfer_posts').select(transferColumns).eq('created_by', user.id).order('created_at', ascending: false);
    final transfers = (trows as List).map((r) => Transfer.fromMap(r as Map<String, dynamic>)).toList();
    return _MineData(offers, transfers);
  }

  void _refresh() => setState(() => _future = _load());

  Future<void> _editOffer(Offer o) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EditPostScreen(offer: o)));
    if (ok == true && mounted) _refresh();
  }

  Future<void> _deleteOffer(Offer o) async {
    final ok = await confirmDeleteOffer(context, o);
    if (ok && mounted) _refresh();
  }

  Future<void> _editTransfer(Transfer t) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => CreateTransferScreen(existing: t)));
    if (ok == true && mounted) _refresh();
  }

  Future<void> _deleteTransfer(Transfer t) async {
    final ok = await confirmDeleteTransfer(context, t);
    if (ok && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Meine Einträge')),
        body: FutureBuilder<_MineData>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return const Padding(padding: EdgeInsets.all(16), child: InfoBox(title: 'Laden nicht möglich', body: 'Prüfe deine Internetverbindung.'));
            final data = snap.data!;
            return ListView(padding: const EdgeInsets.all(16), children: [
              const SectionTitle('Meine Spielgesuche'),
              if (data.offers.isEmpty) const InfoBox(title: 'Keine Spielgesuche', body: 'Du hast für deine Vereine noch kein Spiel veröffentlicht.'),
              for (final o in data.offers)
                AppCard(
                  accent: o.seeksOpponent ? AppColors.green : AppColors.blue,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.club, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    Text('${o.team} · ${o.date}', style: const TextStyle(color: AppColors.muted)),
                    Text('${o.city} · ${o.state} · ${o.kindLabel}'),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      TextButton.icon(onPressed: () => _editOffer(o), icon: const Icon(Icons.edit_outlined), label: const Text('Bearbeiten')),
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: const Color(0xFFE5534B)),
                        onPressed: () => _deleteOffer(o),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Löschen'),
                      ),
                    ]),
                  ]),
                ),
              const SectionTitle('Meine Transfer-Gesuche'),
              if (data.transfers.isEmpty) const InfoBox(title: 'Keine Transfer-Gesuche', body: 'Du hast im Transfermarkt noch nichts veröffentlicht.'),
              for (final t in data.transfers)
                AppCard(
                  accent: t.isClub ? AppColors.green : (t.isCoach ? AppColors.blue : AppColors.gold),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    Text('${t.position} · ${t.ageGroup} · ${t.city}', style: const TextStyle(color: AppColors.muted)),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      TextButton.icon(onPressed: () => _editTransfer(t), icon: const Icon(Icons.edit_outlined), label: const Text('Bearbeiten')),
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: const Color(0xFFE5534B)),
                        onPressed: () => _deleteTransfer(t),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Löschen'),
                      ),
                    ]),
                  ]),
                ),
            ]);
          },
        ),
      );
}

class EditClubScreen extends StatefulWidget {
  const EditClubScreen({super.key, required this.clubId});
  final String clubId;
  @override
  State<EditClubScreen> createState() => _EditClubScreenState();
}

class _EditClubScreenState extends State<EditClubScreen> {
  final _name = TextEditingController();
  final _association = TextEditingController();
  final _city = TextEditingController();
  final _postal = TextEditingController();
  final _website = TextEditingController();
  final _training = TextEditingController();
  String? _state;
  String _sport = 'Fußball';
  String _originalName = '';
  bool _public = true;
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
    _name.dispose();
    _association.dispose();
    _city.dispose();
    _postal.dispose();
    _website.dispose();
    _training.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      try {
        final t = await db.rpc('club_training_public', params: {'p_id': widget.clubId});
        _training.text = t is String ? t : '';
      } catch (_) {}
      final row = await db.from('clubs').select('id, name, association, federal_state, city, postal_code, website, sport, public_profile').eq('id', widget.clubId).single();
      _name.text = '${row['name']}';
      _association.text = row['association'] == null ? '' : '${row['association']}';
      _city.text = '${row['city']}';
      _postal.text = row['postal_code'] == null ? '' : '${row['postal_code']}';
      _website.text = row['website'] == null ? '' : '${row['website']}';
      _originalName = '${row['name']}';
      _state = '${row['federal_state']}';
      _sport = '${row['sport'] ?? 'Fußball'}';
      _public = row['public_profile'] != false;
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  bool get _renamed => _name.text.trim().toLowerCase() != _originalName.trim().toLowerCase();

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _city.text.trim().isEmpty || _state == null) {
      setState(() => _error = 'Bitte Vereinsname, Ort und Bundesland ausfüllen.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await db.rpc('update_club_details', params: {
        'target_club': widget.clubId,
        'new_name': _name.text.trim(),
        'new_association': _association.text.trim(),
        'new_federal_state': _state,
        'new_city': _city.text.trim(),
        'new_postal_code': _postal.text.trim(),
        'new_website': _website.text.trim(),
        'new_sport': _sport,
      });
      await db.rpc('set_club_public', params: {'p_club': widget.clubId, 'p_public': _public});
      await db.rpc('set_club_training', params: {'p_club': widget.clubId, 'p_info': _training.text.trim()});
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
        appBar: AppBar(title: const Text('Verein bearbeiten')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(16), children: [
                if (_renamed)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: InfoBox(title: 'Namensänderung', body: 'Du kannst den Namen deines Vereins jederzeit ändern. Wir kontrollieren Vereine im Nachhinein und können sie bei Verstößen sperren.'),
                  ),
                PickerField(label: 'Sportart *', value: _sport, options: sportList, onSelected: (v) => setState(() => _sport = v)),
                const SizedBox(height: 12),
                TextField(controller: _name, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Vereinsname *', border: OutlineInputBorder())),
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
                const SizedBox(height: 12),
                TextField(controller: _training, maxLines: 3, maxLength: 400, decoration: const InputDecoration(labelText: 'Trainingszeiten und Infos (optional, erscheint auf der Vereinsseite)', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Öffentliche Vereinsseite'),
                  subtitle: const Text('Name, Ort, Sportart und offene Gesuche erscheinen auf einer Seite im Internet, die Google finden kann. Kontaktdaten werden nie gezeigt.'),
                  value: _public,
                  onChanged: (v) => setState(() => _public = v),
                ),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
                const SizedBox(height: 16),
                FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Wird gespeichert ...' : 'Änderungen speichern')),
              ]),
      );
}

class TeamsManageScreen extends StatefulWidget {
  const TeamsManageScreen({super.key, required this.clubId, required this.clubName});
  final String clubId, clubName;
  @override
  State<TeamsManageScreen> createState() => _TeamsManageScreenState();
}

class _TeamsManageScreenState extends State<TeamsManageScreen> {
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

  Future<void> _addOrEdit({Map<String, dynamic>? team}) async {
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => TeamDialog(name: team == null ? '' : '${team['name']}', age: team == null ? '' : '${team['age_group']}'),
    );
    if (result == null) return;
    try {
      if (team == null) {
        await db.from('teams').insert({'club_id': widget.clubId, 'name': result[0], 'age_group': result[1]});
      } else {
        final rows = await db.from('teams').update({'name': result[0], 'age_group': result[1]}).eq('id', '${team['id']}').select('id');
        if ((rows as List).isEmpty) throw StateError('nichts geändert');
      }
      if (!mounted) return;
      setState(() => _future = _load());
    } catch (e) {
      if (mounted) _snack(context, friendlyError(e));
    }
  }

  Future<void> _delete(Map<String, dynamic> team) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mannschaft löschen?'),
        content: Text('${team['name']} wird gelöscht. Alle Spielgesuche dieser Mannschaft werden ebenfalls gelöscht.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Löschen')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final rows = await db.from('teams').delete().eq('id', '${team['id']}').select('id');
      if ((rows as List).isEmpty) throw StateError('nichts gelöscht');
      if (!mounted) return;
      setState(() => _future = _load());
    } catch (e) {
      if (mounted) _snack(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Mannschaften · ${widget.clubName}')),
        floatingActionButton: FloatingActionButton.extended(heroTag: null, onPressed: () => _addOrEdit(), icon: const Icon(Icons.add), label: const Text('Mannschaft')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return const Padding(padding: EdgeInsets.all(16), child: InfoBox(title: 'Laden nicht möglich', body: 'Prüfe deine Internetverbindung.'));
            final teams = snap.data ?? <Map<String, dynamic>>[];
            if (teams.isEmpty) {
              return const Padding(padding: EdgeInsets.all(16), child: InfoBox(title: 'Noch keine Mannschaft', body: 'Lege eine Mannschaft an, zum Beispiel Herren oder A-Junioren. Dann kannst du Spiele veröffentlichen.'));
            }
            return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 100), children: [
              for (final t in teams)
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.groups_outlined, color: accent(context)),
                    title: Text('${t['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${t['age_group']}'),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'edit') _addOrEdit(team: t);
                        if (v == 'delete') _delete(t);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                        PopupMenuItem(value: 'delete', child: Text('Löschen')),
                      ],
                    ),
                  ),
                ),
            ]);
          },
        ),
      );
}

class TeamDialog extends StatefulWidget {
  const TeamDialog({super.key, this.name = '', this.age = ''});
  final String name, age;
  @override
  State<TeamDialog> createState() => _TeamDialogState();
}

class _TeamDialogState extends State<TeamDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.name);
  late String? _age = widget.age.isEmpty ? null : widget.age;
  bool _showError = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.name.isEmpty ? 'Mannschaft anlegen' : 'Mannschaft bearbeiten'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: _name, decoration: InputDecoration(labelText: 'Name (z. B. Erste Herren)', errorText: _showError && _name.text.trim().isEmpty ? 'Pflichtfeld' : null)),
            const SizedBox(height: 14),
            PickerField(label: 'Altersklasse', value: _age, options: ageGroups, onSelected: (v) => setState(() => _age = v)),
            if (_showError && _age == null) const Padding(padding: EdgeInsets.only(top: 6), child: Text('Bitte Altersklasse wählen.', style: TextStyle(color: Color(0xFFE5534B), fontSize: 12))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(
            onPressed: () {
              if (_name.text.trim().isEmpty || _age == null) {
                setState(() => _showError = true);
                return;
              }
              Navigator.pop(context, <String>[_name.text.trim(), _age!]);
            },
            child: const Text('Speichern'),
          ),
        ],
      );
}
