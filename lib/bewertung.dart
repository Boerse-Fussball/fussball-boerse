import 'package:flutter/material.dart';

import 'config.dart';
import 'mehr.dart';
import 'messages.dart';
import 'theme.dart';

String _datum(String iso) {
  final t = iso.split('-');
  return t.length == 3 ? '${t[2]}.${t[1]}.${t[0]}' : iso;
}

class _Stars extends StatelessWidget {
  const _Stars({required this.label, required this.value, required this.onChanged});
  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          SizedBox(width: 120, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
          for (var i = 1; i <= 5; i++)
            InkWell(
              onTap: () => onChanged(i),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(i <= value ? Icons.star_rounded : Icons.star_border_rounded, color: AppColors.gold, size: 34),
              ),
            ),
        ]),
      );
}

/// Offene Bewertungen und die eigene Bewertung der Vereine.
class RatingsScreen extends StatefulWidget {
  const RatingsScreen({super.key});
  @override
  State<RatingsScreen> createState() => _RatingsState();
}

class _RatingsData {
  _RatingsData(this.open, this.mine);
  final List<Map<String, dynamic>> open;
  final List<Map<String, dynamic>> mine;
}

class _RatingsState extends State<RatingsScreen> {
  late Future<_RatingsData> _future = _load();
  final Map<String, int> _p = {};
  final Map<String, int> _f = {};
  final Map<String, int> _o = {};
  final Set<String> _busy = {};

  Future<_RatingsData> _load() async {
    if (db.auth.currentUser == null) return _RatingsData([], []);
    final open = await db.rpc('my_rateable_matches');
    final clubs = await myApprovedClubs();
    final mine = <Map<String, dynamic>>[];
    for (final c in clubs) {
      try {
        final r = await db.rpc('club_rating', params: {'p_club': c['id']});
        final l = List<Map<String, dynamic>>.from(r as List);
        mine.add({...c, if (l.isNotEmpty) ...l.first});
      } catch (_) {
        mine.add({...c, 'n': 0});
      }
    }
    return _RatingsData(List<Map<String, dynamic>>.from(open as List), mine);
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _send(Map<String, dynamic> m) async {
    final key = '${m['request_id']}|${m['my_club']}';
    final p = _p[key] ?? 0, f = _f[key] ?? 0, o = _o[key] ?? 0;
    if (p == 0 || f == 0 || o == 0) {
      _msg('Bitte vergib bei allen drei Punkten Sterne.');
      return;
    }
    setState(() => _busy.add(key));
    try {
      await db.rpc('rate_match', params: {'p_request': m['request_id'], 'p_club': m['my_club'], 'p_punctual': p, 'p_fair': f, 'p_organized': o});
      if (!mounted) return;
      _msg('Danke für deine Bewertung!');
      setState(() {
        _busy.remove(key);
        _future = _load();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy.remove(key));
      _msg(friendlyError(e));
    }
  }

  Widget _summary(Map<String, dynamic> c) {
    final n = (c['n'] as num?)?.toInt() ?? 0;
    final seal = c['seal'] == true;
    final String line;
    if (n < 3) {
      line = n == 0 ? 'Noch keine Bewertung. Ab 3 Bewertungen siehst du hier euren Schnitt.' : '$n Bewertung(en). Ab 3 siehst du hier euren Schnitt.';
    } else {
      line = 'Pünktlichkeit ${c['punctual']} · Fairness ${c['fair']} · Organisation ${c['organized']} (von 5, $n Bewertungen)';
    }
    return AppCard(
      accent: seal ? AppColors.gold : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${c['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(line),
        if (seal) const Padding(padding: EdgeInsets.only(top: 6), child: Text('🏅 Verlässlicher Verein', style: TextStyle(fontWeight: FontWeight.w800))),
      ]),
    );
  }

  Widget _openCard(Map<String, dynamic> m) {
    final key = '${m['request_id']}|${m['my_club']}';
    final busy = _busy.contains(key);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${m['other_club_name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        Text('Spiel am ${_datum('${m['match_date']}')} · für ${m['my_club_name']}', style: const TextStyle(color: AppColors.muted)),
        _Stars(label: 'Pünktlichkeit', value: _p[key] ?? 0, onChanged: (v) => setState(() => _p[key] = v)),
        _Stars(label: 'Fairness', value: _f[key] ?? 0, onChanged: (v) => setState(() => _f[key] = v)),
        _Stars(label: 'Organisation', value: _o[key] ?? 0, onChanged: (v) => setState(() => _o[key] = v)),
        const SizedBox(height: 10),
        FilledButton(onPressed: busy ? null : () => _send(m), child: Text(busy ? 'Wird gesendet …' : 'Bewertung abschicken')),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Spiele bewerten')),
        body: FutureBuilder<_RatingsData>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return ListView(padding: const EdgeInsets.all(16), children: [InfoBox(title: 'Laden nicht möglich', body: friendlyError(snap.error!))]);
            final d = snap.data!;
            if (db.auth.currentUser == null) {
              return ListView(padding: const EdgeInsets.all(16), children: const [InfoBox(title: 'Bitte anmelden', body: 'Melde dich im Profil an, um Spiele zu bewerten.')]);
            }
            return ListView(padding: const EdgeInsets.all(16), children: [
              const Text('Nach einem vereinbarten Spiel bewertest du den Gegner mit Sternen für Pünktlichkeit, Fairness und Organisation (Platz, Schiedsrichter, Ablauf). Gute Vereine bekommen ein Siegel auf ihrer Vereinsseite.'),
              const SizedBox(height: 14),
              const Text('Noch zu bewerten', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (d.open.isEmpty)
                const InfoBox(title: 'Nichts offen', body: 'Sobald ein vereinbartes Spiel vorbei ist, kannst du es hier bewerten.')
              else
                for (final m in d.open) _openCard(m),
              if (d.mine.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text('Eure Bewertung', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (final c in d.mine) _summary(c),
              ],
              const SizedBox(height: 8),
              const Text('Bewertet werden nur Pünktlichkeit, Fairness und Organisation, ohne Freitext. Den Schnitt siehst du ab 3 Bewertungen.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ]);
          },
        ),
      );
}
