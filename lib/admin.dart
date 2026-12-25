import 'package:flutter/material.dart';

import 'config.dart';
import 'overview.dart';
import 'stats.dart';
import 'theme.dart';

class _AdminData {
  _AdminData(this.clubs, this.reports);
  final List<Map<String, dynamic>> clubs;
  final List<Map<String, dynamic>> reports;
}

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late Future<_AdminData> _future;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_AdminData> _load() async {
    final clubs = await db.rpc('admin_list_clubs', params: {'filter_status': null});
    final reports = await db.from('reports').select('id, target_type, target_id, reason, created_at').order('created_at', ascending: false).limit(50);
    return _AdminData(List<Map<String, dynamic>>.from(clubs as List), List<Map<String, dynamic>>.from(reports as List));
  }

  void _refresh() => setState(() => _future = _load());

  Future<void> _review(String id, String decision) async {
    try {
      await db.rpc('review_club', params: {'target_club': id, 'decision': decision});
      if (!mounted) return;
      _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> _suspend(Map<String, dynamic> c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Verein sperren?'),
        content: Text('"${c['name']}" kann dann keine Gesuche mehr einstellen und keine Nachrichten senden. Seine Gesuche sind für andere nicht mehr sichtbar. Du kannst die Sperre jederzeit aufheben.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sperren')),
        ],
      ),
    );
    if (ok == true) await _review('${c['id']}', 'suspended');
  }

  bool _matches(Map<String, dynamic> c) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return '${c['name']} ${c['city']} ${c['federal_state']} ${c['submitter_email'] ?? ''}'.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Administration')),
        body: RefreshIndicator(
          onRefresh: () async {
            _refresh();
            try {
              await _future;
            } catch (_) {}
          },
          child: FutureBuilder<_AdminData>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return ListView(padding: const EdgeInsets.all(16), children: [
                  InfoBox(title: 'Kein Zugriff', body: friendlyError(snap.error!)),
                ]);
              }
              final data = snap.data!;
              final all = data.clubs.where(_matches).toList();
              final suspended = all.where((c) => c['status'] == 'suspended').toList();
              final active = all.where((c) => c['status'] == 'approved' || c['status'] == 'pending').toList();
              final rejected = all.where((c) => c['status'] == 'rejected').toList();
              return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
                const AdminOverviewCard(),
                const SizedBox(height: 12),
                const VisitStatsCard(),
                const SizedBox(height: 12),
                const InfoBox(title: 'Nachträgliche Kontrolle', body: 'Neue Vereine sind sofort aktiv. Hier siehst du alle Vereine, die neuesten zuerst. Bei Problemen kannst du einen Verein sperren und später wieder freigeben.'),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Verein, Ort oder E-Mail suchen', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 16),
                if (suspended.isNotEmpty) ...[
                  Text('Gesperrt (${suspended.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  for (final c in suspended) _clubCard(c),
                  const SizedBox(height: 14),
                ],
                Text('Aktive Vereine (${active.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (active.isEmpty) const InfoBox(title: 'Keine Vereine', body: 'Es gibt keinen passenden aktiven Verein.'),
                for (final c in active) _clubCard(c),
                if (rejected.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Abgelehnt (${rejected.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  for (final c in rejected) _clubCard(c),
                ],
                const SizedBox(height: 20),
                Text('Meldungen (${data.reports.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (data.reports.isEmpty) const InfoBox(title: 'Keine Meldungen', body: 'Bisher hat niemand Inhalte gemeldet.'),
                for (final r in data.reports) _reportCard(r),
              ]);
            },
          ),
        ),
      );

  Widget _clubCard(Map<String, dynamic> c) {
    final status = '${c['status']}';
    final date = '${c['created_at']}'.split('T').first;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 4),
        Text('${c['city']} · ${c['federal_state']} · angelegt $date'),
        if (c['association'] != null) Text('Verband: ${c['association']}'),
        if (c['website'] != null) Text('Web: ${c['website']}'),
        const SizedBox(height: 6),
        Text('Angelegt von: ${c['submitter_name'] ?? '-'} (${c['submitter_email'] ?? '-'})', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (status == 'suspended')
            FilledButton(onPressed: () => _review('${c['id']}', 'approved'), child: const Text('Sperre aufheben'))
          else if (status == 'rejected')
            FilledButton(onPressed: () => _review('${c['id']}', 'approved'), child: const Text('Freigeben'))
          else
            OutlinedButton.icon(onPressed: () => _suspend(c), icon: const Icon(Icons.block), label: const Text('Sperren')),
        ]),
      ]),
      ),
    );
  }

  Widget _reportCard(Map<String, dynamic> r) {
    final date = '${r['created_at']}'.split('T').first;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: const Icon(Icons.flag_outlined),
        title: Text('${r['reason']}'),
        subtitle: Text('${r['target_type']} · ${r['target_id']} · $date'),
      ),
    );
  }
}
