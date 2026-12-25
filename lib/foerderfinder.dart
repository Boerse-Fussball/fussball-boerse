import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'theme.dart';

class _Foerder {
  const _Foerder({required this.titel, required this.geber, required this.land, required this.zwecke, required this.text, required this.frist, required this.url});
  final String titel, geber, land, text, frist, url;
  final List<String> zwecke;
}

const _laender = ['Baden-Württemberg', 'Bayern', 'Berlin', 'Brandenburg', 'Bremen', 'Hamburg', 'Hessen', 'Mecklenburg-Vorpommern', 'Niedersachsen', 'Nordrhein-Westfalen', 'Rheinland-Pfalz', 'Saarland', 'Sachsen', 'Sachsen-Anhalt', 'Schleswig-Holstein', 'Thüringen'];
const _zwecke = ['Sportstätten', 'Jugend', 'Ehrenamt', 'Inklusion', 'Betrieb', 'Sponsoring', 'Allgemein'];

const _daten = <_Foerder>[
  _Foerder(titel: 'Bundesprogramm „Sanierung kommunaler Sportstätten“', geber: 'Bund (BMWSB, BBSR)', land: 'Bund', zwecke: ['Sportstätten'], text: 'Große Sanierungsprojekte bei Sportstätten. Anträge stellen die Kommunen, Vereine haben keinen direkten Zugang. Sprich deine Gemeinde an, wenn eure Anlage der Kommune gehört. Die Mindestfördersumme ist hoch.', frist: 'Projektaufrufe mit festen Fristen', url: 'https://www.foerderdatenbank.de/FDB/Content/DE/Foerderprogramm/Bund/BMWSB/bundesprogramm-sanierung-kommunaler-sportstaetten.html'),
  _Foerder(titel: 'Mikroförderprogramm der Stiftung für Engagement und Ehrenamt', geber: 'Deutsche Stiftung für Engagement und Ehrenamt (DSEE)', land: 'Bund', zwecke: ['Ehrenamt', 'Betrieb'], text: 'Kleine Zuschüsse für ehrenamtlich getragene Organisationen in strukturschwachen und ländlichen Regionen, zum Beispiel für Mitgliedergewinnung oder eine bessere Webseite.', frist: 'Laufend, bitte aktuellen Stand prüfen', url: 'https://www.d-s-e-e.de'),
  _Foerder(titel: 'Förderdatenbank des Bundes', geber: 'Bund, Länder und EU', land: 'Bund', zwecke: ['Allgemein'], text: 'Die offizielle Suche nach Förderprogrammen. Filtere nach Kultur, Medien und Sport und nach deinem Bundesland.', frist: 'Je nach Programm', url: 'https://www.foerderdatenbank.de'),
  _Foerder(titel: 'DFB-Stiftung Egidius Braun', geber: 'DFB-Stiftung', land: 'Bund', zwecke: ['Jugend', 'Ehrenamt', 'Inklusion'], text: 'Unterstützt Fußballvereine bei Jugend, Integration und Ehrenamt. Es gibt wechselnde Programme, zum Beispiel die Fußball-Ferien-Freizeiten für Jugendmannschaften.', frist: 'Je nach Ausschreibung', url: 'https://www.egidius-braun.de'),
  _Foerder(titel: 'Aktion Mensch Förderfinder', geber: 'Aktion Mensch', land: 'Bund', zwecke: ['Inklusion', 'Sportstätten'], text: 'Zuschüsse für Inklusion und Barrierefreiheit, auch im Sport, bis hin zu kleinen Mikroförderungen. Der Förder-Check zeigt, was zu deinem Verein passt.', frist: 'Je nach Förderangebot', url: 'https://www.aktion-mensch.de/foerderung/antrag/foerderfinder'),
  _Foerder(titel: 'Förderfonds des Deutschen Kinderhilfswerks', geber: 'Deutsches Kinderhilfswerk', land: 'Bund', zwecke: ['Jugend'], text: 'Projekte für Kinder und Jugendliche, zum Beispiel „Ankommen im Sport“. Kleinere Vereine ohne Dachverband werden bei manchen Fonds bevorzugt.', frist: 'Je nach Fonds', url: 'https://www.dkhw.de/foerderung/vorlagen-und-richtlinien/'),
  _Foerder(titel: 'Sporthilfsmittel für Kinder und Jugendliche mit Behinderung', geber: 'Deutscher Behindertensportverband mit Stiftung RTL', land: 'Bund', zwecke: ['Inklusion', 'Jugend'], text: 'Zuschüsse für Sportgeräte und Hilfsmittel, damit Kinder mit Behinderung im Verein Sport treiben können.', frist: 'Laufend, nach den Förderrichtlinien', url: 'https://www.dbs-npc.de/foerderung-sporthilfsmittel.html'),
  _Foerder(titel: 'Leitfaden: Sponsoring für Vereine', geber: 'DFB', land: 'Bund', zwecke: ['Sponsoring'], text: 'Zehn Phasen vom Angebot bis zur Betreuung der Sponsoren. Hilft dir, Firmen vor Ort passend anzusprechen.', frist: 'Keine Frist', url: 'https://www.dfb.de/news/detail/die-zehn-phasen-des-sponsorings-fuer-vereine-212359'),
  _Foerder(titel: 'Vereinspauschale', geber: 'Freistaat Bayern, über den BLSV', land: 'Bayern', zwecke: ['Betrieb'], text: 'Pauschale Förderung des Sportbetriebs, die sich nach den Mitgliedereinheiten richtet. Ohne Rechtsanspruch, im Rahmen der Haushaltsmittel.', frist: 'Jährlich, Antrag nach den Sportförderrichtlinien', url: 'https://www.freistaat.bayern/dokumente/leistung/701753732518'),
  _Foerder(titel: 'Sportförderrichtlinie Sachsen', geber: 'Freistaat Sachsen', land: 'Sachsen', zwecke: ['Betrieb', 'Sportstätten', 'Jugend'], text: 'Förderung von Breitensport, Nachwuchs und Sportstätten im Freistaat. Auch Teilhabe von Menschen mit Behinderung. Ein Rechtsanspruch besteht nicht.', frist: 'Siehe Richtlinie und Landessportbund Sachsen', url: 'https://www.revosax.sachsen.de/vorschrift/18030'),
  _Foerder(titel: 'Moderne Sportstätte Nordrhein-Westfalen', geber: 'Land NRW', land: 'Nordrhein-Westfalen', zwecke: ['Sportstätten'], text: 'Das NRW-Programm für Modernisierung, Sanierung und Neubau von vereinseigenen Sportstätten, mit 200 Millionen Euro Förderung.', frist: 'Siehe Programmseite', url: 'https://land.nrw/pressemitteilung/moderne-sportstaette-nordrhein-westfalen-200-millionen-euro-foerderung-fuer'),
  _Foerder(titel: '„2.000 x 1.000 Euro für das Engagement“', geber: 'Land NRW', land: 'Nordrhein-Westfalen', zwecke: ['Ehrenamt'], text: 'Kleine Zuschüsse für bürgerschaftliches Engagement, jedes Jahr mit einem Schwerpunktthema. 2026 ging es um Digitalisierung im Ehrenamt.', frist: 'Jährlich, Thema und Frist prüfen', url: 'https://www.stadt-koeln.de/leben-in-koeln/soziales/ehrenamt/nrw-foerderprogramm-2000-x-1000-euro-fuer-das-engagement'),
  _Foerder(titel: 'Kommunaler Sportstättenbau', geber: 'Land Baden-Württemberg', land: 'Baden-Württemberg', zwecke: ['Sportstätten'], text: 'Land fördert Bau und Sanierung kommunaler Sportstätten, die Schulen und Vereine nutzen. Antragsteller sind die Gemeinden.', frist: 'Siehe Regierungspräsidium', url: 'https://rp.baden-wuerttemberg.de/fr/themen/wirtschaft/foerderungen/fb37/sportstaettenbau-kommunal/'),
  _Foerder(titel: 'Förderrichtlinien des Württembergischen Landessportbunds', geber: 'WLSB', land: 'Baden-Württemberg', zwecke: ['Betrieb', 'Inklusion', 'Jugend'], text: 'Zuschüsse des WLSB für Vereine, zum Beispiel für Inklusion im und durch Sport. Pro Maßnahme gilt nur ein Förderweg.', frist: 'Jährliche Fristen, siehe WLSB', url: 'https://www.wlsb.de'),
  _Foerder(titel: 'Zuschüsse des Badischen Sportbunds', geber: 'Badischer Sportbund', land: 'Baden-Württemberg', zwecke: ['Inklusion', 'Betrieb'], text: 'Zuschüsse für Vereine in Baden, zum Beispiel „Inklusion im und durch Sport“.', frist: 'Siehe Antragsformulare', url: 'https://www.badischer-sportbund.de'),
  _Foerder(titel: 'Kommunalprogramm SportInvest', geber: 'Stadt Bremen', land: 'Bremen', zwecke: ['Sportstätten'], text: 'Investitionsmittel für Sportvereine in der Stadt Bremen für Sanierung, Klimaschutz und Bauinstandsetzung, ausgelegt für 2026 und 2027.', frist: 'Siehe Förderrichtlinie', url: 'https://www.sportamt.bremen.de'),
  _Foerder(titel: 'Kostenfreie Nutzung öffentlicher Sportanlagen', geber: 'Land Berlin', land: 'Berlin', zwecke: ['Betrieb', 'Sportstätten'], text: 'Anerkannt förderungswürdige Vereine können die öffentlichen Sportanlagen kostenfrei nutzen. Das ist die größte Förderung des Landes für den organisierten Sport.', frist: 'Anerkennung auf Antrag', url: 'https://www.berlin.de/sen/inneres/sportmetropole-berlin/sportfoerderung/sport-im-verein/sport-im-verein-1301140.php'),
  _Foerder(titel: 'Sportförderrichtlinie Rheinland-Pfalz', geber: 'Land Rheinland-Pfalz, über den Landessportbund', land: 'Rheinland-Pfalz', zwecke: ['Betrieb', 'Sportstätten'], text: 'Das Land fördert über den Landessportbund. Vereine erhalten die Mittel über ihre Sportorganisation. Frag bei deinem Sportbund nach den Details.', frist: 'Über den Landessportbund', url: 'https://www.foerderdatenbank.de/FDB/Content/DE/Foerderprogramm/Land/Rheinland-Pfalz/sportfoerderrichtlinie.html'),
  _Foerder(titel: 'Förderprogramme des Landessportbunds Niedersachsen', geber: 'LandesSportBund Niedersachsen', land: 'Niedersachsen', zwecke: ['Betrieb', 'Jugend', 'Ehrenamt'], text: 'Der Jahresflyer 2026 zeigt alle Programme der Sportjugend und des LandesSportBundes auf einen Blick, zum Beispiel den Schutz vor sexualisierter Gewalt im Verein.', frist: 'Je nach Programm', url: 'https://www.lsb-niedersachsen.de'),
];

