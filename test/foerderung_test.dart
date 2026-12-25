import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fussball_boerse_deutschland/foerderung.dart';

void main() {
  final weihnachten = DateTime(2026, 12, 25);

  test('Fristen: bestätigt, fortgeschrieben und laufend', () {
    FoerderProgramm p(String t) => foerderProgramme.firstWhere((x) => x.titel == t);
    final a = naechsteFrist(p('Breitensportentwicklung'), weihnachten)!;
    expect(tageBis(a.datum, weihnachten), 37);
    expect(a.sicher, isTrue);
    expect(naechsteFrist(p('Breitensportentwicklung'), DateTime(2027, 1, 31))!.sicher, isTrue);
    final b = naechsteFrist(p('Wir für Sachsen'), weihnachten)!;
    expect(b.datum, DateTime.utc(2027, 10, 31));
    expect(b.sicher, isFalse);
    expect(naechsteFrist(p('Sportstättenförderung'), weihnachten), isNull);
  });

  test('Auswahl nach Land und Zweck', () {
    final s = passendeProgramme('Sachsen', null, weihnachten);
    expect(s.length, 7);
    expect(s.first.titel, 'Breitensportentwicklung');
    expect(passendeProgramme('Bayern', null, weihnachten).single.land, isNull);
    for (final z in foerderZwecke) {
      expect(passendeProgramme('Sachsen', z, weihnachten), isNotEmpty);
    }
  });

  test('Schätzung und Euro-Eingabe', () {
    final g = foerderProgramme.firstWhere((x) => x.titel.startsWith('Erwerb'));
    expect(schaetzung(g, 3000), 'Bei 3.000 € Kosten bis zu etwa 1.500 €.');
    expect(schaetzung(g, 500), contains('mindestens 1.000 €'));
    expect(leseEuro('3.000,50 €'), 3000);
    expect(leseEuro(''), isNull);
  });

  testWidgets('Liste, Detail und Text lassen sich auf dem Handy bedienen', (t) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: FoerderScreen(now: weihnachten)));
    await t.tap(find.text('Geräte'));
    await t.enterText(find.byType(TextField), '3000');
    await t.pumpAndSettle();
    expect(find.text('Bei 3.000 € Kosten bis zu etwa 1.500 €.'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Erwerb eines Großsportgerätes'), 100, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Erwerb eines Großsportgerätes'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Begründung vorbereiten'), 150, scrollable: find.byType(Scrollable).last);
    await t.pumpAndSettle();
    await t.tap(find.text('Begründung vorbereiten'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Verein'), 'SV Beispiel');
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.textContaining('SV Beispiel aus'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('3.000 €'), findsWidgets);
  });
}
