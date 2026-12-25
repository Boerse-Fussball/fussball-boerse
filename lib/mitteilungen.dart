import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'merkliste.dart';
import 'models.dart';
import 'theme.dart';

String _err(Object e) {
  if (e is PostgrestException) {
    if (e.code == '23505') return 'Ihr habt dieses Spiel schon angefragt.';
    return e.message;
  }
  return friendlyError(e);
}

String _p(int x) => x.toString().padLeft(2, '0');

String _stamp(String iso) {
  final l = DateTime.parse(iso).toLocal();
  return '${_p(l.day)}.${_p(l.month)}. ${_p(l.hour)}:${_p(l.minute)} Uhr';
}

/// Fragt ein Spielgesuch eines anderen Vereins an.
Future<void> requestMatch(BuildContext context, Offer o) async {
  final messenger = ScaffoldMessenger.of(context);
  final user = db.auth.currentUser;
  if (user == null) {
    messenger.showSnackBar(const SnackBar(content: Text('Melde dich im Profil an, um ein Spiel anzufragen.')));
    return;
  }
  try {
    final rows = await db.from('club_memberships').select('club_id, clubs(name, status)').eq('user_id', user.id);
    final clubs = <Map<String, String>>[];
    for (final r in rows as List) {
      final c = r['clubs'];
      if (c is Map && c['status'] == 'approved' && '${r['club_id']}' != o.clubId) clubs.add({'id': '${r['club_id']}', 'name': '${c['name']}'});
    }
    if (clubs.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Lege zuerst einen Verein an, um ein Spiel anzufragen.')));
      return;
    }
    if (!context.mounted) return;
    final res = await showDialog<Map<String, String>>(context: context, builder: (_) => _RequestDialog(offer: o, clubs: clubs));
    if (res == null) return;
    await db.rpc('create_match_request', params: {'p_post': o.id, 'p_club': res['club'], 'p_note': res['note']});
    messenger.showSnackBar(const SnackBar(content: Text('Anfrage gesendet. Du bekommst eine Mitteilung, sobald der Verein antwortet.')));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(_err(e))));
  }
}

class _RequestDialog extends StatefulWidget {
  const _RequestDialog({required this.offer, required this.clubs});
  final Offer offer;
  final List<Map<String, String>> clubs;
  @override
  State<_RequestDialog> createState() => _RequestDialogState();
}

class _RequestDialogState extends State<_RequestDialog> {
  late String _club = widget.clubs.first['id']!;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Spiel anfragen'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${widget.offer.club} am ${widget.offer.date} in ${widget.offer.city}.', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            if (widget.clubs.length > 1)
              DropdownButtonFormField<String>(
                value: _club,
                decoration: const InputDecoration(labelText: 'Mit welchem Verein?', border: OutlineInputBorder()),
                items: [for (final c in widget.clubs) DropdownMenuItem(value: c['id'], child: Text(c['name']!))],
                onChanged: (v) => setState(() => _club = v ?? _club),
              )
            else
              Text('Für ${widget.clubs.first['name']}'),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLength: 300,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Nachricht (optional)', hintText: 'z. B. Wir kommen mit 14 Spielern.', border: OutlineInputBorder()),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(context, {'club': _club, 'note': _note.text.trim()}), child: const Text('Anfrage senden')),
        ],
      );
}

class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});
  @override
  State<NotificationBell> createState() => _BellState();
}

class _BellState extends State<NotificationBell> {
  int _unread = 0;
  Timer? _timer;
  StreamSubscription<AuthState>? _sub;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _refresh());
    _sub = db.auth.onAuthStateChange.listen((_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (db.auth.currentUser == null) {
      if (_unread != 0 && mounted) setState(() => _unread = 0);
      return;
    }
    try {
      final r = await db.from('notifications').select('id').isFilter('read_at', null).limit(99);
      if (mounted) setState(() => _unread = (r as List).length);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (db.auth.currentUser == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Mitteilungen und Anfragen',
      onPressed: () async {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const InboxScreen()));
        _refresh();
      },
      icon: Badge(isLabelVisible: _unread > 0, label: Text('$_unread'), child: const Icon(Icons.notifications_outlined)),
    );
  }
}

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});
  @override
  State<InboxScreen> createState() => _InboxState();
}

