import 'package:flutter/material.dart';

import 'config.dart';
import 'geo.dart';
import 'messages.dart';
import 'models.dart';
import 'theme.dart';

const pitchSurfaces = ['Kunstrasen', 'Naturrasen', 'Hartplatz', 'Halle', 'Sonstiges'];
const pitchSizes = ['Großfeld', 'Halbfeld', 'Kleinfeld'];
const pitchColumns =
    'id, club_id, created_by, title, surface, pitch_size, price_per_hour, federal_state, city, postal_code, available_times, floodlight, changing_rooms, description, contact_info, status, expires_at, clubs(name, postal_code)';

String euro(num v) => '${v.toStringAsFixed(2).replaceAll('.', ',')} €';

String? _nullIfEmpty(String s) {
  final t = s.trim();
  return t.isEmpty ? null : t;
}

class Pitch {
  Pitch.fromMap(Map<String, dynamic> m)
      : id = '${m['id']}',
        clubId = '${m['club_id']}',
        title = '${m['title']}',
        surface = '${m['surface']}',
        size = m['pitch_size'] as String?,
        price = double.tryParse('${m['price_per_hour']}') ?? 0,
        state = '${m['federal_state']}',
        city = '${m['city']}',
        plz = _plzOf(m),
        ownPlz = m['postal_code'] as String?,
        times = m['available_times'] as String?,
        floodlight = m['floodlight'] == true,
        rooms = m['changing_rooms'] == true,
        description = m['description'] as String?,
        contact = m['contact_info'] as String?,
        clubName = m['clubs'] is Map ? '${(m['clubs'] as Map)['name']}' : 'Verein',
        expiresAt = DateTime.tryParse('${m['expires_at']}')?.toLocal();

  static String _plzOf(Map<String, dynamic> m) {
    final own = '${m['postal_code'] ?? ''}'.trim();
    if (own.isNotEmpty) return own;
    final c = m['clubs'];
    return c is Map ? '${c['postal_code'] ?? ''}'.trim() : '';
  }

  final String id, clubId, title, surface, state, city, plz, clubName;
  final String? size, ownPlz, times, description, contact;
  final double price;
  final bool floodlight, rooms;
  final DateTime? expiresAt;

  String get priceText => price == 0 ? 'kostenlos' : '${euro(price)} / Std.';
  int? get daysLeft => expiresAt?.difference(DateTime.now()).inDays;
}

Future<bool> confirmDeletePitch(BuildContext context, Pitch p) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Platzangebot löschen?'),
      content: Text('„${p.title}“ wird endgültig gelöscht.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Löschen')),
      ],
    ),
  );
  if (ok != true) return false;
  try {
    final rows = await db.from('pitch_offers').delete().eq('id', p.id).select('id');
    if ((rows as List).isEmpty) throw StateError('nichts gelöscht');
    return true;
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    return false;
  }
}

class PitchMarketScreen extends StatefulWidget {
  const PitchMarketScreen({super.key});
  @override
  State<PitchMarketScreen> createState() => _PitchMarketScreenState();
}

class _PitchData {
  _PitchData(this.pitches, this.myClubs);
  final List<Pitch> pitches;
  final Set<String> myClubs;
}

class _PitchMarketScreenState extends State<PitchMarketScreen> {
  late Future<_PitchData> _future;
  String _surface = 'Alle';
  String _state = 'Alle Bundesländer';
  String _sort = 'Neueste';

  @override
  void initState() {
    super.initState();
    _future = _load();
    Geo.init().then((_) {
      if (mounted) setState(() {});
    }).catchError((_) {});
  }

  Future<_PitchData> _load() async {
    final user = db.auth.currentUser;
    if (user == null) return _PitchData(<Pitch>[], <String>{});
    final rows = await db.from('pitch_offers').select(pitchColumns).order('created_at', ascending: false);
    final mem = await db.from('club_memberships').select('club_id').eq('user_id', user.id);
    return _PitchData(
      (rows as List).map((r) => Pitch.fromMap(r as Map<String, dynamic>)).where((p) => (p.daysLeft ?? 1) >= 0).toList(),
      {for (final r in (mem as List)) '${r['club_id']}'},
    );
  }

  void _reload() => setState(() => _future = _load());

