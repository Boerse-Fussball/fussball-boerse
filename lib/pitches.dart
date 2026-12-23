import 'package:flutter/material.dart';

import 'config.dart';
import 'geo.dart';
import 'messages.dart';
import 'models.dart';
import 'sports.dart';
import 'theme.dart';

const pitchSurfaces = ['Kunstrasen', 'Naturrasen', 'Hartplatz', 'Halle', 'Hallenboden', 'Sandplatz', 'Eisfläche', 'Sonstiges'];
const pitchSizes = ['Großfeld', 'Halbfeld', 'Kleinfeld'];
const pitchColumns =
    'id, club_id, created_by, title, surface, pitch_size, price_per_hour, federal_state, city, postal_code, available_times, floodlight, changing_rooms, open_from, open_to, description, contact_info, status, expires_at, clubs(name, postal_code, sport)';

String euro(num v) => '${v.toStringAsFixed(2).replaceAll('.', ',')} €';

String? _nullIfEmpty(String s) {
  final t = s.trim();
  return t.isEmpty ? null : t;
}

class Pitch {
  final String sport;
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
        openFrom = (m['open_from'] as num?)?.toInt() ?? 8,
        openTo = (m['open_to'] as num?)?.toInt() ?? 22,
        description = m['description'] as String?,
        contact = m['contact_info'] as String?,
        clubName = m['clubs'] is Map ? '${(m['clubs'] as Map)['name']}' : 'Verein',
        sport = sportOfClub(m['clubs']),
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
  final int openFrom, openTo;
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
    return surfaceOk && stateOk && radiusOk && sportMatches(p.sport);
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
                  SportFilterChip(onChanged: () => setState(() {})),
                  const SizedBox(height: 4),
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
      InfoPill(sportIcon(p.sport), p.sport),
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
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(sheetContext);
                Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => PitchCalendarScreen(pitch: p, canEdit: mine)));
              },
              icon: const Icon(Icons.calendar_month),
              label: Text(mine ? 'Belegungskalender pflegen' : 'Belegungskalender ansehen'),
            ),
            const SizedBox(height: 10),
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
  late int _from = widget.existing?.openFrom ?? 8;
  late int _to = widget.existing?.openTo ?? 22;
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
    if (_to <= _from) {
      setState(() => _error = 'Das Ende der Vermietzeit muss nach dem Beginn liegen.');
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
      'open_from': _from,
      'open_to': _to,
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
              Row(children: [
                Expanded(child: PickerField(label: 'Vermietbar ab', value: '${_from.toString().padLeft(2, '0')}:00', options: [for (var h = 0; h < 24; h++) '${h.toString().padLeft(2, '0')}:00'], onSelected: (v) => setState(() => _from = int.parse(v.substring(0, 2))))),
                const SizedBox(width: 12),
                Expanded(child: PickerField(label: 'Vermietbar bis', value: '${_to.toString().padLeft(2, '0')}:00', options: [for (var h = 1; h <= 24; h++) '${h.toString().padLeft(2, '0')}:00'], onSelected: (v) => setState(() => _to = int.parse(v.substring(0, 2))))),
              ]),
              const Padding(padding: EdgeInsets.only(top: 4, bottom: 6), child: Text('In diesem Zeitfenster zeigt der Kalender frei (grün) oder belegt (rot).', style: TextStyle(fontSize: 12.5))),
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


const _green = Color(0xFF2BB673);
const _red = Color(0xFFE5534B);
const _amber = Color(0xFFFFB020);
const _monthNames = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];

class PitchCalendarScreen extends StatefulWidget {
  const PitchCalendarScreen({super.key, required this.pitch, required this.canEdit});
  final Pitch pitch;
  final bool canEdit;
  @override
  State<PitchCalendarScreen> createState() => _PitchCalendarScreenState();
}

