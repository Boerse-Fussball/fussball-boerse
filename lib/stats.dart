import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'theme.dart';

/// Anonyme Besucherzählung: Es wird nur gezählt, nicht wer die App öffnet.
/// Gespeichert wird lediglich pro Tag und Plattform die Zahl der Aufrufe
/// und der Besucher. Auf dem Gerät merkt sich die App nur das Datum des
/// letzten Zählens.
Future<void> trackVisit() async {
  try {
    final now = DateTime.now();
    final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final prefs = await SharedPreferences.getInstance();
    final isNewToday = prefs.getString('visit_last_day') != today;
    if (isNewToday) await prefs.setString('visit_last_day', today);
    final platform = kIsWeb
        ? 'web'
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => 'android',
            TargetPlatform.iOS => 'ios',
            TargetPlatform.windows => 'windows',
            _ => 'other',
          };
    await db.rpc('track_visit', params: {'p_platform': platform, 'p_new_visitor': isNewToday});
  } catch (_) {}
}

class VisitStatsCard extends StatelessWidget {
  const VisitStatsCard({super.key});

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await db.rpc('admin_visit_stats', params: {'p_days': 14});
    return List<Map<String, dynamic>>.from(rows as List);
  }

  String _label(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}.${p[1]}.' : iso;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
        future: _load(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()));
          }
          if (snap.hasError) return InfoBox(title: 'Besucher', body: friendlyError(snap.error!));
          final rows = snap.data!;
          final today = rows.isNotEmpty && rows.first['day'] == _todayIso() ? rows.first : null;
          final week = rows.take(7);
          final weekVisitors = week.fold<int>(0, (s, r) => s + (r['visitors'] as int));
          final weekOpens = week.fold<int>(0, (s, r) => s + (r['opens'] as int));
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Besucher und Zugriffe', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Row(children: [
                  _big('${today?['visitors'] ?? 0}', 'Besucher heute'),
                  _big('${today?['opens'] ?? 0}', 'Zugriffe heute'),
                  _big('$weekVisitors', 'Besucher 7 Tage'),
                ]),
                const SizedBox(height: 6),
                Text('Zugriffe in den letzten 7 Tagen: $weekOpens. Ein Besucher wird pro Gerät und Tag einmal gezählt, ein Zugriff bei jedem Öffnen der App oder Seite.',
                    style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                const SizedBox(height: 10),
                if (rows.isEmpty) const Text('Noch keine Daten. Die Zählung startet mit dieser Version.'),
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      SizedBox(width: 56, child: Text(_label('${r['day']}'))),
                      Expanded(child: Text('${r['visitors']} Besucher')),
                      Text('${r['opens']} Zugriffe'),
                    ]),
                  ),
              ]),
            ),
          );
        },
      );

  String _todayIso() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  Widget _big(String value, String label) => Expanded(
        child: Column(children: [
          Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
        ]),
      );
}
