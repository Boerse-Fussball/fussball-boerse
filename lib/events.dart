import 'dart:typed_data';

import 'spielplan.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import 'config.dart';
import 'share.dart';
import 'geo.dart';
import 'messages.dart';
import 'models.dart';
import 'sports.dart';
import 'theme.dart';

const eventKinds = ['Hallenturnier', 'Gaudi-Turnier', 'Hallen-Testspiel'];
const eventAgeGroups = ['Alle Altersklassen', 'Bambini', 'F-Jugend', 'E-Jugend', 'D-Jugend', 'C-Jugend', 'B-Jugend', 'A-Jugend', 'Herren', 'Alte Herren', 'Frauen', 'Mixed'];
const eventImageBucket = 'event-images';
const maxEventImages = 4;
const _wd = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
const _months = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'];
const eventColumns =
    'id, club_id, created_by, title, kind, age_group, event_date, start_time, end_time, venue, federal_state, city, postal_code, team_slots, entry_fee, description, contact_info, status, image_paths, clubs!hall_events_club_id_fkey(name, postal_code, sport), hall_event_teams(club_id, clubs(name))';

Color kindColor(String k) => k == 'Gaudi-Turnier' ? const Color(0xFFFF4FA3) : (k == 'Hallen-Testspiel' ? const Color(0xFF22C7C7) : const Color(0xFF3D8BFF));
IconData kindIcon(String k) => k == 'Gaudi-Turnier' ? Icons.celebration_outlined : (k == 'Hallen-Testspiel' ? Icons.handshake_outlined : Icons.emoji_events_outlined);
String kindHint(String k) => k == 'Gaudi-Turnier'
    ? 'Der Spaß steht im Vordergrund: bunte Teams, lockere Regeln, gern gemischt oder verkleidet.'
    : (k == 'Hallen-Testspiel' ? 'Ein Spiel in der Halle verabreden, ohne Turnier und Wertung.' : 'Ein richtiges Turnier mit Spielplan und Wertung.');

String? _blank(String s) {
  final t = s.trim();
  return t.isEmpty ? null : t;
}

String _hhmm(String t) => t.length >= 5 ? t.substring(0, 5) : t;
String _two(int n) => n.toString().padLeft(2, '0');
String dateText(DateTime d) => '${_wd[d.weekday - 1]}, ${_two(d.day)}.${_two(d.month)}.${d.year}';

class EventTeam {
  EventTeam(this.clubId, this.name);
  final String clubId;
  final String name;
}

class HallEvent {
  HallEvent.fromMap(Map<String, dynamic> m)
      : id = '${m['id']}',
        clubId = '${m['club_id']}',
        title = '${m['title']}',
        kind = '${m['kind']}',
        age = m['age_group'] as String?,
        date = _parseDate('${m['event_date']}'),
        start = _hhmm('${m['start_time']}'),
        end = m['end_time'] == null ? null : _hhmm('${m['end_time']}'),
        venue = m['venue'] as String?,
        state = '${m['federal_state']}',
        city = '${m['city']}',
        ownPlz = m['postal_code'] as String?,
        plz = _plzOf(m),
        slots = (m['team_slots'] as num?)?.toInt() ?? 8,
        fee = double.tryParse('${m['entry_fee']}') ?? 0,
        description = m['description'] as String?,
        contact = m['contact_info'] as String?,
        clubName = m['clubs'] is Map ? '${(m['clubs'] as Map)['name']}' : 'Verein',
        teams = _teamsOf(m['hall_event_teams']),
        sport = sportOfClub(m['clubs']),
        images = [for (final p in (m['image_paths'] as List? ?? const [])) '$p'];

