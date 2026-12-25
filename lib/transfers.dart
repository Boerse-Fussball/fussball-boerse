import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'images.dart';
import 'messages.dart';
import 'models.dart';
import 'sports.dart';
import 'theme.dart';
import 'wechsel.dart';

String? _nullIfEmpty(String s) {
  final t = s.trim();
  return t.isEmpty ? null : t;
}

const coachRoles = <String>['Cheftrainer', 'Co-Trainer', 'Torwarttrainer', 'Athletiktrainer', 'Jugendtrainer', 'Betreuer'];

Future<bool> confirmDeleteTransfer(BuildContext context, Transfer t) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Gesuch löschen?'),
      content: Text('„${t.title}“ wird endgültig gelöscht.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Löschen')),
      ],
    ),
  );
  if (ok != true) return false;
  if (t.images.isNotEmpty) {
    try {
      await db.storage.from(transferImageBucket).remove(t.images);
    } catch (_) {}
  }
  try {
    final rows = await db.from('transfer_posts').delete().eq('id', t.id).select('id');
    if ((rows as List).isEmpty) throw StateError('nichts gelöscht');
    return true;
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    return false;
  }
}

class TransferTab extends StatefulWidget {
  const TransferTab({super.key});
  @override
  State<TransferTab> createState() => _TransferTabState();
}

class _TransferTabState extends State<TransferTab> {
  late Future<List<Transfer>> _future;
  StreamSubscription<AuthState>? _sub;
  String _kind = 'Alle';
  String _position = 'Alle';

  @override
  void initState() {
    super.initState();
    _future = _load();
    _sub = db.auth.onAuthStateChange.listen((_) {
      if (mounted) _reload();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<List<Transfer>> _load() async {
    if (db.auth.currentUser == null) return <Transfer>[];
    final rows = await db.from('transfer_posts').select(transferColumns).order('created_at', ascending: false);
    return (rows as List).map((r) => Transfer.fromMap(r as Map<String, dynamic>)).toList();
  }

  void _reload() => setState(() => _future = _load());

  List<String> _posOptions() => (_kind == 'Trainer suchen Verein' || _kind == 'Vereine suchen Trainer') ? coachRoles : positionsFor(sportNotifier.value);

  bool _matches(Transfer t) {
    final kindOk = _kind == 'Alle' || (_kind == 'Spieler suchen Verein' && t.isPlayer) || (_kind == 'Trainer suchen Verein' && t.isCoach) || (_kind == 'Vereine suchen Spieler' && t.isClub && !t.isClubCoach) || (_kind == 'Vereine suchen Trainer' && t.isClubCoach);
    final posOk = _position == 'Alle' || t.position == _position;
    return kindOk && posOk && sportMatches(t.sport);
  }

  Future<void> _create() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const CreateTransferScreen()));
    if (ok == true && mounted) {
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dein Gesuch ist veröffentlicht.')));
    }
  }

