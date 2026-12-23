import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const allSports = 'Alle Sportarten';
const sportList = [
  'Fußball', 'Handball', 'Basketball', 'Volleyball', 'Beachvolleyball', 'Tischtennis', 'Tennis', 'Badminton', 'Hockey', 'Eishockey',
  'Rugby', 'American Football', 'Baseball', 'Futsal', 'Floorball', 'Wasserball', 'Kegeln', 'Schach', 'Darts', 'Squash',
];

IconData sportIcon(String s) {
  switch (s) {
    case 'Fußball':
    case 'Futsal':
      return Icons.sports_soccer;
    case 'Handball':
      return Icons.sports_handball;
    case 'Basketball':
      return Icons.sports_basketball;
    case 'Volleyball':
    case 'Beachvolleyball':
      return Icons.sports_volleyball;
    case 'Tischtennis':
    case 'Tennis':
      return Icons.sports_tennis;
    case 'Hockey':
    case 'Eishockey':
    case 'Floorball':
      return Icons.sports_hockey;
    case 'Rugby':
      return Icons.sports_rugby;
    case 'American Football':
      return Icons.sports_football;
    case 'Baseball':
      return Icons.sports_baseball;
    case 'Wasserball':
      return Icons.pool;
    case 'Kegeln':
      return Icons.sports_score;
    case 'Schach':
      return Icons.grid_view;
    case 'Darts':
      return Icons.gps_fixed;
    case allSports:
      return Icons.apps;
    default:
      return Icons.sports;
  }
}

/// Die gewählte Sportart gilt für alle Listen der App (Gegner, Transfermarkt, Plätze, Events, Vereine).
final ValueNotifier<String> sportNotifier = ValueNotifier<String>(allSports);

Future<void> loadSport() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString('sport');
    if (s != null && (s == allSports || sportList.contains(s))) sportNotifier.value = s;
  } catch (_) {}
}

Future<void> setSport(String s) async {
  sportNotifier.value = s;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sport', s);
  } catch (_) {}
}

bool sportMatches(String sport) => sportNotifier.value == allSports || sportNotifier.value == sport;

String sportOfClub(dynamic clubs) => clubs is Map && clubs['sport'] != null ? '${clubs['sport']}' : 'Fußball';

/// Sportart für neue Einträge: die gewählte, sonst Fußball.
String defaultSport() => sportNotifier.value == allSports ? 'Fußball' : sportNotifier.value;

List<String> positionsFor(String sport) {
  switch (sport) {
    case 'Handball':
      return ['Torwart', 'Rückraum', 'Kreisläufer', 'Außen', 'Egal'];
    case 'Basketball':
      return ['Guard', 'Forward', 'Center', 'Egal'];
    case 'Volleyball':
      return ['Zuspieler', 'Angreifer', 'Libero', 'Mittelblocker', 'Egal'];
    case 'Beachvolleyball':
      return ['Abwehr', 'Block', 'Egal'];
    case 'Baseball':
      return ['Pitcher', 'Catcher', 'Infield', 'Outfield', 'Egal'];
    case 'Rugby':
      return ['Stürmer', 'Hintermann', 'Egal'];
    case 'American Football':
      return ['Offense', 'Defense', 'Special Teams', 'Egal'];
    case 'Eishockey':
      return ['Torwart', 'Verteidigung', 'Sturm', 'Egal'];
    case 'Tischtennis':
    case 'Tennis':
    case 'Badminton':
    case 'Squash':
    case 'Kegeln':
    case 'Schach':
    case 'Darts':
      return ['Einzelspieler', 'Doppel/Team', 'Egal'];
    default:
      return ['Torwart', 'Abwehr', 'Mittelfeld', 'Angriff', 'Egal'];
  }
}

Future<String?> pickSport(BuildContext context, {bool withAll = true}) => showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Sportart'),
        children: [
          for (final s in [if (withAll) allSports, ...sportList])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, s),
              child: Row(children: [Icon(sportIcon(s), size: 22), const SizedBox(width: 12), Text(s, style: TextStyle(fontWeight: s == sportNotifier.value ? FontWeight.w900 : FontWeight.w500))]),
            ),
        ],
      ),
    );

/// Auswahl-Chip für die Sportart; ändert die Sportart in der ganzen App.
class SportFilterChip extends StatelessWidget {
  const SportFilterChip({super.key, this.onChanged});
  final VoidCallback? onChanged;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: sportNotifier,
        builder: (context, sport, _) => ActionChip(
          avatar: Icon(sportIcon(sport), size: 18),
          label: Text(sport, style: const TextStyle(fontWeight: FontWeight.w800)),
          onPressed: () async {
            final s = await pickSport(context);
            if (s != null) {
              await setSport(s);
              onChanged?.call();
            }
          },
        ),
      );
}