  bool _matches(Pitch p) {
    final surfaceOk = _surface == 'Alle' || p.surface == _surface;
    final stateOk = _state == 'Alle Bundesländer' || p.state == _state;
    var radiusOk = true;
    if (Geo.radiusKm != null && Geo.myPlz != null) {
      final d = Geo.distanceKm(Geo.myPlz, p.plz);
      radiusOk = d != null && d <= Geo.radiusKm!;
    }
    return surfaceOk && stateOk && radiusOk;
  }

  List<Pitch> _sorted(List<Pitch> items) {
    final list = [...items];
    if (_sort == 'Günstigste') {
      list.sort((a, b) => a.price.compareTo(b.price));
    } else if (_sort == 'Nächste' && Geo.myPlz != null) {
      list.sort((a, b) => (Geo.distanceKm(Geo.myPlz, a.plz) ?? 99999).compareTo(Geo.distanceKm(Geo.myPlz, b.plz) ?? 99999));
    }
    return list;
  }

  Future<void> _pickState() async {
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Bundesland'),
        children: [for (final s in ['Alle Bundesländer', ...bundeslaender]) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, s), child: Text(s))],
      ),
    );
    if (result != null) setState(() => _state = result);
  }

  Future<void> _pickLocation() async {
    final changed = await showLocationDialog(context);
    if (changed && mounted) setState(() {});
  }

  Future<void> _create() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const CreatePitchScreen()));
    if (ok == true && mounted) {
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dein Platz ist veröffentlicht.')));
    }
  }

  Future<void> _edit(Pitch p) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => CreatePitchScreen(existing: p)));
    if (ok == true && mounted) {
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Änderungen gespeichert.')));
    }
  }

  Future<void> _delete(Pitch p) async {
    final ok = await confirmDeletePitch(context, p);
    if (ok && mounted) {
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Platzangebot gelöscht.')));
    }
  }

  Widget _hero() => const PitchHero(
        badge: 'PLATZBÖRSE',
        title: 'Kunstrasen im Winter finden oder anbieten.',
        subtitle: 'Vereine bieten ihren Platz zum Stundenpreis an. Den Kontakt stellst du direkt über den Chat her.',
      );

  @override
  Widget build(BuildContext context) {
    final loggedIn = db.auth.currentUser != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Platzbörse')),
      floatingActionButton: loggedIn ? FloatingActionButton.extended(heroTag: null, onPressed: _create, icon: const Icon(Icons.add), label: const Text('Platz anbieten')) : null,
      body: loggedIn
          ? _list()
          : ListView(padding: const EdgeInsets.all(16), children: [
              _hero(),
              const SizedBox(height: 16),
              const InfoBox(title: 'Anmeldung nötig', body: 'Die Platzbörse ist nur für angemeldete Nutzer sichtbar. Melde dich im Bereich Profil an.'),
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
        child: FutureBuilder<_PitchData>(
          future: _future,
          builder: (context, snap) {
            final children = <Widget>[
              _hero(),
              const SizedBox(height: 16),
              AppCard(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final k in ['Alle', ...pitchSurfaces]) ChoiceChip(label: Text(k), selected: _surface == k, onSelected: (_) => setState(() => _surface = k)),
                  ]),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    ActionChip(avatar: const Icon(Icons.map_outlined, size: 18), label: Text(_state), onPressed: _pickState),
                    ActionChip(
                      avatar: const Icon(Icons.my_location, size: 18),
                      label: Text(Geo.myPlz == null ? 'Standort (PLZ) festlegen' : 'PLZ ${Geo.myPlz} · ${Geo.radiusKm == null ? 'ohne Umkreis' : '${Geo.radiusKm!.round()} km'}'),
                      onPressed: _pickLocation,
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final k in ['Neueste', 'Günstigste', 'Nächste'])
                      ChoiceChip(
                        avatar: Icon(k == 'Günstigste' ? Icons.euro : (k == 'Nächste' ? Icons.near_me_outlined : Icons.schedule), size: 16),
                        label: Text(k),
                        selected: _sort == k,
                        onSelected: (_) {
                          if (k == 'Nächste' && Geo.myPlz == null) {
                            _pickLocation();
                          }
                          setState(() => _sort = k);
                        },
                      ),
                  ]),
                ]),
              ),
            ];
            if (snap.connectionState != ConnectionState.done) {
              children.add(const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())));
            } else if (snap.hasError) {
              children.add(const InfoBox(title: 'Laden nicht möglich', body: 'Prüfe deine Internetverbindung und ziehe die Liste zum Aktualisieren nach unten.'));
            } else {
              final data = snap.data!;
              final items = _sorted(data.pitches.where(_matches).toList());
              children.add(SectionTitle('Plätze zur Miete', trailing: '${items.length} ${items.length == 1 ? 'Angebot' : 'Angebote'}'));
              if (items.isEmpty) {
                children.add(InfoBox(
                  title: data.pitches.isEmpty ? 'Noch keine Plätze' : 'Nichts gefunden',
                  body: data.pitches.isEmpty ? 'Sei der Erste und biete deinen Platz an. Dafür brauchst du einen aktiven Verein.' : 'Ändere Filter, Bundesland oder Umkreis.',
                ));
              } else {
                children.addAll(items.map((p) => _card(p, data.myClubs)));
              }
            }
            return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 110), children: children);
          },
        ),
      );

  Widget _pills(Pitch p) {
    final d = Geo.distanceKm(Geo.myPlz, p.plz);
    return Wrap(spacing: 8, runSpacing: 8, children: [
      InfoPill(Icons.location_on_outlined, '${p.city} · ${p.state}'),
      InfoPill(Icons.grass, p.surface),
      if (p.size != null) InfoPill(Icons.square_foot, p.size!),
      if (p.floodlight) const InfoPill(Icons.lightbulb_outline, 'Flutlicht'),
      if (p.rooms) const InfoPill(Icons.meeting_room_outlined, 'Kabinen'),
      if (d != null) InfoPill(Icons.near_me_outlined, 'ca. ${d.round()} km entfernt'),
    ]);
  }

  Widget _card(Pitch p, Set<String> myClubs) => AppCard(
        accent: accent(context),
        onTap: () => _open(p, myClubs.contains(p.clubId)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Crest(p.clubName, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 2),
                Text(p.clubName, style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(p.price == 0 ? 'kostenlos' : euro(p.price), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: accent(context))),
              if (p.price != 0) Text('pro Stunde', style: TextStyle(color: AppColors.muted, fontSize: 12)),
            ]),
          ]),
          const SizedBox(height: 12),
          _pills(p),
          if (p.times != null && p.times!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(p.times!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.35)),
          ],
        ]),
      );

  void _open(Pitch p, bool mine) {
    final days = p.daysLeft;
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
              Crest(p.clubName, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
                  Text(p.clubName, style: TextStyle(color: AppColors.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            Text(p.priceText, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: accent(context))),
            const SizedBox(height: 12),
            _pills(p),
            if (p.times != null && p.times!.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text('Verfügbar', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              const SizedBox(height: 2),
              Text(p.times!, style: const TextStyle(height: 1.4)),
            ],
            if (p.description != null && p.description!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(p.description!, style: const TextStyle(height: 1.4)),
            ],
            const SizedBox(height: 14),
            if (p.contact != null && p.contact!.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: fieldColor(context), borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Kontakt (freiwillig angegeben)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.muted)),
                  const SizedBox(height: 4),
                  SelectableText(p.contact!, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                ]),
              ),
            const SizedBox(height: 10),
            Text('Die Fußball-Börse vermittelt nur den Kontakt. Preis, Vertrag und Bezahlung vereinbart ihr direkt zwischen den Vereinen.', style: TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.35)),
            if (days != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Noch $days Tage sichtbar', style: TextStyle(color: AppColors.muted, fontSize: 12.5))),
            const SizedBox(height: 18),
            if (mine)
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _edit(p);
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
                      _delete(p);
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Löschen'),
                  ),
                ),
              ])
            else ...[
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  startConversation(context, otherClubId: p.clubId, otherClubName: p.clubName, pitchId: p.id);
                },
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Nachricht an den Verein'),
              ),
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  reportContent(context, 'pitch', p.id);
                },
                icon: const Icon(Icons.flag_outlined),
                label: const Text('Melden'),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

