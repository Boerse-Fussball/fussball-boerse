import 'package:flutter/material.dart';

import 'config.dart';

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

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_AdminData> _load() async {
    final clubs = await db.rpc('admin_list_clubs', params: {'filter_status': 'pending'});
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
              return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
                Text('Offene Vereinsanträge (${data.clubs.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                if (data.clubs.isEmpty) const InfoBox(title: 'Alles erledigt', body: 'Es gibt keine offenen Anträge.'),
                for (final c in data.clubs) _clubCard(c),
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

  Widget _clubCard(Map<String, dynamic> c) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 4),
            Text('${c['city']} · ${c['federal_state']}'),
            if (c['association'] != null) Text('Verband: ${c['association']}'),
            if (c['website'] != null) Text('Web: ${c['website']}'),
            const SizedBox(height: 6),
            Text('Antragsteller: ${c['submitter_name'] ?? '-'} (${c['submitter_email'] ?? '-'})', style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => _review('${c['id']}', 'rejected'), child: const Text('Ablehnen')),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => _review('${c['id']}', 'approved'), child: const Text('Freigeben')),
            ]),
          ]),
        ),
      );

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