  static DateTime _parseDate(String s) {
    final p = s.split('-');
    return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  static String _plzOf(Map<String, dynamic> m) {
    final own = '${m['postal_code'] ?? ''}'.trim();
    if (own.isNotEmpty) return own;
    final c = m['clubs'];
    return c is Map ? '${c['postal_code'] ?? ''}'.trim() : '';
  }

  static List<EventTeam> _teamsOf(dynamic raw) {
    if (raw is! List) return <EventTeam>[];
    return [
      for (final t in raw)
        if (t is Map) EventTeam('${t['club_id']}', t['clubs'] is Map ? '${(t['clubs'] as Map)['name']}' : 'Verein'),
    ];
  }

  final String id, clubId, title, kind, start, state, city, plz, clubName, sport;
  final String? age, end, venue, ownPlz, description, contact;
  final DateTime date;
  final int slots;
  final double fee;
  final List<EventTeam> teams;
  final List<String> images;

  bool get full => teams.length >= slots;
  String get timeText => end == null ? '$start Uhr' : '$start – $end Uhr';
  String get feeText => fee == 0 ? 'kein Startgeld' : 'Startgeld ${fee.toStringAsFixed(2).replaceAll('.', ',')} €';
}

Future<Map<String, String>> signedImageUrls(List<String> paths) async {
  if (paths.isEmpty) return <String, String>{};
  try {
    final res = await db.storage.from(eventImageBucket).createSignedUrls(paths, 3600);
    return {for (final r in res) r.path: r.signedUrl};
  } catch (_) {
    return <String, String>{};
  }
}

Future<bool> confirmDeleteEvent(BuildContext context, HallEvent e) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Event löschen?'),
      content: Text('„${e.title}“ wird mit allen Anmeldungen endgültig gelöscht.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Löschen')),
      ],
    ),
  );
  if (ok != true) return false;
  if (e.images.isNotEmpty) {
    try {
      await db.storage.from(eventImageBucket).remove(e.images);
    } catch (_) {}
  }
  try {
    final rows = await db.from('hall_events').delete().eq('id', e.id).select('id');
    if ((rows as List).isEmpty) throw StateError('nichts gelöscht');
    return true;
  } catch (err) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(err))));
    return false;
  }
}

class _KindBadge extends StatelessWidget {
  const _KindBadge(this.kind);
  final String kind;
  @override
  Widget build(BuildContext context) {
    final c = kindColor(kind);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(20), border: Border.all(color: c.withValues(alpha: 0.9), width: 1.2)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(kindIcon(kind), size: 15, color: c),
        const SizedBox(width: 5),
        Text(kind, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
      ]),
    );
  }
}

class _EventData {
  _EventData(this.events, this.myClubs, [this.urls = const <String, String>{}]);
  final List<HallEvent> events;
  final Map<String, String> myClubs;
  final Map<String, String> urls;
}

class HallEventsScreen extends StatefulWidget {
  const HallEventsScreen({super.key});
  @override
  State<HallEventsScreen> createState() => _HallEventsScreenState();
}

class _HallEventsScreenState extends State<HallEventsScreen> {
  late Future<_EventData> _future;
  String _kind = 'Alle';
  String _state = 'Alle Bundesländer';
  bool _calendar = true;
  late final DateTime _today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  late DateTime _month = DateTime(_today.year, _today.month);
  late DateTime _selected = _today;

  @override
  void initState() {
    super.initState();
    _future = _load();
    Geo.init().then((_) {
      if (mounted) setState(() {});
    }).catchError((_) {});
  }

  Future<_EventData> _load() async {
    final user = db.auth.currentUser;
    if (user == null) return _EventData(<HallEvent>[], <String, String>{});
    final rows = await db.from('hall_events').select(eventColumns).gte('event_date', isoDate(_today)).order('event_date', ascending: true).order('start_time', ascending: true);
    final mem = await db.from('club_memberships').select('club_id, clubs(name, status)').eq('user_id', user.id);
    final my = <String, String>{};
    for (final m in (mem as List)) {
      final c = m['clubs'];
      if (c is Map && c['status'] == 'approved') my['${m['club_id']}'] = '${c['name']}';
    }
    final events = [for (final r in (rows as List)) HallEvent.fromMap(r as Map<String, dynamic>)];
    final urls = await signedImageUrls([for (final e in events) ...e.images]);
    return _EventData(events, my, urls);
  }