/// Förderfinder: Programme von Bund, Ländern, Sportbünden und Stiftungen. Stand Dezember 2026.
class FoerderfinderScreen extends StatefulWidget {
  const FoerderfinderScreen({super.key});
  @override
  State<FoerderfinderScreen> createState() => _FoerderfinderState();
}

class _FoerderfinderState extends State<FoerderfinderScreen> {
  String _land = 'Alle Bundesländer';
  String _zweck = 'Alle';

  Future<void> _open(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Die Seite konnte nicht geöffnet werden.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final liste = _daten.where((d) {
      final landOk = _land == 'Alle Bundesländer' || d.land == 'Bund' || d.land == _land;
      final zweckOk = _zweck == 'Alle' || d.zwecke.contains(_zweck) || d.zwecke.contains('Allgemein');
      return landOk && zweckOk;
    }).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Förderfinder')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const InfoBox(
          title: 'Förder- und Sponsorenfinder',
          body: 'Programme für Sportvereine von Bund, Ländern, Sportbünden und Stiftungen, mit Link zur offiziellen Stelle. Stand Dezember 2026, ohne Gewähr. Fristen und Bedingungen ändern sich, bitte immer beim Geber prüfen.',
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _land,
          decoration: const InputDecoration(labelText: 'Bundesland'),
          items: [for (final l in ['Alle Bundesländer', ..._laender]) DropdownMenuItem(value: l, child: Text(l))],
          onChanged: (v) => setState(() => _land = v ?? _land),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final z in ['Alle', ..._zwecke])
            ChoiceChip(label: Text(z), selected: _zweck == z, onSelected: (_) => setState(() => _zweck = z)),
        ]),
        const SizedBox(height: 10),
        Text('${liste.length} Programme'),
        const SizedBox(height: 6),
        for (final d in liste)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.titel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('${d.geber} · ${d.land == 'Bund' ? 'bundesweit' : d.land}', style: const TextStyle(fontSize: 12.5)),
                const SizedBox(height: 6),
                Text(d.text),
                const SizedBox(height: 6),
                Text('Frist: ${d.frist}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(onPressed: () => _open(d.url), icon: const Icon(Icons.open_in_new, size: 18), label: const Text('Zur offiziellen Seite')),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 6),
        const Text('Tipp: Frag auch bei deiner Stadt oder Gemeinde und bei eurem Landessportbund nach Zuschüssen für Vereine. Dazu kommt oft ein Sponsor aus der Nachbarschaft.'),
      ]),
    );
  }
}