class CreatePitchScreen extends StatefulWidget {
  const CreatePitchScreen({super.key, this.existing});
  final Pitch? existing;
  @override
  State<CreatePitchScreen> createState() => _CreatePitchScreenState();
}

class _CreatePitchScreenState extends State<CreatePitchScreen> {
  late Future<void> _loadFuture;
  final List<Map<String, String>> _clubs = [];
  String? _clubLabel;
  late String _surface = widget.existing?.surface ?? 'Kunstrasen';
  late String? _size = widget.existing?.size;
  late String? _state = widget.existing?.state;
  late final TextEditingController _title = TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _price = TextEditingController(text: widget.existing == null ? '' : widget.existing!.price.toStringAsFixed(2).replaceAll('.', ','));
  late final TextEditingController _city = TextEditingController(text: widget.existing?.city ?? '');
  late final TextEditingController _plz = TextEditingController(text: widget.existing?.ownPlz ?? '');
  late final TextEditingController _times = TextEditingController(text: widget.existing?.times ?? '');
  late final TextEditingController _desc = TextEditingController(text: widget.existing?.description ?? '');
  late final TextEditingController _contact = TextEditingController(text: widget.existing?.contact ?? '');
  late bool _floodlight = widget.existing?.floodlight ?? false;
  late bool _rooms = widget.existing?.rooms ?? false;
  late bool _consent = widget.existing != null;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadFuture = _loadClubs();
  }

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _city.dispose();
    _plz.dispose();
    _times.dispose();
    _desc.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _loadClubs() async {
    final user = db.auth.currentUser;
    if (user == null) return;
    final rows = await db.from('club_memberships').select('club_id, clubs(name, status, city, federal_state, postal_code)').eq('user_id', user.id);
    for (final m in (rows as List)) {
      final c = m['clubs'];
      if (c is Map && c['status'] == 'approved') {
        _clubs.add({
          'id': '${m['club_id']}',
          'name': '${c['name']}',
          'city': '${c['city'] ?? ''}',
          'state': '${c['federal_state'] ?? ''}',
          'plz': '${c['postal_code'] ?? ''}',
        });
      }
    }
    if (widget.existing == null && _clubs.length == 1) _prefill(_clubs.first);
  }

  void _prefill(Map<String, String> c) {
    if (_city.text.trim().isEmpty) _city.text = c['city'] ?? '';
    if (_plz.text.trim().isEmpty && (c['plz'] ?? '').isNotEmpty) _plz.text = c['plz']!;
    if (_state == null && (c['state'] ?? '').isNotEmpty) _state = c['state'];
  }

  Future<void> _submit() async {
    final user = db.auth.currentUser;
    if (user == null) return;
    String? clubId;
    if (widget.existing != null) {
      clubId = widget.existing!.clubId;
    } else if (_clubs.length == 1) {
      clubId = _clubs.first['id'];
    } else {
      final match = _clubs.where((c) => c['name'] == _clubLabel);
      clubId = match.isEmpty ? null : match.first['id'];
    }
    final price = double.tryParse(_price.text.trim().replaceAll(',', '.'));
    if (clubId == null || _title.text.trim().length < 2 || _state == null || _city.text.trim().isEmpty || price == null) {
      setState(() => _error = 'Bitte Verein, Bezeichnung, Preis, Bundesland und Ort ausfüllen.');
      return;
    }
    if (price < 0 || price > 2000) {
      setState(() => _error = 'Der Stundenpreis muss zwischen 0 und 2000 Euro liegen.');
      return;
    }
    final plz = _plz.text.trim();
    if (plz.isNotEmpty && !RegExp(r'^[0-9]{5}$').hasMatch(plz)) {
      setState(() => _error = 'Die Postleitzahl muss aus 5 Ziffern bestehen.');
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
      'title': _title.text.trim(),
      'surface': _surface,
      'pitch_size': _size,
      'price_per_hour': price,
      'federal_state': _state,
      'city': _city.text.trim(),
      'postal_code': plz.isEmpty ? null : plz,
      'available_times': _nullIfEmpty(_times.text),
      'floodlight': _floodlight,
      'changing_rooms': _rooms,
      'description': _nullIfEmpty(_desc.text),
      'contact_info': _nullIfEmpty(_contact.text),
    };
    try {
      if (widget.existing == null) {
        await db.from('pitch_offers').insert({...data, 'club_id': clubId, 'created_by': user.id});
      } else {
        final rows = await db.from('pitch_offers').update({...data, 'expires_at': DateTime.now().add(const Duration(days: 120)).toUtc().toIso8601String()}).eq('id', widget.existing!.id).select('id');
        if ((rows as List).isEmpty) throw StateError('nichts geändert');
      }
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
        appBar: AppBar(title: Text(widget.existing == null ? 'Platz anbieten' : 'Platzangebot bearbeiten')),
        body: FutureBuilder<void>(
          future: _loadFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (widget.existing == null && _clubs.isEmpty) {
              return ListView(padding: const EdgeInsets.all(16), children: const [
                InfoBox(title: 'Aktiver Verein nötig', body: 'Um einen Platz anzubieten, lege zuerst im Bereich Verein deinen Verein an. Er ist sofort aktiv.'),
              ]);
            }
            return ListView(padding: const EdgeInsets.all(16), children: [
              if (widget.existing == null && _clubs.length > 1) ...[
                PickerField(
                  label: 'Verein *',
                  value: _clubLabel,
                  options: _clubs.map((c) => c['name']!).toList(),
                  onSelected: (v) => setState(() {
                    _clubLabel = v;
                    _prefill(_clubs.firstWhere((c) => c['name'] == v));
                  }),
                ),
                const SizedBox(height: 12),
              ],
              TextField(controller: _title, maxLength: 80, decoration: const InputDecoration(labelText: 'Bezeichnung *', hintText: 'z. B. Kunstrasenplatz am Sportpark', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              PickerField(label: 'Untergrund *', value: _surface, options: pitchSurfaces, onSelected: (v) => setState(() => _surface = v)),
              const SizedBox(height: 12),
              PickerField(
                label: 'Spielfeldgröße (optional)',
                value: _size ?? 'Keine Angabe',
                options: ['Keine Angabe', ...pitchSizes],
                onSelected: (v) => setState(() => _size = v == 'Keine Angabe' ? null : v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Preis pro Stunde in Euro *', hintText: 'z. B. 45,00 (0 = kostenlos)', suffixText: '€', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              PickerField(label: 'Bundesland *', value: _state, options: bundeslaender, onSelected: (v) => setState(() => _state = v)),
              const SizedBox(height: 12),
              TextField(controller: _city, decoration: const InputDecoration(labelText: 'Ort *', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: _plz, keyboardType: TextInputType.number, maxLength: 5, decoration: const InputDecoration(labelText: 'Postleitzahl des Platzes (empfohlen)', helperText: 'Für die Umkreissuche der Mieter.', border: OutlineInputBorder())),
              const SizedBox(height: 4),
              TextField(controller: _times, maxLines: 3, maxLength: 300, decoration: const InputDecoration(labelText: 'Wann ist der Platz frei? (optional)', hintText: 'z. B. Mo bis Fr 17 bis 22 Uhr, Sa und So ganztags', border: OutlineInputBorder())),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Flutlicht vorhanden'), value: _floodlight, onChanged: (v) => setState(() => _floodlight = v)),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Kabinen vorhanden'), value: _rooms, onChanged: (v) => setState(() => _rooms = v)),
              const SizedBox(height: 8),
              TextField(controller: _desc, maxLines: 4, maxLength: 600, decoration: const InputDecoration(labelText: 'Beschreibung (optional)', border: OutlineInputBorder())),
              const SizedBox(height: 4),
              TextField(
                controller: _contact,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Kontakt (freiwillig)',
                  hintText: 'E-Mail oder Telefon',
                  helperText: 'Nur für angemeldete Nutzer sichtbar. Interessenten können dich auch per Chat erreichen.',
                  border: OutlineInputBorder(),
                ),
              ),
              CheckboxListTile(
                value: _consent,
                onChanged: (v) => setState(() => _consent = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: const Text('Ich bin berechtigt, den Platz für den Verein anzubieten. Das Angebot darf für angemeldete Nutzer 120 Tage sichtbar sein. Preis, Vertrag und Bezahlung regeln die Vereine untereinander.'),
              ),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
              const SizedBox(height: 14),
              FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Wird gespeichert ...' : (widget.existing == null ? 'Veröffentlichen' : 'Änderungen speichern'))),
            ]);
          },
        ),
      );
}