  Future<void> _edit(Transfer t) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => CreateTransferScreen(existing: t)));
    if (ok == true && mounted) {
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Änderungen gespeichert.')));
    }
  }

  Future<void> _delete(Transfer t) async {
    final ok = await confirmDeleteTransfer(context, t);
    if (ok && mounted) {
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gesuch gelöscht.')));
    }
  }

  Widget _hero() => const PitchHero(
        badge: 'TRANSFERMARKT',
        title: 'Spieler suchen Verein.\nTrainer suchen Verein.\nVereine suchen Spieler.',
        subtitle: 'Ohne Namen und ohne Telefonnummer. Du entscheidest selbst, wie du erreichbar bist.',
      );

  @override
  Widget build(BuildContext context) {
    final loggedIn = db.auth.currentUser != null;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: loggedIn ? FloatingActionButton.extended(heroTag: null, onPressed: _create, icon: const Icon(Icons.add), label: const Text('Gesuch erstellen')) : null,
      body: loggedIn
          ? ValueListenableBuilder<String>(valueListenable: sportNotifier, builder: (_, __, ___) => _list())
          : ListView(padding: const EdgeInsets.all(16), children: [
              _hero(),
              const SizedBox(height: 16),
              const InfoBox(title: 'Anmeldung nötig', body: 'Der Transfermarkt ist nur für angemeldete Nutzer sichtbar, damit Spielerangaben geschützt bleiben. Melde dich im Bereich Profil an.'),
            ]),
    );
  }

  Widget _list() => RefreshIndicator(
        onRefresh: () async {
          _reload();
          try {
            await _future;
          } catch (_) {}
        },
        child: FutureBuilder<List<Transfer>>(
          future: _future,
          builder: (context, snap) {
            if (_position != 'Alle' && !_posOptions().contains(_position)) _position = 'Alle';
            final children = <Widget>[
              _hero(),
              const SizedBox(height: 16),
              AppCard(
                accent: AppColors.gold,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WechselRatgeberScreen())),
                child: const Row(children: [
                  Icon(Icons.swap_horiz, size: 30),
                  SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Vereinswechsel-Ratgeber', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    SizedBox(height: 2),
                    Text('Fristen, Ablauf und Briefvorlagen für Ab- und Anmeldung', style: TextStyle(fontSize: 13, color: AppColors.muted)),
                  ])),
                  Icon(Icons.chevron_right),
                ]),
              ),
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final k in ['Alle', 'Spieler suchen Verein', 'Trainer suchen Verein', 'Vereine suchen Spieler', 'Vereine suchen Trainer']) ChoiceChip(label: Text(k), selected: _kind == k, onSelected: (_) => setState(() {
                          _kind = k;
                          _position = 'Alle';
                        })),
                  ]),
                  if (true) ...[
                    const SizedBox(height: 6),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      for (final p in ['Alle', ..._posOptions()]) ChoiceChip(label: Text(p), selected: _position == p, onSelected: (_) => setState(() => _position = p)),
                    ]),
                  ],
                ]),
              ),
            ];
            if (snap.connectionState != ConnectionState.done) {
              children.add(const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())));
            } else if (snap.hasError) {
              children.add(const InfoBox(title: 'Laden nicht möglich', body: 'Prüfe deine Internetverbindung und ziehe die Liste zum Aktualisieren nach unten.'));
            } else {
              final all = snap.data ?? <Transfer>[];
              final items = all.where(_matches).toList();
              children.add(SectionTitle('Aktuelle Gesuche', trailing: '${items.length} ${items.length == 1 ? 'Eintrag' : 'Einträge'}'));
              if (items.isEmpty) {
                children.add(InfoBox(title: all.isEmpty ? 'Noch keine Gesuche' : 'Nichts gefunden', body: all.isEmpty ? 'Sei der Erste und erstelle ein Gesuch.' : 'Ändere die Filter.'));
              } else {
                children.addAll(items.map(_card));
              }
            }
            return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 110), children: children);
          },
        ),
      );

  Widget _avatar(Transfer t, {double size = 46}) => t.isClub
      ? Crest(t.clubName ?? 'Verein', size: size)
      : Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: t.isCoach ? const Color(0xFFDCE8FA) : const Color(0xFFFFF1CC)),
          child: Icon(t.isCoach ? Icons.sports : Icons.person_search, color: t.isCoach ? AppColors.blue : const Color(0xFFC98A00), size: size * 0.5),
        );

  Widget _card(Transfer t) {
    final expired = (t.daysLeft ?? 1) < 0;
    return AppCard(
      accent: t.isClub ? AppColors.green : (t.isCoach ? AppColors.blue : AppColors.gold),
      onTap: () => _open(t),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _avatar(t),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 2),
              Text('${t.position} · ${t.ageGroup}', style: const TextStyle(color: AppColors.muted, fontSize: 13.5)),
            ]),
          ),
          TagChip(t.isPlayer ? 'SPIELER' : (t.isCoach ? 'TRAINER' : 'VEREIN'), color: t.isPlayer ? const Color(0xFFC98A00) : (t.isCoach ? AppColors.blue : AppColors.green)),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          InfoPill(sportIcon(t.sport), t.sport),
          InfoPill(Icons.location_on_outlined, '${t.city} · ${t.state}'),
          if (t.level != null && t.level!.isNotEmpty) InfoPill(Icons.emoji_events_outlined, t.level!),
          if (t.images.isNotEmpty) const InfoPill(Icons.photo_library_outlined, 'Werdegang als Bild'),
        ]),
        if (t.description != null && t.description!.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(t.description!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.35)),
        ],
        if (expired) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Abgelaufen', style: TextStyle(color: Color(0xFFE5534B), fontWeight: FontWeight.w700, fontSize: 12.5))),
      ]),
    );
  }

  void _open(Transfer t) {
    final mine = t.createdBy == db.auth.currentUser?.id;
    final days = t.daysLeft;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark(context) ? AppColors.panel : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _avatar(t, size: 52),
              const SizedBox(width: 14),
              Expanded(child: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19))),
            ]),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              TagChip(t.sport, color: AppColors.blue),
              TagChip(t.position, color: AppColors.green),
              TagChip(t.ageGroup, color: AppColors.blue),
              if (t.level != null && t.level!.isNotEmpty) TagChip(t.level!, color: const Color(0xFFC98A00)),
            ]),
            const SizedBox(height: 12),
            InfoPill(Icons.location_on_outlined, '${t.city} · ${t.state}'),
            if (t.description != null && t.description!.isNotEmpty) ...[const SizedBox(height: 14), Text(t.description!, style: const TextStyle(height: 1.4))],
            if (t.images.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Werdegang', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              FutureBuilder<Map<String, String>>(
                future: signedUrlsFor(transferImageBucket, t.images),
                builder: (context, snap) => snap.connectionState != ConnectionState.done ? const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())) : ImageStrip(paths: t.images, urls: snap.data ?? const <String, String>{}),
              ),
            ],
            const SizedBox(height: 14),
            if (t.contact != null && t.contact!.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: fieldColor(context), borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Kontakt (freiwillig angegeben)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.muted)),
                  const SizedBox(height: 4),
                  SelectableText(t.contact!, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                ]),
              )
            else
              const Text('Keine Kontaktangabe hinterlegt.', style: TextStyle(color: AppColors.muted)),
            if (days != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(days < 0 ? 'Abgelaufen' : 'Noch $days Tage sichtbar', style: const TextStyle(color: AppColors.muted, fontSize: 12.5))),
            const SizedBox(height: 18),
            if (mine)
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _edit(t);
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Bearbeiten'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFE5534B)),
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _delete(t);
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Löschen'),
                  ),
                ),
              ])
            else
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  reportContent(context, 'transfer', t.id);
                },
                icon: const Icon(Icons.flag_outlined),
                label: const Text('Melden'),
              ),
          ]),
        ),
      ),
    );
  }
}