class _PitchCalendarScreenState extends State<PitchCalendarScreen> {
  late DateTime _today = _day(DateTime.now());
  late DateTime _month = DateTime(_today.year, _today.month);
  late DateTime _selected = _today;
  final Map<String, Set<int>> _busy = {};
  bool _loading = true;
  bool _failed = false;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Pitch get _p => widget.pitch;
  int get _window => _p.openTo - _p.openFrom;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final first = DateTime(_month.year, _month.month, 1);
      final last = DateTime(_month.year, _month.month + 1, 0);
      final rows = await db.from('pitch_slots').select('slot_date, hour').eq('pitch_id', _p.id).gte('slot_date', isoDate(first)).lte('slot_date', isoDate(last));
      _busy.removeWhere((k, _) => k.startsWith('${_month.year.toString().padLeft(4, '0')}-${_month.month.toString().padLeft(2, '0')}'));
      for (final r in (rows as List)) {
        _busy.putIfAbsent('${r['slot_date']}', () => <int>{}).add((r['hour'] as num).toInt());
      }
      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  Set<int> _busyOf(DateTime d) => (_busy[isoDate(d)] ?? <int>{}).where((h) => h >= _p.openFrom && h < _p.openTo).toSet();

  Color _statusColor(DateTime d) {
    final n = _busyOf(d).length;
    if (n == 0) return _green;
    return n >= _window ? _red : _amber;
  }

