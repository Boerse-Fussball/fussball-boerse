import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const _gelb = Color(0xFFFFE23B);

class _Sec {
  final String icon, title;
  final List<String> lines;
  const _Sec(this.icon, this.title, this.lines);
}

const _secs = <_Sec>[
  _Sec('🏅', 'Sportart wählen', [
    'Oben in der Leiste wechselst du die Sportart. Es gibt 20 Sportarten, nicht nur Fußball.',
    'Du kannst auch nach links und rechts wischen, um die Sportart zu wechseln.',
    'Alle Gesuche, Transfers und Plätze passen sich der gewählten Sportart an.',
  ]),
  _Sec('⚽', 'Spielgesuche', [
    'Auf der Startseite findest du Gesuche anderer Vereine: Gegner für Testspiele, Spielverlegungen, freie Termine.',
    'Mit dem Button „Spiel anbieten“ unten erstellst du selbst ein Gesuch.',
    'Mit Postleitzahl und Umkreis findest du Vereine in deiner Nähe.',
    'Eigene Gesuche kannst du später bearbeiten oder löschen.',
  ]),
  _Sec('🤝', 'Spiel anfragen und Glocke', [
    'Im Gesuch tippst du auf „Spiel anfragen“. Der andere Verein bekommt eine Mitteilung und kann zusagen oder ablehnen.',
    'Die Glocke oben rechts zeigt neue Anfragen, Antworten und Erinnerungen.',
    'Nach einer Zusage kannst du den Termin direkt in deinen Kalender eintragen.',
    'Mit dem Merkzeichen speicherst du Gesuche auf deiner Merkliste (in der Glocke).',
  ]),
  _Sec('🔁', 'Transfers', [
    'Spieler und Trainer suchen einen Verein, Vereine suchen Spieler oder Trainer.',
    'Im Reiter „Transfers“ siehst du alle Gesuche und kannst eigene einstellen.',
    'Kontakt läuft über den Chat der App.',
  ]),
  _Sec('🛡️', 'Verein anlegen und verwalten', [
    'Im Reiter „Verein“ legst du deinen Verein an. Du kannst sofort loslegen, die Plattform schaut nachträglich drüber.',
    'Dort pflegst du Mannschaften, Ansprechpartner und Vereinsdaten.',
    'Mit dem Schalter „Öffentliche Vereinsseite“ bekommt dein Verein eine eigene Seite im Netz.',
  ]),
  _Sec('🏟️', 'Platzbörse', [
    'Vereine können Plätze anbieten, zum Beispiel Kunstrasen, mit Stundenpreis.',
    'Der Belegungskalender zeigt grün = frei und rot = belegt.',
    'Preise sind nur Angaben der Vereine. Bezahlt wird nicht über die App.',
  ]),
  _Sec('🏆', 'Hallen-Events', [
    'Hallenturniere und Hallen-Testspiele verabreden, mit Bild und Beschreibung.',
  ]),
  _Sec('🙋', 'Aushilfen', [
    'Schiedsrichter, Helfer oder Spieler für ein Spiel suchen oder anbieten.',
    'Auf der Startseite findest du die Karte „Aushilfen“.',
  ]),
  _Sec('🎯', 'Tippspiel', [
    '1. und 2. Bundesliga tippen, im Ranking gegeneinander antreten.',
    'Eigene Tipprunden mit Freunden oder dem Verein.',
    'Es geht nur um Punkte und Ehre, nie um Geld oder Preise.',
  ]),
  _Sec('📊', 'Spieltag und Ergebnisse', [
    'Unter „Spieltag und mehr“ auf der Startseite tragen Vereine ihre Spielergebnisse ein.',
    'Alle sehen die Ergebnisse aus der Region für die gewählte Sportart.',
  ]),
  _Sec('🚗', 'Mitfahrbörse', [
    'Plätze für Auswärtsspiele anbieten oder eine Mitfahrt suchen.',
    'Die Absprache läuft über den Chat. Bitte keine Privatadressen eintragen.',
  ]),
  _Sec('🧑‍🎓', 'Spielerprofil', [
    'Lege ein Profil mit Position und bisherigen Vereinen an. Es ist nur sichtbar, wenn du es freigibst.',
    'Unter „Spieler finden“ suchen Vereine nach Spielern. Unter 18 Jahren nur mit Zustimmung der Eltern.',
  ]),
  _Sec('🗓️', 'Turnier-Spielplan', [
    'Bei einem Hallen-Event mit mindestens zwei angemeldeten Vereinen erzeugst du mit einem Tipp einen Spielplan „jeder gegen jeden“ mit Uhrzeiten.',
  ]),
  _Sec('⭐', 'Spiele bewerten', [
    'Nach einem vereinbarten Spiel bewertest du den Gegner unter „Spieltag und mehr“ mit Sternen für Pünktlichkeit, Fairness und Organisation (Platz, Schiedsrichter, Ablauf). Das geht erst nach dem Spieltag und nur einmal je Spiel.',
    'Ab drei Bewertungen siehst du den Schnitt. Vereine mit Schnitt 4,5 oder besser in allen drei Punkten bekommen das Siegel „Verlässlicher Verein“ auf ihrer Vereinsseite.',
  ]),
  _Sec('🎖️', 'Meine Erfolge', [
    'Unter „Spieltag und mehr“ → „Meine Erfolge“ siehst du deine Stufe (Neuling, Stammspieler, Kapitän, Vereinslegende, Ehrenmitglied) und deine Abzeichen. Punkte gibt es für echte Aktionen: Profil anlegen, Testspiele bestätigen, Spiele bewerten, tippen, Fahrten, Aushilfen, Hallen und Plätze einstellen und für lange Mitgliedschaft.',
    'Es gibt nur Ehre, keine Preise und kein Geld. Nur du siehst deine Erfolge.',
  ]),
  _Sec('💶', 'Förderfinder', [
    'Unter „Spieltag und mehr“ → „Förderfinder“ findest du Zuschüsse und Stiftungen für Sportvereine von Bund, Ländern, Sportbünden und Stiftungen. Wähle dein Bundesland und den Zweck, zum Beispiel Sportstätten, Jugend oder Ehrenamt.',
    'Jede Karte hat einen Link zur offiziellen Stelle. Die Angaben sind ohne Gewähr, Fristen und Bedingungen prüfst du bitte beim Geber.',
  ]),
  _Sec('📅', 'Ligen und Spielpläne', [
    'Unter „Spieltag und mehr“ → „Ligen und Spielpläne“ siehst du Fußball-Ligen mit Spielplan und Tabelle. Jeder kann nachschauen, wann welche Mannschaft spielt.',
    'Mitglieder eines bestätigten Vereins tragen mit „Spiel eintragen“ ihre Spiele ein und tippen später auf das Spiel, um das Ergebnis zu melden. Die Tabelle rechnet sich daraus von allein. Alle Angaben stammen von den Vereinen, ohne Gewähr.',
  ]),
  _Sec('📲', 'App laden', [
    'Alle Apps findest du auf der Download-Seite. Tippe oben auf „Hilfe“ und dann auf „App laden und aktualisieren“. Neue Versionen installierst du einfach über die alte App. Bald gibt es die App auch offiziell im Store.',
  ]),
  _Sec('🏆', 'Aktivste Vereine', [
    'Auf der Startseite stehen die drei aktivsten Vereine der letzten 30 Tage.',
  ]),
  _Sec('📋', 'Wechsel-Ratgeber', [
    'Fristen, Abmeldung und Vorlagen für den Vereinswechsel.',
  ]),
  _Sec('💬', 'Nachrichten', [
    'Im Reiter „Nachrichten“ schreibst du direkt mit anderen Vereinen.',
  ]),
  _Sec('📣', 'Teilen und Plakat', [
    'Gesuche kannst du teilen und als Plakat mit QR-Code ausgeben.',
  ]),
  _Sec('🔔', 'Benachrichtigungen aufs Handy', [
    'Auf Android bekommst du neue Meldungen aus der Glocke auch als Benachrichtigung aufs Handy, selbst wenn die App geschlossen ist. Beim ersten Anmelden fragt dein Handy, ob das erlaubt ist. Tippe auf „Zulassen“.',
    'Kommt nichts an? Öffne die Handy-Einstellungen, dann „Apps“, „Fußball-Börse“ und „Akku“ und stelle auf „Nicht eingeschränkt“. Prüfe auch, dass Benachrichtigungen für die App eingeschaltet sind.',
  ]),
  _Sec('📰', 'Fußball-Ticker', [
    'Auf der Startseite läuft unten ein Band mit aktuellen Schlagzeilen aus dem Sport. Tippe auf eine Meldung, um sie bei der Quelle zu lesen.',
  ]),
  _Sec('❓', 'Hilfe', [
    'Oben auf der Startseite findest du den gelben Hilfe-Knopf. Tippe darauf, dann siehst du zwei Punkte: die Anleitung und „App laden und aktualisieren“. Der zweite führt zur Download-Seite mit der neuesten App. Die App wird bald auch offiziell im Store erhältlich sein. Die ausführliche Anleitung gibt es auch im Browser.',
  ]),
  _Sec('🎄', 'Jahreszeiten', [
    'Je nach Jahreszeit gibt es eine kleine Dekoration: leichter Schnee im Winter, Sonnenschein im Sommer, kleine Blätter im Herbst und zu Weihnachten eine kleine Deko in den Ecken. Du kannst alles ganz normal bedienen. Wenn bei dir „Animationen entfernen“ eingeschaltet ist, bleibt die App ruhig.',
  ]),
  _Sec('👤', 'Profil', [
    'Im Reiter „Profil“ findest du Impressum, Datenschutz und kannst dein Konto löschen.',
  ]),
];

