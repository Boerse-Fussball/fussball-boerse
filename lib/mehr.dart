import 'package:flutter/material.dart';

import 'config.dart';
import 'bewertung.dart';
import 'erfolge.dart';
import 'ergebnisse.dart';
import 'foerderfinder.dart';
import 'liga.dart';
import 'mitfahren.dart';
import 'spielerprofil.dart';
import 'theme.dart';

String zwei(int x) => x.toString().padLeft(2, '0');

/// Alle bestätigten Vereine des angemeldeten Nutzers.
Future<List<Map<String, dynamic>>> myApprovedClubs() async {
  final uid = db.auth.currentUser?.id;
  if (uid == null) return [];
  final rows = await db.from('club_memberships').select('club_id, clubs(name, city, sport, status)').eq('user_id', uid);
  final list = <Map<String, dynamic>>[];
  for (final r in rows as List) {
    final c = r['clubs'];
    if (c is Map && c['status'] == 'approved') {
      list.add({'id': '${r['club_id']}', 'name': '${c['name']}', 'city': '${c['city'] ?? ''}', 'sport': '${c['sport'] ?? 'Fußball'}'});
    }
  }
  return list;
}

class MehrEntryCard extends StatelessWidget {
  const MehrEntryCard({super.key});
  @override
  Widget build(BuildContext context) => AppCard(
        accent: AppColors.gold,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MehrScreen())),
        child: const Row(children: [
          Icon(Icons.scoreboard_outlined, color: AppColors.gold, size: 30),
          SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Spieltag und mehr', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              Text('Ergebnisse, Mitfahrbörse, Spielerprofile und Turnier-Spielplan.'),
            ]),
          ),
          Icon(Icons.chevron_right),
        ]),
      );
}

class MehrScreen extends StatelessWidget {
  const MehrScreen({super.key});

  Widget _tile(BuildContext context, IconData icon, String title, String sub, Widget page) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)),
          child: Row(children: [
            Icon(icon, color: AppColors.gold, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text(sub),
              ]),
            ),
            const Icon(Icons.chevron_right),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Spieltag und mehr')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          _tile(context, Icons.scoreboard_outlined, 'Ergebnisse', 'Spielergebnisse aus der Region, von den Vereinen selbst eingetragen.', const ResultsScreen()),
          _tile(context, Icons.table_chart_outlined, 'Ligen und Spielpläne', 'Fußball-Ligen mit Spielplan und Tabelle: wann spielt wer? Die Vereine tragen die Spiele selbst ein.', const LigaScreen()),
          _tile(context, Icons.directions_car_outlined, 'Mitfahrbörse', 'Fahrgemeinschaften zu Auswärtsspielen anbieten oder suchen.', const RidesScreen()),
          _tile(context, Icons.person_search_outlined, 'Spieler finden', 'Spieler, die einen Verein suchen und ihr Profil freigegeben haben.', const PlayerSearchScreen()),
          _tile(context, Icons.star_rate_rounded, 'Spiele bewerten', 'Pünktlichkeit, Fairness und Organisation des Gegners nach dem Spiel bewerten. Gute Vereine bekommen ein Siegel.', const RatingsScreen()),
          _tile(context, Icons.emoji_events_outlined, 'Meine Erfolge', 'Stufen und Abzeichen für Aktivität und lange Mitgliedschaft. Nur Ehre, keine Preise.', const AchievementsScreen()),
          _tile(context, Icons.volunteer_activism_outlined, 'Förderfinder', 'Zuschüsse und Stiftungen für Vereine, nach Bundesland und Zweck, mit Link zur offiziellen Stelle.', const FoerderfinderScreen()),
          _tile(context, Icons.badge_outlined, 'Mein Spielerprofil', 'Position, bisherige Vereine und Verfügbarkeit, nur sichtbar wenn du es freigibst.', const MyPlayerProfileScreen()),
        ]),
      );
}

/// Die aktivsten Vereine der letzten 30 Tage.
class ClubOfMonthCard extends StatefulWidget {
  const ClubOfMonthCard({super.key});
  @override
  State<ClubOfMonthCard> createState() => _ClubOfMonthState();
}

class _ClubOfMonthState extends State<ClubOfMonthCard> {
  late final Future<List<Map<String, dynamic>>> _f = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    try {
      final r = await db.rpc('club_of_month');
      return List<Map<String, dynamic>>.from(r as List);
    } catch (_) {
      return [];
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
        future: _f,
        builder: (context, snap) {
          final rows = snap.data ?? [];
          if (rows.isEmpty) return const SizedBox.shrink();
          const medals = ['🥇', '🥈', '🥉'];
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: AppCard(
              accent: AppColors.gold,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('🏆 Aktivste Vereine des Monats', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (var i = 0; i < rows.length && i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('${medals[i]}  ${rows[i]['name']} · ${rows[i]['city']} (${rows[i]['sport']})', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                const Text('Gezählt werden Gesuche, Ergebnisse, Events und Aushilfen der letzten 30 Tage.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ]),
            ),
          );
        },
      );
}
