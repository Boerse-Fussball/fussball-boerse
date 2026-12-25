import 'package:flutter/material.dart';

import 'config.dart';
import 'theme.dart';

class AdminOverviewCard extends StatelessWidget {
  const AdminOverviewCard({super.key});

  Future<Map<String, dynamic>> _load() async {
    final r = await db.rpc('admin_overview');
    return Map<String, dynamic>.from(r as Map);
  }

  int _n(dynamic m, String k) => m is Map && m[k] != null ? (m[k] as num).toInt() : 0;

  Widget _tile(String value, String label) => SizedBox(
        width: 104,
        child: Column(children: [
          Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
        ]),
      );

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _load(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()));
          if (snap.hasError) return InfoBox(title: 'Übersicht', body: friendlyError(snap.error!));
          final j = snap.data!;
          final days = List<Map<String, dynamic>>.from((j['posts_per_day'] as List?) ?? []);
          final maxN = days.fold<int>(1, (m, d) => (d['n'] as num).toInt() > m ? (d['n'] as num).toInt() : m);
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Übersicht', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Wrap(runSpacing: 12, children: [
                  _tile('${(j['users'] as num?)?.toInt() ?? 0}', 'Nutzer'),
                  _tile('${_n(j['clubs'], 'approved')}', 'Vereine freigegeben'),
                  _tile('${_n(j['clubs'], 'pending')}', 'Vereine wartend'),
                  _tile('${_n(j['posts'], 'open')}', 'Offene Gesuche'),
                  _tile('${_n(j['posts'], 'matched')}', 'Vergebene Gesuche'),
                  _tile('${_n(j['requests'], 'pending')}', 'Anfragen offen'),
                  _tile('${_n(j['requests'], 'accepted')}', 'Anfragen zugesagt'),
                  _tile('${(j['aushilfen_open'] as num?)?.toInt() ?? 0}', 'Aushilfen offen'),
                  _tile('${(j['tip_rounds'] as num?)?.toInt() ?? 0}', 'Tipprunden'),
                  _tile('${(j['tip_members'] as num?)?.toInt() ?? 0}', 'Tipper'),
                ]),
                const SizedBox(height: 14),
                const Text('Neue Gesuche pro Tag (14 Tage)', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                SizedBox(
                  height: 90,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final d in days)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                            Text('${d['n']}', style: const TextStyle(fontSize: 10)),
                            Container(height: 4 + 56.0 * (d['n'] as num).toInt() / maxN, decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(3))),
                            Text('${d['day']}'.substring(8), style: const TextStyle(fontSize: 10, color: AppColors.muted)),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
          );
        },
      );
}