  void _reload() => setState(() => _future = _load());
  void _snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  bool _matches(HallEvent e) {
    final kindOk = _kind == 'Alle' || e.kind == _kind;
    final stateOk = _state == 'Alle Bundesländer' || e.state == _state;
    var radiusOk = true;
    if (Geo.radiusKm != null && Geo.myPlz != null) {
      final d = Geo.distanceKm(Geo.myPlz, e.plz);
      radiusOk = d != null && d <= Geo.radiusKm!;
    }
    return kindOk && stateOk && radiusOk && sportMatches(e.sport);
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
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const CreateEventScreen()));
    if (ok == true && mounted) {
      _reload();
      _snack('Dein Event ist veröffentlicht.');
    }
  }

  Future<void> _edit(HallEvent e) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => CreateEventScreen(existing: e)));
    if (ok == true && mounted) {
      _reload();
      _snack('Änderungen gespeichert.');
    }
  }

  Future<void> _delete(HallEvent e) async {
    final ok = await confirmDeleteEvent(context, e);
    if (ok && mounted) {
      _reload();
      _snack('Event gelöscht.');
    }
  }

  Future<void> _register(HallEvent e, String clubId) async {
    try {
      await db.from('hall_event_teams').insert({'event_id': e.id, 'club_id': clubId, 'created_by': db.auth.currentUser!.id});
      if (!mounted) return;
      _reload();
      _snack('Dein Verein ist angemeldet.');
    } catch (err) {
      if (mounted) _snack(friendlyError(err));
    }
  }

  Future<void> _withdraw(HallEvent e, String clubId) async {
    try {
      await db.from('hall_event_teams').delete().eq('event_id', e.id).eq('club_id', clubId);
      if (!mounted) return;
      _reload();
      _snack('Anmeldung zurückgezogen.');
    } catch (err) {
      if (mounted) _snack(friendlyError(err));
    }
  }

  Future<void> _pickClubAndRegister(HallEvent e, Map<String, String> options) async {
    if (options.length == 1) {
      await _register(e, options.keys.first);
      return;
    }
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Mit welchem Verein anmelden?'),
        children: [for (final o in options.entries) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, o.key), child: Text(o.value))],
      ),
    );
    if (chosen != null) await _register(e, chosen);
  }

  Widget _hero() => const PitchHero(
        badge: 'HALLEN-EVENTS',
        title: 'Hallenturniere und Gaudi-Turniere verabreden.',
        subtitle: 'Lege ein Event mit Datum an, andere Vereine melden sich an. Im Kalender siehst du auf einen Blick, was wann läuft.',
      );

  @override
  Widget build(BuildContext context) {
    final loggedIn = db.auth.currentUser != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Hallen-Events')),
      floatingActionButton: loggedIn ? FloatingActionButton.extended(heroTag: null, onPressed: _create, icon: const Icon(Icons.add), label: const Text('Event anlegen')) : null,
      body: loggedIn
          ? _body()
          : ListView(padding: const EdgeInsets.all(16), children: [
              _hero(),
              const SizedBox(height: 16),
              const InfoBox(title: 'Anmeldung nötig', body: 'Die Hallen-Events sind nur für angemeldete Nutzer sichtbar. Melde dich im Bereich Profil an.'),
            ]),
    );
  }

  Widget _filters() => AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, icon: Icon(Icons.calendar_month), label: Text('Kalender')),
              ButtonSegment(value: false, icon: Icon(Icons.view_list), label: Text('Liste')),
            ],
            selected: {_calendar},
            onSelectionChanged: (s) => setState(() => _calendar = s.first),
          ),
          const SizedBox(height: 10),
          SportFilterChip(onChanged: () => setState(() {})),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, children: [
            ChoiceChip(label: const Text('Alle'), selected: _kind == 'Alle', onSelected: (_) => setState(() => _kind = 'Alle')),
            for (final k in eventKinds)
              ChoiceChip(avatar: Icon(kindIcon(k), size: 18, color: kindColor(k)), label: Text(k), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)),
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
        ]),
      );

  Widget _body() => RefreshIndicator(
        onRefresh: () async {
          _reload();
          try {
            await _future;
          } catch (_) {}
        },
        child: FutureBuilder<_EventData>(
          future: _future,
          builder: (context, snap) {
            final children = <Widget>[_hero(), const SizedBox(height: 16), _filters(), const SizedBox(height: 8)];
            if (snap.connectionState != ConnectionState.done) {
              children.add(const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())));
            } else if (snap.hasError) {
              children.add(const InfoBox(title: 'Laden nicht möglich', body: 'Prüfe deine Internetverbindung und ziehe die Liste zum Aktualisieren nach unten.'));
            } else {
              final data = snap.data!;
              final items = data.events.where(_matches).toList();
              if (_calendar) {
                children.addAll(_calendarView(items, data));
              } else {
                children.add(SectionTitle('Kommende Events', trailing: '${items.length} ${items.length == 1 ? 'Event' : 'Events'}'));
                if (items.isEmpty) {
                  children.add(InfoBox(
                    title: data.events.isEmpty ? 'Noch keine Events' : 'Nichts gefunden',
                    body: data.events.isEmpty ? 'Lege das erste Hallen-Event an. Dafür brauchst du einen aktiven Verein.' : 'Ändere Art, Bundesland oder Umkreis.',
                  ));
                } else {
                  children.addAll(items.map((e) => _card(e, data)));
                }
              }
            }
            return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 110), children: children);
          },
        ),
      );

  void _changeMonth(int delta) {
    final m = DateTime(_month.year, _month.month + delta);
    final min = DateTime(_today.year, _today.month);
    final max = DateTime(_today.year, _today.month + 18);
    if (m.isBefore(min) || m.isAfter(max)) return;
    setState(() {
      _month = m;
      _selected = (m.year == _today.year && m.month == _today.month) ? _today : DateTime(m.year, m.month, 1);
    });
  }

  List<Widget> _calendarView(List<HallEvent> items, _EventData data) {
    final first = DateTime(_month.year, _month.month, 1);
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final cells = <Widget>[for (var i = 0; i < first.weekday - 1; i++) const SizedBox.shrink()];
    for (var d = 1; d <= days; d++) {
      final date = DateTime(_month.year, _month.month, d);
      final kinds = <String>{for (final e in items) if (e.date == date) e.kind};
      final sel = date == _selected;
      final past = date.isBefore(_today);
      cells.add(GestureDetector(
        onTap: () => setState(() => _selected = date),
        child: Container(
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: sel ? accent(context).withValues(alpha: 0.18) : null,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? accent(context) : AppColors.muted.withValues(alpha: 0.25), width: sel ? 2.4 : 1),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$d', style: TextStyle(fontWeight: FontWeight.w700, color: past ? AppColors.muted : null)),
            const SizedBox(height: 3),
            SizedBox(
              height: 8,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final k in eventKinds)
                  if (kinds.contains(k)) Container(width: 8, height: 8, margin: const EdgeInsets.symmetric(horizontal: 1.5), decoration: BoxDecoration(color: kindColor(k), shape: BoxShape.circle)),
              ]),
            ),
          ]),
        ),
      ));
    }
    final dayEvents = items.where((e) => e.date == _selected).toList();
    return [
      AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          Row(children: [
            IconButton(onPressed: () => _changeMonth(-1), icon: const Icon(Icons.chevron_left)),
            Expanded(child: Center(child: Text('${_months[_month.month - 1]} ${_month.year}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)))),
            IconButton(onPressed: () => _changeMonth(1), icon: const Icon(Icons.chevron_right)),
          ]),
          const SizedBox(height: 6),
          Row(children: [for (final d in _wd) Expanded(child: Center(child: Text(d, style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, fontSize: 12.5))))]),
          const SizedBox(height: 6),
          GridView.count(crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), children: cells),
          const SizedBox(height: 10),
          Wrap(spacing: 14, runSpacing: 6, children: [
            for (final k in eventKinds)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 12, height: 12, decoration: BoxDecoration(color: kindColor(k), shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(k, style: const TextStyle(fontSize: 13)),
              ]),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      SectionTitle('${_selected.day}. ${_months[_selected.month - 1]} ${_selected.year}', trailing: '${dayEvents.length} ${dayEvents.length == 1 ? 'Event' : 'Events'}'),
      if (dayEvents.isEmpty)
        const InfoBox(title: 'Kein Event an diesem Tag', body: 'Tippe auf einen Tag mit farbigem Punkt oder lege mit „Event anlegen“ ein neues Event an.')
      else
        ...dayEvents.map((e) => _card(e, data)),
    ];
  }

  Widget _pills(HallEvent e) {
    final d = Geo.distanceKm(Geo.myPlz, e.plz);
    return Wrap(spacing: 8, runSpacing: 8, children: [
      InfoPill(sportIcon(e.sport), e.sport),
      InfoPill(Icons.event, '${dateText(e.date)} · ${e.timeText}'),
      InfoPill(Icons.location_on_outlined, '${e.city} · ${e.state}'),
      if (e.age != null && e.age!.isNotEmpty) InfoPill(Icons.groups_outlined, e.age!),
      InfoPill(Icons.shield_outlined, e.full ? 'Ausgebucht (${e.teams.length}/${e.slots})' : '${e.teams.length}/${e.slots} Teams'),
      InfoPill(Icons.euro, e.feeText),
      if (d != null) InfoPill(Icons.near_me_outlined, 'ca. ${d.round()} km entfernt'),
    ]);
  }

  Widget _card(HallEvent e, _EventData data) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: AppCard(
          accent: kindColor(e.kind),
          onTap: () => _open(e, data),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (e.images.isNotEmpty && data.urls[e.images.first] != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(aspectRatio: 16 / 9, child: Image.network(data.urls[e.images.first]!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
              ),
              const SizedBox(height: 10),
            ],
            Row(children: [
              Crest(e.clubName, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text('Veranstalter: ${e.clubName}', style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            _KindBadge(e.kind),
            const SizedBox(height: 10),
            _pills(e),
          ]),
        ),
      );

  void _showImage(String url) => showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(10),
          child: Stack(children: [
            InteractiveViewer(child: Center(child: Image.network(url))),
            Positioned(top: 4, right: 4, child: IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close, color: Colors.white))),
          ]),
        ),
      );

  void _open(HallEvent e, _EventData data) {
    final mine = data.myClubs.containsKey(e.clubId);
    final registered = {for (final t in e.teams) t.clubId};
    final myRegistered = data.myClubs.keys.where(registered.contains).toList();
    final canRegister = <String, String>{
      for (final c in data.myClubs.entries)
        if (c.key != e.clubId && !registered.contains(c.key)) c.key: c.value,
    };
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
              Crest(e.clubName, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
                  Text('Veranstalter: ${e.clubName}', style: TextStyle(color: AppColors.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            _KindBadge(e.kind),
            const SizedBox(height: 6),
            Text(kindHint(e.kind), style: TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35)),
            const SizedBox(height: 12),
            _pills(e),
            if (e.images.any((p) => data.urls[p] != null)) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 160,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final p in e.images)
                    if (data.urls[p] != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: GestureDetector(
                          onTap: () => _showImage(data.urls[p]!),
                          child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(data.urls[p]!, height: 160, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
                        ),
                      ),
                ]),
              ),
              Padding(padding: const EdgeInsets.only(top: 4), child: Text('Tippe auf ein Bild, um es groß zu sehen.', style: TextStyle(color: AppColors.muted, fontSize: 12))),
            ],
            if (e.venue != null && e.venue!.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text('Halle', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text(e.venue!, style: const TextStyle(height: 1.4)),
            ],
            if (e.description != null && e.description!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(e.description!, style: const TextStyle(height: 1.4)),
            ],
            const SizedBox(height: 14),
            ShareButtons(
              text: '🏆 ${e.title} am ${e.date.day.toString().padLeft(2, '0')}.${e.date.month.toString().padLeft(2, '0')}.${e.date.year}${e.start.isEmpty ? '' : ' ab ${e.start} Uhr'} in ${e.city} (${e.state}). Veranstalter: ${e.clubName}.\n\nAlle Hallen-Events und Anmeldung, kostenlos in der Fußball-Börse: $siteUrl',
            ),
            const SizedBox(height: 14),
            Text('Angemeldete Vereine (${e.teams.length}/${e.slots})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
            const SizedBox(height: 6),
            if (e.teams.isEmpty)
              Text('Noch keine Anmeldung.', style: TextStyle(color: AppColors.muted))
            else
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final t in e.teams)
                  mine
                      ? InputChip(
                          label: Text(t.name),
                          onDeleted: () {
                            Navigator.pop(sheetContext);
                            _withdraw(e, t.clubId);
                          },
                        )
                      : Chip(label: Text(t.name)),
              ]),
            if (e.teams.length >= 2) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(sheetContext).push(MaterialPageRoute(builder: (_) => SpielplanScreen(title: e.title, teams: [for (final t in e.teams) t.name]))),
                icon: const Icon(Icons.format_list_numbered),
                label: const Text('Spielplan erzeugen (jeder gegen jeden)'),
              ),
            ],
            if (e.contact != null && e.contact!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: fieldColor(context), borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Kontakt (freiwillig angegeben)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.muted)),
                  const SizedBox(height: 4),
                  SelectableText(e.contact!, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                ]),
              ),
            ],
            const SizedBox(height: 10),
            Text('Die Fußball-Börse vermittelt nur den Kontakt. Startgeld, Regeln und Bezahlung vereinbart ihr direkt zwischen den Vereinen.', style: TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.35)),
            const SizedBox(height: 18),
            if (mine) ...[
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _edit(e);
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
                      _delete(e);
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Löschen'),
                  ),
                ),
              ]),
            ],
            if (!mine || myRegistered.isNotEmpty || canRegister.isNotEmpty) const SizedBox(height: 10),
            if (myRegistered.isNotEmpty && !mine)
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _withdraw(e, myRegistered.first);
                },
                icon: const Icon(Icons.undo),
                label: const Text('Anmeldung zurückziehen'),
              )
            else if (!mine && canRegister.isNotEmpty && !e.full)
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _pickClubAndRegister(e, canRegister);
                },
                icon: const Icon(Icons.how_to_reg),
                label: Text(canRegister.length == 1 ? 'Mit ${canRegister.values.first} anmelden' : 'Mit meinem Verein anmelden'),
              )
            else if (!mine && e.full)
              Text('Dieses Event ist ausgebucht.', style: TextStyle(color: AppColors.muted)),
            if (!mine) ...[
              const SizedBox(height: 4),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  startConversation(context, otherClubId: e.clubId, otherClubName: e.clubName);
                },
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Nachricht an den Veranstalter'),
              ),
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  reportContent(context, 'event', e.id);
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

