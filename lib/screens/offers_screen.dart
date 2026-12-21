import 'package:flutter/material.dart';

import '../supabase_client.dart';

class Offer {
  Offer.fromMap(Map<String, dynamic> m)
      : kind = m['kind'] as String,
        date = m['match_date'] as String,
        city = m['venue_city'] as String,
        state = m['federal_state'] as String,
        notes = (m['notes'] as String?) ?? '',
        clubName = ((m['clubs'] as Map?)?['name'] as String?) ?? 'Verein',
        teamName = ((m['teams'] as Map?)?['name'] as String?) ?? '';
  final String kind, date, city, state, notes, clubName, teamName;

  String get kindLabel => kind == 'opponent_needed' ? 'Gegner gesucht' : 'Spiel angeboten';
  String get dateDe {
    final p = date.split('-');
    return p.length == 3 ? '${p[2]}.${p[1]}.${p[0]}' : date;
  }
}

class OffersScreen extends StatefulWidget {
  const OffersScreen({super.key});
  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  late Future<List<Offer>> _future = _load();
  String _query = '';
  String _kind = 'Alle';

  Future<List<Offer>> _load() async {
    final rows = await db
        .from('match_posts')
        .select('kind, match_date, venue_city, federal_state, notes, clubs(name), teams(name)')
        .eq('status', 'open')
        .gte('match_date', DateTime.now().toIso8601String().substring(0, 10))
        .order('match_date')
        .limit(200);
    return rows.map<Offer>((r) => Offer.fromMap(r)).toList();
  }

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  List<Offer> _filter(List<Offer> all) => all.where((o) {
        final t = '${o.clubName} ${o.teamName} ${o.city} ${o.state} ${o.notes}'.toLowerCase();
        final okKind = _kind == 'Alle' || o.kindLabel == _kind;
        return okKind && t.contains(_query.toLowerCase());
      }).toList();

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Spielgesuche in ganz Deutschland', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: 'Verein, Ort oder Bundesland',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: ['Alle', 'Gegner gesucht', 'Spiel angeboten']
              .map((k) => ChoiceChip(label: Text(k), selected: _kind == k, onSelected: (_) => setState(() => _kind = k)))
              .toList(),
        ),
        const SizedBox(height: 16),
        FutureBuilder<List<Offer>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
            }
            if (snap.hasError) {
              return const Padding(padding: EdgeInsets.all(24), child: Text('Die Gesuche konnten nicht geladen werden. Bitte ziehe zum Aktualisieren nach unten.'));
            }
            final list = _filter(snap.data ?? []);
            if (list.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Noch keine Gesuche vorhanden. Freigegebene Vereine können unter „Mein Verein“ Spiele einstellen.'),
              );
            }
            return Column(children: list.map(_card).toList());
          },
        ),
      ]),
    );
  }

  Widget _card(Offer o) => Card(
        color: Colors.white,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(o.clubName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: o.kind == 'opponent_needed' ? const Color(0xFFE6F4EC) : const Color(0xFFEAF0FA),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(o.kindLabel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: o.kind == 'opponent_needed' ? const Color(0xFF087A45) : const Color(0xFF345B91))),
              ),
            ]),
            const SizedBox(height: 8),
            Text('${o.teamName} · ${o.city}, ${o.state}'),
            const SizedBox(height: 4),
            Text('Termin: ${o.dateDe}'),
            if (o.notes.isNotEmpty) ...[const SizedBox(height: 8), Text(o.notes)],
          ]),
        ),
      );
}