class _InboxState extends State<InboxScreen> {
  late Future<List<Map<String, dynamic>>> _notes;
  late Future<List<Map<String, dynamic>>> _reqs;

  @override
  void initState() {
    super.initState();
    _notes = _loadNotes();
    _reqs = _loadReqs();
  }

  Future<List<Map<String, dynamic>>> _loadNotes() async {
    final rows = await db.from('notifications').select().order('created_at', ascending: false).limit(60);
    final list = List<Map<String, dynamic>>.from(rows as List);
    if (list.any((n) => n['read_at'] == null)) {
      try {
        await db.from('notifications').update({'read_at': DateTime.now().toUtc().toIso8601String()}).isFilter('read_at', null);
      } catch (_) {}
    }
    return list;
  }

  Future<List<Map<String, dynamic>>> _loadReqs() async {
    final rows = await db.rpc('my_match_requests');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  void _reloadReqs() => setState(() => _reqs = _loadReqs());

  Future<void> _answer(String id, bool accept) async {
    try {
      await db.rpc('answer_match_request', params: {'p_id': id, 'p_accept': accept});
      if (!mounted) return;
      _msg(accept ? 'Zugesagt. Der Verein wurde benachrichtigt.' : 'Abgelehnt.');
      _reloadReqs();
    } catch (e) {
      if (mounted) _msg(_err(e));
    }
  }

  Future<void> _withdraw(String id) async {
    try {
      await db.rpc('withdraw_match_request', params: {'p_id': id});
      if (mounted) _reloadReqs();
    } catch (e) {
      if (mounted) _msg(_err(e));
    }
  }

  Future<void> _clearNotes() async {
    try {
      await db.from('notifications').delete().eq('user_id', db.auth.currentUser!.id);
      if (mounted) setState(() => _notes = _loadNotes());
    } catch (e) {
      if (mounted) _msg(_err(e));
    }
  }

  Future<void> _calendar(Map<String, dynamic> r) async {
    final d = DateTime.parse('${r['match_date']}');
    String dates;
    final k = r['kickoff'] as String?;
    if (k != null && k.length >= 5) {
      final s = DateTime(d.year, d.month, d.day, int.parse(k.substring(0, 2)), int.parse(k.substring(3, 5)));
      final e = s.add(const Duration(minutes: 105));
      String f(DateTime x) => '${x.year}${_p(x.month)}${_p(x.day)}T${_p(x.hour)}${_p(x.minute)}00';
      dates = '${f(s)}/${f(e)}';
    } else {
      final n = d.add(const Duration(days: 1));
      dates = '${d.year}${_p(d.month)}${_p(d.day)}/${n.year}${_p(n.month)}${_p(n.day)}';
    }
    final uri = Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': 'Spiel: ${r['from_club_name']} gegen ${r['to_club_name']}',
      'dates': dates,
      'details': 'Vereinbart über die Fußball-Börse Deutschland',
      'location': '${r['venue_city'] ?? ''}',
    });
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) _msg('Der Kalender ließ sich nicht öffnen.');
    }
  }

  IconData _icon(String kind) => kind == 'message' ? Icons.chat_bubble_outline : Icons.sports_soccer;

  Widget _notesTab() => FutureBuilder<List<Map<String, dynamic>>>(
        future: _notes,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))]);
          final list = snap.data ?? [];
          return RefreshIndicator(
            onRefresh: () async {
              setState(() => _notes = _loadNotes());
              try {
                await _notes;
              } catch (_) {}
            },
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
              if (list.isEmpty) const InfoBox(title: 'Keine Mitteilungen', body: 'Hier erscheinen neue Nachrichten und Antworten auf deine Spielanfragen.'),
              for (final n in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    accent: n['read_at'] == null ? AppColors.gold : null,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(_icon('${n['kind']}'), color: AppColors.gold),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${n['title']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                          if (n['body'] != null) Text('${n['body']}'),
                          Text(_stamp('${n['created_at']}'), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              if (list.isNotEmpty) TextButton.icon(onPressed: _clearNotes, icon: const Icon(Icons.delete_outline), label: const Text('Alle löschen')),
            ]),
          );
        },
      );

  String _status(String s) => const {'pending': 'Offen', 'accepted': 'Zugesagt', 'declined': 'Abgelehnt', 'withdrawn': 'Zurückgezogen'}[s] ?? s;

  Widget _reqCard(Map<String, dynamic> r) {
    final incoming = r['direction'] == 'in';
    final status = '${r['status']}';
    final k = r['kickoff'] as String?;
    final d = DateTime.parse('${r['match_date']}');
    final when = '${_p(d.day)}.${_p(d.month)}.${d.year}${k != null && k.length >= 5 ? ' · ${k.substring(0, 5)} Uhr' : ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        accent: status == 'accepted' ? AppColors.green : (status == 'pending' ? AppColors.gold : null),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(incoming ? '${r['from_club_name']} fragt an' : 'Anfrage an ${r['to_club_name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            TagChip(_status(status), color: status == 'accepted' ? AppColors.green : (status == 'pending' ? AppColors.gold : AppColors.muted)),
          ]),
          const SizedBox(height: 4),
          Text('$when · ${r['venue_city'] ?? ''}${('${r['team']}').isEmpty ? '' : ' · ${r['team']}'}'),
          if (incoming) Text('Euer Gesuch: ${r['to_club_name']}', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
          if (r['note'] != null && '${r['note']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('"${r['note']}"')),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            if (incoming && status == 'pending') ...[
              FilledButton(onPressed: () => _answer('${r['id']}', true), child: const Text('Zusagen')),
              OutlinedButton(onPressed: () => _answer('${r['id']}', false), child: const Text('Ablehnen')),
            ],
            if (!incoming && status == 'pending') OutlinedButton(onPressed: () => _withdraw('${r['id']}'), child: const Text('Zurückziehen')),
            if (status == 'accepted') OutlinedButton.icon(onPressed: () => _calendar(r), icon: const Icon(Icons.event_available_outlined), label: const Text('Zum Kalender')),
          ]),
        ]),
      ),
    );
  }

  Widget _reqTab() => FutureBuilder<List<Map<String, dynamic>>>(
        future: _reqs,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))]);
          final list = snap.data ?? [];
          final inc = list.where((r) => r['direction'] == 'in').toList();
          final out = list.where((r) => r['direction'] != 'in').toList();
          return RefreshIndicator(
            onRefresh: () async {
              _reloadReqs();
              try {
                await _reqs;
              } catch (_) {}
            },
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
              if (list.isEmpty) const InfoBox(title: 'Keine Anfragen', body: 'Tippe in einem Spielgesuch auf "Spiel anfragen". Anfragen an deine Gesuche erscheinen hier.'),
              if (inc.isNotEmpty) SectionTitle('Anfragen an euch', trailing: '${inc.length}'),
              for (final r in inc) _reqCard(r),
              if (out.isNotEmpty) SectionTitle('Eure Anfragen', trailing: '${out.length}'),
              for (final r in out) _reqCard(r),
            ]),
          );
        },
      );

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(title: const Text('Mitteilungen'), bottom: const TabBar(tabs: [Tab(text: 'Mitteilungen'), Tab(text: 'Anfragen'), Tab(text: 'Merkliste')])),
          body: TabBarView(children: [_notesTab(), _reqTab(), const MerklisteTab()]),
        ),
      );
}