class _Pick {
  _Pick(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

String _imgExt(String name) {
  final i = name.lastIndexOf('.');
  final x = i < 0 ? '' : name.substring(i + 1).toLowerCase();
  return (x == 'png' || x == 'webp') ? x : 'jpg';
}

String _imgMime(String ext) => ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg');

class CreateEventScreen extends StatefulWidget {
  const CreateEventScreen({super.key, this.existing});
  final HallEvent? existing;
  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  late Future<void> _loadFuture;
  final List<Map<String, String>> _clubs = [];
  String? _clubLabel;
  late String _kind = widget.existing?.kind ?? 'Hallenturnier';
  late String? _age = widget.existing?.age;
  late String? _state = widget.existing?.state;
  late DateTime? _date = widget.existing?.date;
  late TimeOfDay? _start = widget.existing == null ? null : _toTime(widget.existing!.start);
  late TimeOfDay? _end = widget.existing?.end == null ? null : _toTime(widget.existing!.end!);
  late final TextEditingController _title = TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _venue = TextEditingController(text: widget.existing?.venue ?? '');
  late final TextEditingController _city = TextEditingController(text: widget.existing?.city ?? '');
  late final TextEditingController _plz = TextEditingController(text: widget.existing?.ownPlz ?? '');
  late final TextEditingController _slots = TextEditingController(text: '${widget.existing?.slots ?? 8}');
  late final TextEditingController _fee = TextEditingController(text: widget.existing == null ? '0' : widget.existing!.fee.toStringAsFixed(2).replaceAll('.', ','));
  late final TextEditingController _desc = TextEditingController(text: widget.existing?.description ?? '');
  late final TextEditingController _contact = TextEditingController(text: widget.existing?.contact ?? '');
  late final List<String> _paths = [...(widget.existing?.images ?? const <String>[])];
  final List<_Pick> _new = [];
  final List<String> _removed = [];
  Map<String, String> _urls = <String, String>{};
  final ImagePicker _picker = ImagePicker();
  late bool _consent = widget.existing != null;
  bool _busy = false;
  String? _error;

  static TimeOfDay _toTime(String hhmm) {
    final p = hhmm.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  static String _fmt(TimeOfDay t) => '${_two(t.hour)}:${_two(t.minute)}';

  @override
  void initState() {
    super.initState();
    _loadFuture = _loadClubs();
    if (widget.existing != null && widget.existing!.images.isNotEmpty) {
      signedImageUrls(widget.existing!.images).then((m) {
        if (mounted) setState(() => _urls = m);
      });
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _venue.dispose();
    _city.dispose();
    _plz.dispose();
    _slots.dispose();
    _fee.dispose();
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
        _clubs.add({'id': '${m['club_id']}', 'name': '${c['name']}', 'city': '${c['city'] ?? ''}', 'state': '${c['federal_state'] ?? ''}', 'plz': '${c['postal_code'] ?? ''}'});
      }
    }
    if (widget.existing == null && _clubs.length == 1) _prefill(_clubs.first);
  }

  void _prefill(Map<String, String> c) {
    if (_city.text.trim().isEmpty) _city.text = c['city'] ?? '';
    if (_plz.text.trim().isEmpty && (c['plz'] ?? '').isNotEmpty) _plz.text = c['plz']!;
    if (_state == null && (c['state'] ?? '').isNotEmpty) _state = c['state'];
  }

  Future<void> _addImages() async {
    final room = maxEventImages - (_paths.length + _new.length);
    if (room <= 0) {
      setState(() => _error = 'Es sind höchstens $maxEventImages Bilder möglich.');
      return;
    }
    try {
      final files = await _picker.pickMultiImage(maxWidth: 1600, maxHeight: 1600, imageQuality: 82);
      var tooBig = false;
      for (final f in files.take(room)) {
        final bytes = await f.readAsBytes();
        if (bytes.length > 5 * 1024 * 1024) {
          tooBig = true;
          continue;
        }
        _new.add(_Pick(f.name, bytes));
      }
      if (!mounted) return;
      setState(() => _error = tooBig ? 'Ein Bild ist größer als 5 MB und wurde übersprungen.' : null);
    } catch (_) {
      if (mounted) setState(() => _error = 'Die Bilder konnten nicht geladen werden.');
    }
  }

  Widget _thumb(Widget child, VoidCallback onRemove) => Stack(children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 96, height: 96, child: child)),
        Positioned(
          top: 3,
          right: 3,
          child: GestureDetector(onTap: onRemove, child: const CircleAvatar(radius: 12, backgroundColor: Colors.black87, child: Icon(Icons.close, size: 14, color: Colors.white))),
        ),
      ]);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = await showDatePicker(context: context, initialDate: (_date != null && !_date!.isBefore(today)) ? _date! : today, firstDate: today, lastDate: DateTime(today.year + 2, today.month, today.day));
    if (d != null) setState(() => _date = d);
  }

  Future<TimeOfDay?> _pickTime(TimeOfDay init) => showTimePicker(
        context: context,
        initialTime: init,
        builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!),
      );

  Widget _field(String label, String value, VoidCallback onTap, {IconData icon = Icons.edit_calendar}) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), suffixIcon: Icon(icon)),
          child: Text(value),
        ),
      );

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
    final fee = double.tryParse(_fee.text.trim().replaceAll(',', '.'));
    final slots = int.tryParse(_slots.text.trim());
    if (clubId == null || _title.text.trim().length < 2 || _date == null || _start == null || _state == null || _city.text.trim().isEmpty) {
      setState(() => _error = 'Bitte Verein, Bezeichnung, Datum, Beginn, Bundesland und Ort ausfüllen.');
      return;
    }
    if (slots == null || slots < 2 || slots > 64) {
      setState(() => _error = 'Die Zahl der Teams muss zwischen 2 und 64 liegen.');
      return;
    }
    if (fee == null || fee < 0 || fee > 1000) {
      setState(() => _error = 'Das Startgeld muss zwischen 0 und 1000 Euro liegen.');
      return;
    }
    if (_end != null && (_end!.hour * 60 + _end!.minute) <= (_start!.hour * 60 + _start!.minute)) {
      setState(() => _error = 'Das Ende muss nach dem Beginn liegen.');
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
      'kind': _kind,
      'age_group': _age,
      'event_date': isoDate(_date!),
      'start_time': '${_fmt(_start!)}:00',
      'end_time': _end == null ? null : '${_fmt(_end!)}:00',
      'venue': _blank(_venue.text),
      'federal_state': _state,
      'city': _city.text.trim(),
      'postal_code': plz.isEmpty ? null : plz,
      'team_slots': slots,
      'entry_fee': fee,
      'description': _blank(_desc.text),
      'contact_info': _blank(_contact.text),
    };
    try {
      String eventId;
      if (widget.existing == null) {
        final row = await db.from('hall_events').insert({...data, 'club_id': clubId, 'created_by': user.id}).select('id').single();
        eventId = '${row['id']}';
      } else {
        final rows = await db.from('hall_events').update(data).eq('id', widget.existing!.id).select('id');
        if ((rows as List).isEmpty) throw StateError('nichts geändert');
        eventId = widget.existing!.id;
      }
      var imageProblem = false;
      if (_new.isNotEmpty || _removed.isNotEmpty) {
        final uploaded = <String>[];
        try {
          for (var i = 0; i < _new.length; i++) {
            final ext = _imgExt(_new[i].name);
            final path = '$eventId/${DateTime.now().millisecondsSinceEpoch}_$i.$ext';
            await db.storage.from(eventImageBucket).uploadBinary(path, _new[i].bytes, fileOptions: FileOptions(contentType: _imgMime(ext)));
            uploaded.add(path);
          }
        } catch (_) {
          imageProblem = true;
        }
        try {
          await db.from('hall_events').update({'image_paths': [..._paths, ...uploaded]}).eq('id', eventId);
          if (_removed.isNotEmpty) await db.storage.from(eventImageBucket).remove(_removed);
        } catch (_) {
          imageProblem = true;
        }
      }
      if (!mounted) return;
      if (imageProblem) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Das Event ist gespeichert, aber nicht alle Bilder konnten hochgeladen werden. Über Bearbeiten kannst du sie erneut hinzufügen.')));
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
        appBar: AppBar(title: Text(widget.existing == null ? 'Event anlegen' : 'Event bearbeiten')),
        body: FutureBuilder<void>(
          future: _loadFuture,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (widget.existing == null && _clubs.isEmpty) {
              return ListView(padding: const EdgeInsets.all(16), children: const [
                InfoBox(title: 'Aktiver Verein nötig', body: 'Um ein Event anzulegen, lege zuerst im Bereich Verein deinen Verein an. Er ist sofort aktiv.'),
              ]);
            }
            final kc = kindColor(_kind);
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
              const Text('Art des Events *', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final k in eventKinds) ChoiceChip(avatar: Icon(kindIcon(k), size: 18, color: kindColor(k)), label: Text(k), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)),
              ]),
              Container(
                margin: const EdgeInsets.only(top: 8, bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: kc.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12), border: Border.all(color: kc.withValues(alpha: 0.7))),
                child: Text(kindHint(_kind), style: const TextStyle(height: 1.35)),
              ),
              TextField(controller: _title, maxLength: 80, decoration: const InputDecoration(labelText: 'Bezeichnung *', hintText: 'z. B. Hallenmasters Hoyerswerda', border: OutlineInputBorder())),
              const SizedBox(height: 8),
              PickerField(label: 'Altersklasse (optional)', value: _age ?? 'Keine Angabe', options: ['Keine Angabe', ...eventAgeGroups], onSelected: (v) => setState(() => _age = v == 'Keine Angabe' ? null : v)),
              const SizedBox(height: 12),
              _field('Datum *', _date == null ? 'Datum wählen' : dateText(_date!), _pickDate),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: _field('Beginn *', _start == null ? 'wählen' : '${_fmt(_start!)} Uhr', () async {
                    final t = await _pickTime(_start ?? const TimeOfDay(hour: 10, minute: 0));
                    if (t != null) setState(() => _start = t);
                  }, icon: Icons.schedule),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _field('Ende (optional)', _end == null ? 'wählen' : '${_fmt(_end!)} Uhr', () async {
                    final t = await _pickTime(_end ?? const TimeOfDay(hour: 16, minute: 0));
                    if (t != null) setState(() => _end = t);
                  }, icon: Icons.schedule),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(controller: _venue, maxLength: 100, decoration: const InputDecoration(labelText: 'Halle (optional)', hintText: 'Name und Straße der Halle', border: OutlineInputBorder())),
              const SizedBox(height: 4),
              PickerField(label: 'Bundesland *', value: _state, options: bundeslaender, onSelected: (v) => setState(() => _state = v)),
              const SizedBox(height: 12),
              TextField(controller: _city, decoration: const InputDecoration(labelText: 'Ort *', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: _plz, keyboardType: TextInputType.number, maxLength: 5, decoration: const InputDecoration(labelText: 'Postleitzahl der Halle (empfohlen)', helperText: 'Für die Umkreissuche.', border: OutlineInputBorder())),
              const SizedBox(height: 4),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: TextField(controller: _slots, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Plätze für Teams *', helperText: '2 bis 64', border: OutlineInputBorder()))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: _fee, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Startgeld je Team', helperText: '0 = kein Startgeld', suffixText: '€', border: OutlineInputBorder()))),
              ]),
              const SizedBox(height: 12),
              TextField(controller: _desc, maxLines: 4, maxLength: 600, decoration: const InputDecoration(labelText: 'Beschreibung (optional)', hintText: 'Spielmodus, Preise, Verpflegung ...', border: OutlineInputBorder())),
              const SizedBox(height: 4),
              TextField(
                controller: _contact,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Kontakt (freiwillig)', hintText: 'E-Mail oder Telefon', helperText: 'Nur für angemeldete Nutzer sichtbar. Vereine können dich auch per Chat erreichen.', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              const Text('Flyer und Bilder (optional)', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Bis zu $maxEventImages Bilder (JPG, PNG oder WebP, je höchstens 5 MB). Sie sind nur für angemeldete Nutzer sichtbar.', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
              const SizedBox(height: 8),
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (final p in _paths)
                  _thumb(_urls[p] == null ? const Center(child: Icon(Icons.image_outlined)) : Image.network(_urls[p]!, fit: BoxFit.cover), () => setState(() {
                        _paths.remove(p);
                        _removed.add(p);
                      })),
                for (final n in _new) _thumb(Image.memory(n.bytes, fit: BoxFit.cover), () => setState(() => _new.remove(n))),
                if (_paths.length + _new.length < maxEventImages)
                  InkWell(
                    onTap: _addImages,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(border: Border.all(color: AppColors.muted), borderRadius: BorderRadius.circular(12)),
                      child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_photo_alternate_outlined, size: 30), SizedBox(height: 4), Text('Bild', style: TextStyle(fontSize: 12))]),
                    ),
                  ),
              ]),
              CheckboxListTile(
                value: _consent,
                onChanged: (v) => setState(() => _consent = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: const Text('Ich bin berechtigt, das Event für den Verein anzulegen. Es ist für angemeldete Nutzer bis zum Veranstaltungstag sichtbar. Startgeld und Regeln klären die Vereine untereinander. Für hochgeladene Bilder habe ich die Rechte, und erkennbare Personen sind einverstanden.'),
              ),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Color(0xFFE5534B)))),
              const SizedBox(height: 14),
              FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Wird gespeichert ...' : (widget.existing == null ? 'Veröffentlichen' : 'Änderungen speichern'))),
            ]);
          },
        ),
      );
}