  void _changeMonth(int delta) {
    final m = DateTime(_month.year, _month.month + delta);
    final min = DateTime(_today.year, _today.month);
    final max = DateTime(_today.year, _today.month + 6);
    if (m.isBefore(min) || m.isAfter(max)) return;
    setState(() {
      _month = m;
      _selected = (m.year == _today.year && m.month == _today.month) ? _today : DateTime(m.year, m.month, 1);
    });
    _load();
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  bool get _editable => widget.canEdit && !_selected.isBefore(_today);

  Future<void> _toggle(int h) async {
    if (!_editable) return;
    final key = isoDate(_selected);
    final set = _busy.putIfAbsent(key, () => <int>{});
    final wasBusy = set.contains(h);
    setState(() => wasBusy ? set.remove(h) : set.add(h));
    try {
      if (wasBusy) {
        await db.from('pitch_slots').delete().eq('pitch_id', _p.id).eq('slot_date', key).eq('hour', h);
      } else {
        await db.from('pitch_slots').insert({'pitch_id': _p.id, 'slot_date': key, 'hour': h, 'created_by': db.auth.currentUser!.id});
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => wasBusy ? set.add(h) : set.remove(h));
      _msg(friendlyError(e));
    }
  }

  Future<void> _setWholeDay(bool busy) async {
    if (!_editable) return;
    final key = isoDate(_selected);
    final before = {...(_busy[key] ?? <int>{})};
    final hours = [for (var h = _p.openFrom; h < _p.openTo; h++) h];
    setState(() => _busy[key] = busy ? {...before, ...hours} : before.where((h) => !hours.contains(h)).toSet());
    try {
      if (busy) {
        final uid = db.auth.currentUser!.id;
        await db.from('pitch_slots').upsert([for (final h in hours) {'pitch_id': _p.id, 'slot_date': key, 'hour': h, 'created_by': uid}], onConflict: 'pitch_id,slot_date,hour', ignoreDuplicates: true);
      } else {
        await db.from('pitch_slots').delete().eq('pitch_id', _p.id).eq('slot_date', key).gte('hour', _p.openFrom).lt('hour', _p.openTo);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy[key] = before);
      _msg(friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Belegungskalender')),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
          Text(_p.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          Text('${_p.clubName} · ${_p.priceText}', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 14),
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              Row(children: [
                IconButton(onPressed: () => _changeMonth(-1), icon: const Icon(Icons.chevron_left)),
                Expanded(child: Center(child: Text('${_monthNames[_month.month - 1]} ${_month.year}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)))),
                IconButton(onPressed: () => _changeMonth(1), icon: const Icon(Icons.chevron_right)),
              ]),
              const SizedBox(height: 6),
              Row(children: [for (final d in ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So']) Expanded(child: Center(child: Text(d, style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, fontSize: 12.5))))]),
              const SizedBox(height: 6),
              _grid(),
              const SizedBox(height: 10),
              Wrap(spacing: 14, runSpacing: 6, children: const [
                _Legend(_green, 'frei'),
                _Legend(_amber, 'teilweise belegt'),
                _Legend(_red, 'belegt'),
              ]),
              if (_loading) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
              if (_failed) const Padding(padding: EdgeInsets.only(top: 10), child: Text('Der Kalender konnte nicht geladen werden. Prüfe deine Internetverbindung.', style: TextStyle(color: _red))),
            ]),
          ),
          const SizedBox(height: 16),
          _dayView(),
        ]),
      );

  Widget _grid() {
    final first = DateTime(_month.year, _month.month, 1);
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final cells = <Widget>[for (var i = 0; i < lead; i++) const SizedBox.shrink()];
    for (var d = 1; d <= days; d++) {
      final date = DateTime(_month.year, _month.month, d);
      final past = date.isBefore(_today);
      final sel = date == _selected;
      final c = past ? AppColors.muted : _statusColor(date);
      cells.add(GestureDetector(
        onTap: () => setState(() => _selected = date),
        child: Container(
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: c.withValues(alpha: past ? 0.10 : 0.30),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? accent(context) : c.withValues(alpha: past ? 0.15 : 0.7), width: sel ? 2.6 : 1),
          ),
          child: Center(child: Text('$d', style: TextStyle(fontWeight: FontWeight.w700, color: past ? AppColors.muted : null))),
        ),
      ));
    }
    return GridView.count(crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), children: cells);
  }

  Widget _dayView() {
    final busy = _busyOf(_selected);
    final past = _selected.isBefore(_today);
    final title = '${_selected.day}. ${_monthNames[_selected.month - 1]} ${_selected.year}';
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 2),
        Text(past ? 'Vergangener Tag' : '${_window - busy.length} von $_window Stunden frei', style: TextStyle(color: AppColors.muted, fontSize: 13)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var h = _p.openFrom; h < _p.openTo; h++)
            _hourChip(h, busy.contains(h), past),
        ]),
        const SizedBox(height: 14),
        if (widget.canEdit && !past) ...[
          const Text('Tippe auf eine Stunde, um sie als belegt oder frei zu markieren.', style: TextStyle(fontSize: 12.5)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            OutlinedButton.icon(onPressed: () => _setWholeDay(true), icon: const Icon(Icons.block, size: 18), label: const Text('Ganzer Tag belegt')),
            OutlinedButton.icon(onPressed: () => _setWholeDay(false), icon: const Icon(Icons.check_circle_outline, size: 18), label: const Text('Ganzer Tag frei')),
          ]),
        ] else if (!widget.canEdit && !past)
          FilledButton.icon(
            onPressed: () => startConversation(context, otherClubId: _p.clubId, otherClubName: _p.clubName, pitchId: _p.id),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Zeit per Nachricht anfragen'),
          ),
      ]),
    );
  }

  Widget _hourChip(int h, bool busy, bool past) {
    final c = past ? AppColors.muted : (busy ? _red : _green);
    return GestureDetector(
      onTap: () => _toggle(h),
      child: Container(
        width: 104,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: c.withValues(alpha: past ? 0.10 : 0.28),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.withValues(alpha: past ? 0.2 : 0.85), width: 1.4),
        ),
        child: Column(children: [
          Text('$h–${h + 1} Uhr', style: TextStyle(fontWeight: FontWeight.w800, color: past ? AppColors.muted : null)),
          Text(past ? '' : (busy ? 'belegt' : 'frei'), style: TextStyle(fontSize: 12, color: past ? AppColors.muted : c, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label);
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 16, height: 16, decoration: BoxDecoration(color: color.withValues(alpha: 0.35), border: Border.all(color: color, width: 1.4), borderRadius: BorderRadius.circular(5))),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 13)),
      ]);
}
