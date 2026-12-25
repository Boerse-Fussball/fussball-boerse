import 'package:flutter/material.dart';

import 'config.dart';
import 'messages.dart';
import 'theme.dart';

/// Stufen und Abzeichen. Alles wird in der Datenbank aus echten Aktionen berechnet.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});
  @override
  State<AchievementsScreen> createState() => _AchievementsState();
}

class _AchievementsState extends State<AchievementsScreen> {
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() async {
    final r = await db.rpc('my_achievements');
    return Map<String, dynamic>.from(r as Map);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Meine Erfolge')),
        body: db.auth.currentUser == null
            ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Melde dich an, um deine Erfolge zu sehen.')))
            : RefreshIndicator(
                onRefresh: () async {
                  setState(() => _future = _load());
                  await _future;
                },
                child: FutureBuilder<Map<String, dynamic>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return ListView(padding: const EdgeInsets.all(16), children: [Text(friendlyError(snap.error!))]);
                    }
                    return _body(snap.data!);
                  },
                ),
              ),
      );

  Widget _body(Map<String, dynamic> d) {
    final pts = (d['points'] as num).toInt();
    final from = (d['level_from'] as num).toInt();
    final nextAt = (d['next_at'] as num?)?.toInt();
    final lvl = (d['level'] as num).toInt();
    final badges = List<Map<String, dynamic>>.from((d['badges'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
    final done = badges.where((b) => b['done'] == true).length;
    final progress = nextAt == null ? 1.0 : ((pts - from) / (nextAt - from)).clamp(0.0, 1.0);
    const icons = ['🌱', '⚽', '🎖️', '🏅', '👑'];
    return ListView(padding: const EdgeInsets.all(16), children: [
      AppCard(
        accent: AppColors.gold,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(icons[(lvl - 1).clamp(0, 4)], style: const TextStyle(fontSize: 40)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${d['level_name']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                Text('$pts Punkte · $done von ${badges.length} Abzeichen'),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: progress, minHeight: 12, color: AppColors.gold),
          ),
          const SizedBox(height: 6),
          Text(nextAt == null ? 'Höchste Stufe erreicht. Danke für deine Treue!' : 'Noch ${nextAt - pts} Punkte bis „${d['next_name']}“'),
        ]),
      ),
      const SizedBox(height: 14),
      const Text('Abzeichen', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      for (final b in badges)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Opacity(
            opacity: b['done'] == true ? 1 : 0.6,
            child: AppCard(
              child: Row(children: [
                Text(b['done'] == true ? '${b['emoji']}' : '🔒', style: const TextStyle(fontSize: 30)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${b['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    Text('${b['desc']}'),
                    if (b['done'] != true && (b['target'] as num) > 1) ...[
                      const SizedBox(height: 6),
                      LinearProgressIndicator(value: ((b['cur'] as num) / (b['target'] as num)).toDouble().clamp(0.0, 1.0), minHeight: 6),
                      Text('${b['cur']} von ${b['target']}', style: const TextStyle(fontSize: 12)),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
        ),
      const SizedBox(height: 8),
      const InfoBox(title: 'So sammelst du Punkte', body: 'Du bekommst Punkte für: Profil anlegen, Testspiele bestätigen, Spiele bewerten, tippen, Fahrten, Aushilfen, Hallen und Plätze einstellen und lange dabei sein. Es gibt nur Ehre, keine Preise und kein Geld. Nur du siehst deine Erfolge.'),
    ]);
  }
}