class CreateTransferScreen extends StatefulWidget {
  const CreateTransferScreen({super.key, this.existing});
  final Transfer? existing;
  @override
  State<CreateTransferScreen> createState() => _CreateTransferScreenState();
}

class _CreateTransferScreenState extends State<CreateTransferScreen> {
  late Future<List<Map<String, String>>> _clubsFuture;
  List<Map<String, String>> _clubs = <Map<String, String>>[];
  late bool _isPlayer = widget.existing == null ? true : !widget.existing!.isClub;
  late bool _coach = widget.existing?.isCoach ?? false;
  late bool _clubCoach = widget.existing?.isClubCoach ?? false;
  bool get _roleMode => _isPlayer ? _coach : _clubCoach;
  String? _clubLabel;
  late String? _position = widget.existing?.position;
  late String _sport = widget.existing?.sport ?? defaultSport();
  late String? _ageGroup = widget.existing?.ageGroup;
  late String? _state = widget.existing?.state;
  late final TextEditingController _level = TextEditingController(text: widget.existing?.level ?? '');
  late final TextEditingController _city = TextEditingController(text: widget.existing?.city ?? '');
  late final TextEditingController _desc = TextEditingController(text: widget.existing?.description ?? '');
  late final TextEditingController _contact = TextEditingController(text: widget.existing?.contact ?? '');
  late bool _consent = widget.existing != null;
  late final ImageEditController _imgs = ImageEditController(transferImageBucket, widget.existing?.images ?? const <String>[]);
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null && widget.existing!.images.isNotEmpty) _imgs.loadUrls();
    _clubsFuture = _loadClubs().then((c) {
      _clubs = c;
      return c;
    });
  }

  @override
  void dispose() {
    _imgs.dispose();
    _level.dispose();
    _city.dispose();
    _desc.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<List<Map<String, String>>> _loadClubs() async {
    final user = db.auth.currentUser;
    if (user == null) return <Map<String, String>>[];
    final rows = await db.from('club_memberships').select('club_id, clubs(name, status, sport)').eq('user_id', user.id);
    final result = <Map<String, String>>[];
    for (final m in (rows as List)) {
      final c = m['clubs'];
      if (c is Map && c['status'] == 'approved') result.add({'id': '${m['club_id']}', 'name': '${c['name']}', 'sport': '${c['sport'] ?? 'Fußball'}'});
    }
    return result;
  }

  String get _effSport {
    if (_isPlayer) return _sport;
    if (widget.existing != null) return widget.existing!.sport;
    if (_clubs.length == 1) return _clubs.first['sport'] ?? _sport;
    final m = _clubs.where((c) => c['name'] == _clubLabel);
    return m.isEmpty ? _sport : (m.first['sport'] ?? _sport);
  }

  Future<void> _submit() async {
    final user = db.auth.currentUser;
    if (user == null) return;
    String? clubId;
    if (!_isPlayer) {
      if (widget.existing != null) {
        clubId = widget.existing!.clubId;
      } else if (_clubs.length == 1) {
        clubId = _clubs.first['id'];
      } else {
        final match = _clubs.where((c) => c['name'] == _clubLabel);
        clubId = match.isEmpty ? null : match.first['id'];
      }
    }
    if (_position == null || _ageGroup == null || _state == null || _city.text.trim().isEmpty || (!_isPlayer && clubId == null)) {
      setState(() => _error = 'Bitte alle Pflichtfelder ausfüllen${_isPlayer ? '' : ' und einen Verein wählen'}.');
      return;
    }
    if (!_consent) {
      setState(() => _error = 'Bitte bestätige die Hinweise unten.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final data = <String, dynamic>{
      'playing_position': _position,
      'age_group': _ageGroup,
      'level': _nullIfEmpty(_level.text),
      'federal_state': _state,
      'city': _city.text.trim(),
      'description': _nullIfEmpty(_desc.text),
      'contact_info': _nullIfEmpty(_contact.text),
      'consent_confirmed': true,
      'sport': _effSport,
    };
    try {
      String postId;
      if (widget.existing == null) {
        final row = await db.from('transfer_posts').insert({
          ...data,
          'kind': _isPlayer ? (_coach ? 'coach_seeks_club' : 'player_seeks_club') : (_clubCoach ? 'club_seeks_coach' : 'club_seeks_player'),
          'club_id': _isPlayer ? null : clubId,
          'created_by': user.id,
        }).select('id').single();
        postId = '${row['id']}';
      } else {
        final rows = await db.from('transfer_posts').update(data).eq('id', widget.existing!.id).select('id');
        if ((rows as List).isEmpty) throw StateError('nichts geändert');
        postId = widget.existing!.id;
      }
      var imageProblem = false;
      if (_isPlayer && _imgs.changed) {
        imageProblem = !await _imgs.commit(postId, (all) async {
          await db.from('transfer_posts').update({'image_paths': all}).eq('id', postId);
        });
      }
      if (!mounted) return;
      if (imageProblem) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dein Gesuch ist gespeichert, aber nicht alle Bilder konnten hochgeladen werden. Über Bearbeiten kannst du sie erneut hinzufügen.')));
      }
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
        appBar: AppBar(title: Text(widget.existing == null ? 'Gesuch erstellen' : 'Gesuch bearbeiten')),
        body: FutureBuilder<List<Map<String, String>>>(
          future: _clubsFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            final posOptions = _roleMode ? coachRoles : positionsFor(_effSport);
            if (_position != null && !posOptions.contains(_position)) _position = null;
            return ListView(padding: const EdgeInsets.all(16), children: [
              if (widget.existing == null) ...[
                Wrap(spacing: 8, runSpacing: 4, children: [
                  ChoiceChip(
                      label: const Text('Ich suche einen Verein (Spieler)'),
                      selected: _isPlayer && !_coach,
                      onSelected: (_) => setState(() {
                            _isPlayer = true;
                            _coach = false;
                          })),
                  ChoiceChip(
                      label: const Text('Ich suche einen Verein (Trainer)'),
                      selected: _isPlayer && _coach,
                      onSelected: (_) => setState(() {
                            _isPlayer = true;
                            _coach = true;
                          })),
                  if (_clubs.isNotEmpty) ChoiceChip(label: const Text('Wir suchen einen Spieler'), selected: !_isPlayer && !_clubCoach, onSelected: (_) => setState(() {
                        _isPlayer = false;
                        _clubCoach = false;
                      })),
                  if (_clubs.isNotEmpty) ChoiceChip(label: const Text('Wir suchen einen Trainer'), selected: !_isPlayer && _clubCoach, onSelected: (_) => setState(() {
                        _isPlayer = false;
                        _clubCoach = true;
                      })),
                ]),
                const SizedBox(height: 14),
              ],
              if (widget.existing == null && _clubs.isEmpty)
                const Padding(padding: EdgeInsets.only(bottom: 14), child: InfoBox(title: 'Du suchst einen Verein', body: 'Als Verein Spieler zu suchen geht, sobald du einen aktiven Verein angelegt hast.')),
              if (!_isPlayer && widget.existing == null && _clubs.length > 1) ...[
                PickerField(label: 'Verein', value: _clubLabel, options: _clubs.map((c) => c['name']!).toList(), onSelected: (v) => setState(() => _clubLabel = v)),
                const SizedBox(height: 12),
              ],
              if (_isPlayer) ...[
                PickerField(label: 'Sportart *', value: _sport, options: sportList, onSelected: (v) => setState(() => _sport = v)),
                const SizedBox(height: 12),
              ] else
                Padding(padding: const EdgeInsets.only(bottom: 12), child: InfoPill(sportIcon(_effSport), 'Sportart: $_effSport (vom Verein)')),
              PickerField(label: _roleMode ? 'Rolle *' : 'Position *', value: _position, options: posOptions, onSelected: (v) => setState(() => _position = v)),
              const SizedBox(height: 12),
              PickerField(label: _roleMode ? (_isPlayer ? 'Altersgruppe, die du trainieren möchtest *' : 'Altersgruppe der Mannschaft *') : 'Altersgruppe *', value: _ageGroup, options: ageGroups, onSelected: (v) => setState(() => _ageGroup = v)),
              const SizedBox(height: 12),
              TextField(controller: _level, decoration: InputDecoration(labelText: _roleMode ? (_isPlayer ? 'Trainerlizenz oder Erfahrung (optional)' : 'Gewünschte Lizenz oder Erfahrung (optional)') : 'Spielklasse oder Niveau (optional)', hintText: _roleMode ? 'z. B. C-Lizenz, 5 Jahre Jugendtrainer' : 'z. B. Kreisliga', border: const OutlineInputBorder())),
              const SizedBox(height: 12),
              PickerField(label: 'Bundesland *', value: _state, options: bundeslaender, onSelected: (v) => setState(() => _state = v)),
              const SizedBox(height: 12),
              TextField(controller: _city, decoration: const InputDecoration(labelText: 'Ort *', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: _desc, maxLines: 4, maxLength: 600, decoration: const InputDecoration(labelText: 'Beschreibung (optional)', border: OutlineInputBorder())),
              const SizedBox(height: 4),
              TextField(
                controller: _contact,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Kontakt (freiwillig)',
                  hintText: 'E-Mail oder Telefon',
                  helperText: 'Nur für angemeldete Nutzer sichtbar. Gib nur an, was du teilen möchtest.',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_isPlayer)
                ImageEditor(
                  controller: _imgs,
                  title: _coach ? 'Werdegang oder Lizenzen als Bild (optional)' : 'Werdegang als Bild (optional)',
                  hint: 'Lade ein Foto oder einen Screenshot deines Werdegangs hoch, zum Beispiel Stationen, Vereine und Erfolge. Bis zu 4 Bilder (JPG, PNG oder WebP, je höchstens 5 MB). Sie sind nur für angemeldete Nutzer sichtbar. Dein Gesuch ist sonst ohne Namen. Entferne deshalb Name, Telefonnummer und Adresse aus dem Bild, wenn du anonym bleiben möchtest.',
                ),
              CheckboxListTile(
                value: _consent,
                onChanged: (v) => setState(() => _consent = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text(_isPlayer
                    ? 'Ich bin mindestens 18 Jahre alt oder handle mit Einwilligung der Erziehungsberechtigten. Mein Gesuch (auch hochgeladene Bilder) darf für angemeldete Nutzer 90 Tage sichtbar sein.'
                    : 'Ich bin berechtigt, für den Verein zu handeln. Das Gesuch darf für angemeldete Nutzer 90 Tage sichtbar sein.'),
              ),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
              const SizedBox(height: 14),
              FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Wird gespeichert ...' : (widget.existing == null ? 'Veröffentlichen' : 'Änderungen speichern'))),
            ]);
          },
        ),
      );
}