bool _hinweisGezeigt = false;

bool _weihnachtszeit() {
  final d = DateTime.now();
  return (d.month == 12 && d.day < 31) || (d.month == 1 && d.day > 1 && d.day <= 6);
}

/// Kleine Weihnachtsmütze für den Hilfe-Ball.
class _MuetzePainter extends CustomPainter {
  const _MuetzePainter();
  @override
  void paint(Canvas canvas, Size s) {
    final rot = Paint()..color = const Color(0xFFD62828);
    final weiss = Paint()..color = Colors.white;
    final p = Path()
      ..moveTo(0, s.height)
      ..quadraticBezierTo(s.width * 0.15, s.height * 0.1, s.width * 0.85, s.height * 0.12)
      ..lineTo(s.width, s.height)
      ..close();
    canvas.drawPath(p, rot);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-1, s.height - 3.2, s.width + 2, 3.6), const Radius.circular(2)), weiss);
    canvas.drawCircle(Offset(s.width * 0.85, s.height * 0.12), 2.6, weiss);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Gelber Ball-Button für die Leiste oben.
class HelpButton extends StatelessWidget {
  const HelpButton({super.key});

  static void hinweisEinmal(BuildContext context) {
    if (_hinweisGezeigt) return;
    _hinweisGezeigt = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        content: const Text('⚽ Neu: Die komplette Anleitung findest du oben beim gelben Ball-Button.'),
        action: SnackBarAction(
          label: 'Öffnen',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AnleitungScreen())),
        ),
      ));
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Tooltip(
          message: 'Anleitung',
          child: Material(
            color: _gelb,
            shape: const StadiumBorder(),
            child: PopupMenuButton<int>(
              tooltip: '',
              offset: const Offset(0, 44),
              onSelected: (v) {
                if (v == 0) {
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AnleitungScreen()));
                } else {
                  launchUrl(Uri.parse('https://boerse-fussball.github.io/fussball-boerse/#download'), mode: LaunchMode.externalApplication);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 0, child: Text('📖  Anleitung')),
                PopupMenuItem(value: 1, child: Text('📲  App laden und aktualisieren\nBald offiziell im Store erhältlich', style: TextStyle(height: 1.3))),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Stack(clipBehavior: Clip.none, children: [
                    const Text('⚽', style: TextStyle(fontSize: 18)),
                    if (_weihnachtszeit())
                      Positioned(top: -9, left: -2, child: Transform.rotate(angle: -0.25, child: const CustomPaint(size: Size(16, 12), painter: _MuetzePainter()))),
                  ]),
                  SizedBox(width: 4),
                  Text('Hilfe', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          ),
        ),
      );
}

class AnleitungScreen extends StatelessWidget {
  const AnleitungScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Anleitung')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
          children: [
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'Das kannst du mit der Fußball-Börse machen. Tippe auf einen Punkt, um ihn aufzuklappen. Alles ist kostenlos, es gibt keine Bezahlfunktion.',
              ),
            ),
            for (final s in _secs)
              Card(
                child: ExpansionTile(
                  leading: Text(s.icon, style: const TextStyle(fontSize: 24)),
                  title: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final l in s.lines)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('•  '),
                          Expanded(child: Text(l)),
                        ]),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => launchUrl(Uri.parse('https://boerse-fussball.github.io/fussball-boerse/anleitung.html'), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Ausführliche Anleitung im Browser'),
            ),
          ],
        ),
      );
}
