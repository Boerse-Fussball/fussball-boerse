import 'package:flutter/material.dart';
import 'theme.dart';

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

/// Die gewählte Sportart gilt für alle Listen der App. Beim Start ist es immer Fußball.
final ValueNotifier<String> sportNotifier = ValueNotifier<String>('Fußball');

Future<void> loadSport() async {}

Future<void> setSport(String s) async {
  sportNotifier.value = s;
}

/// Wechselt zur nächsten (1) oder vorherigen (-1) Sportart; nach der letzten folgt wieder die erste.
void cycleSport(int delta) {
  final i = sportList.indexOf(sportNotifier.value);
  final next = ((i < 0 ? 0 : i) + delta + sportList.length) % sportList.length;
  sportNotifier.value = sportList[next];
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

Future<String?> pickSport(BuildContext context, {bool withAll = false}) => showDialog<String>(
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


/// Kopfzeile der App: „<SPORTART>-BÖRSE DEUTSCHLAND“ mit Pfeilen und Wischgeste zum Wechseln der Sportart.
class SportHeader extends StatelessWidget {
  const SportHeader({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: sportNotifier,
        builder: (context, sport, _) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v < -200) {
              cycleSport(1);
            } else if (v > 200) {
              cycleSport(-1);
            }
          },
          child: Row(children: [
            IconButton(visualDensity: VisualDensity.compact, tooltip: 'Vorherige Sportart', onPressed: () => cycleSport(-1), icon: const Icon(Icons.chevron_left, size: 30)),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: Row(key: ValueKey<String>(sport), children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: isDark(context) ? [AppColors.neon, AppColors.neonCyan] : const [AppColors.green, AppColors.lawn])),
                    child: Icon(sportIcon(sport), color: isDark(context) ? Colors.black : Colors.white, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text('${sport.toUpperCase()}-BÖRSE', maxLines: 1, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: .6, height: 1.05)),
                      ),
                      Text('DEUTSCHLAND', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 2.2, color: accent(context))),
                    ]),
                  ),
                ]),
              ),
            ),
            IconButton(visualDensity: VisualDensity.compact, tooltip: 'Nächste Sportart', onPressed: () => cycleSport(1), icon: const Icon(Icons.chevron_right, size: 30)),
          ]),
        ),
      );
}
