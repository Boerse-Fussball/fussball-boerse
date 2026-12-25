import 'package:flutter/material.dart';

import 'config.dart';
import 'theme.dart';

String _p(int x) => x.toString().padLeft(2, '0');

class SaveOfferButton extends StatefulWidget {
  const SaveOfferButton({super.key, required this.postId});
  final String postId;
  @override
  State<SaveOfferButton> createState() => _SaveState();
}

class _SaveState extends State<SaveOfferButton> {
  bool _saved = false;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) {
      if (mounted) setState(() => _busy = false);
      return;
    }
    try {
      final r = await db.from('merkliste').select('post_id').eq('post_id', widget.postId).limit(1);
      if (mounted) {
        setState(() {
          _saved = (r as List).isNotEmpty;
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle() async {
    final messenger = ScaffoldMessenger.of(context);
    if (db.auth.currentUser == null) {
      messenger.showSnackBar(const SnackBar(content: Text('Melde dich im Profil an, um Gesuche zu merken.')));
      return;
    }
    setState(() => _busy = true);
    try {
      if (_saved) {
        await db.from('merkliste').delete().eq('post_id', widget.postId);
      } else {
        await db.from('merkliste').insert({'post_id': widget.postId});
      }
      if (mounted) {
        setState(() {
          _saved = !_saved;
          _busy = false;
        });
      }
      messenger.showSnackBar(SnackBar(content: Text(_saved ? 'Gemerkt. Du findest es unter der Glocke bei Merkliste.' : 'Von der Merkliste entfernt.')));
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: _busy ? null : _toggle,
        icon: Icon(_saved ? Icons.bookmark : Icons.bookmark_border),
        label: Text(_saved ? 'Gemerkt' : 'Merken'),
      );
}

class MerklisteTab extends StatefulWidget {
  const MerklisteTab({super.key});
  @override
  State<MerklisteTab> createState() => _MerklisteState();
}

class _MerklisteState extends State<MerklisteTab> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await db
        .from('merkliste')
        .select('post_id, created_at, match_posts(kind, match_date, kickoff, venue_city, status, clubs(name), teams(name, age_group))')
        .order('created_at', ascending: false)
        .limit(100);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> _remove(String id) async {
    try {
      await db.from('merkliste').delete().eq('post_id', id);
      if (mounted) setState(() => _future = _load());
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  static const _labels = {'opponent_needed': 'Gegner gesucht', 'match_offered': 'Spiel angeboten', 'reschedule_contact': 'Spielverlegung'};

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))]);
          final list = snap.data ?? [];
          return RefreshIndicator(
            onRefresh: () async {
              setState(() => _future = _load());
              try {
                await _future;
              } catch (_) {}
            },
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 40), children: [
              if (list.isEmpty) const InfoBox(title: 'Merkliste leer', body: 'Tippe in einem Gesuch auf Merken. Dann findest du es hier wieder.'),
              for (final r in list) _card(r),
            ]),
          );
        },
      );

  Widget _card(Map<String, dynamic> r) {
    final p = r['match_posts'] as Map?;
    final id = '${r['post_id']}';
    if (p == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(child: Row(children: [
          const Expanded(child: Text('Dieses Gesuch ist nicht mehr verfügbar.')),
          IconButton(onPressed: () => _remove(id), icon: const Icon(Icons.delete_outline)),
        ])),
      );
    }
    final d = '${p['match_date']}'.split('-');
    final k = p['kickoff'] as String?;
    final team = p['teams'] as Map?;
    final open = p['status'] == 'open';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        accent: open ? AppColors.gold : null,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.bookmark, color: AppColors.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${(p['clubs'] as Map?)?['name'] ?? 'Verein'}', style: const TextStyle(fontWeight: FontWeight.w800)),
              Text('${_labels['${p['kind']}'] ?? 'Gesuch'} · ${d[2]}.${d[1]}.${d[0]}${k != null && k.length >= 5 ? ' · ${k.substring(0, 5)} Uhr' : ''}'),
              if (team != null || p['venue_city'] != null) Text('${team != null ? '${team['name']} (${team['age_group']})' : ''}${team != null && p['venue_city'] != null ? ' · ' : ''}${p['venue_city'] ?? ''}'),
              if (!open) const Text('Nicht mehr offen', style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ]),
          ),
          IconButton(tooltip: 'Entfernen', onPressed: () => _remove(id), icon: const Icon(Icons.delete_outline)),
        ]),
      ),
    );
  }
}
