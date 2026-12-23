import 'sports.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'theme.dart';

/// Postleitzahl-Koordinaten (Quelle: GeoNames, CC BY 4.0) und die Umkreis-Einstellung.
/// Die eigene Postleitzahl bleibt nur auf diesem Gerät.
class Geo {
  static Map<String, List<double>>? _table;
  static String? myPlz;
  static double? radiusKm;

  static Future<void> init() async {
    await load();
    try {
      final p = await SharedPreferences.getInstance();
      myPlz = p.getString('my_plz');
      final r = p.getDouble('radius_km');
      radiusKm = (r == null || r <= 0) ? null : r;
    } catch (_) {}
  }

  static Future<void> load() async {
    if (_table != null) return;
    final raw = await rootBundle.loadString('assets/data/plz.csv');
    final map = <String, List<double>>{};
    for (final line in raw.split('\n')) {
      final p = line.trim().split(',');
      if (p.length != 3) continue;
      final la = double.tryParse(p[1]);
      final lo = double.tryParse(p[2]);
      if (la != null && lo != null) map[p[0]] = [la, lo];
    }
    _table = map;
  }

  static List<double>? coords(String? plz) {
    final t = _table;
    if (t == null || plz == null) return null;
    return t[plz.trim()];
  }

  static double? distanceKm(String? a, String? b) {
    final x = coords(a);
    final y = coords(b);
    if (x == null || y == null) return null;
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(y[0] - x[0]);
    final dLon = rad(y[1] - x[1]);
    final h = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(x[0])) * math.cos(rad(y[0])) * math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.sqrt(h.toDouble()));
  }

  static Future<void> set(String plz, double? radius) async {
    myPlz = plz;
    radiusKm = radius;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('my_plz', plz);
      await p.setDouble('radius_km', radius ?? 0);
    } catch (_) {}
  }

  static Future<void> clear() async {
    myPlz = null;
    radiusKm = null;
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove('my_plz');
      await p.remove('radius_km');
    } catch (_) {}
  }
}

Future<bool> showLocationDialog(BuildContext context) async {
  await Geo.load();
  if (!context.mounted) return false;
  final ctrl = TextEditingController(text: Geo.myPlz ?? '');
  double radius = Geo.radiusKm ?? 50;
  bool limit = Geo.radiusKm != null;
  String? error;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: const Text('Mein Standort'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Gib deine Postleitzahl ein. Sie wird nur auf diesem Gerät gespeichert und nicht an den Server gesendet.'),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              maxLength: 5,
              decoration: InputDecoration(labelText: 'Postleitzahl', errorText: error, border: const OutlineInputBorder()),
            ),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Umkreis begrenzen'), value: limit, onChanged: (v) => setS(() => limit = v)),
            if (limit) ...[
              Text('Umkreis: ${radius.round()} km', style: const TextStyle(fontWeight: FontWeight.w700)),
              Slider(value: radius, min: 5, max: 300, divisions: 59, label: '${radius.round()} km', onChanged: (v) => setS(() => radius = v)),
            ],
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          if (Geo.myPlz != null)
            TextButton(
              onPressed: () async {
                await Geo.clear();
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Zurücksetzen'),
            ),
          FilledButton(
            onPressed: () async {
              final p = ctrl.text.trim();
              if (Geo.coords(p) == null) {
                setS(() => error = 'Diese Postleitzahl kenne ich nicht.');
                return;
              }
              await Geo.set(p, limit ? radius : null);
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Speichern'),
          ),
        ],
      ),
    ),
  );
  return ok == true;
}

class _NearClub {
  _NearClub(this.name, this.city, this.plz, this.state, this.km);
  final String name, city, plz, state;
  final double? km;
}

class NearbyClubsScreen extends StatefulWidget {
  const NearbyClubsScreen({super.key});
  @override
  State<NearbyClubsScreen> createState() => _NearbyClubsScreenState();
}

class _NearbyClubsScreenState extends State<NearbyClubsScreen> {
  late Future<List<_NearClub>> _future;
  int _withoutPlz = 0;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<_NearClub>> _load() async {
    await Geo.load();
    final rows = await db.from('clubs').select('name, city, postal_code, federal_state, sport').eq('status', 'approved');
    final out = <_NearClub>[];
    var missing = 0;
    for (final r in (rows as List)) {
      if (!sportMatches('${r['sport'] ?? 'Fußball'}')) continue;
      final plz = '${r['postal_code'] ?? ''}'.trim();
      final km = Geo.myPlz == null ? null : Geo.distanceKm(Geo.myPlz, plz);
      if (Geo.myPlz != null && km == null) {
        missing++;
        continue;
      }
      if (km != null && Geo.radiusKm != null && km > Geo.radiusKm!) continue;
      out.add(_NearClub('${r['name']}', '${r['city']}', plz, '${r['federal_state']}', km));
    }
    out.sort((a, b) => (a.km ?? 0).compareTo(b.km ?? 0));
    _withoutPlz = missing;
    return out;
  }

  Future<void> _changeLocation() async {
    final changed = await showLocationDialog(context);
    if (changed && mounted) setState(() => _future = _load());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Vereine in der Nähe'), actions: [IconButton(onPressed: _changeLocation, icon: const Icon(Icons.my_location), tooltip: 'Standort ändern')]),
        body: FutureBuilder<List<_NearClub>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) return const Padding(padding: EdgeInsets.all(16), child: InfoBox(title: 'Laden nicht möglich', body: 'Die Vereine konnten nicht geladen werden.'));
            final list = snap.data ?? <_NearClub>[];
            final header = Geo.myPlz == null
                ? 'Lege deinen Standort fest, um die Entfernung zu sehen.'
                : 'Standort ${Geo.myPlz} · ${Geo.radiusKm == null ? 'ohne Umkreis' : 'Umkreis ${Geo.radiusKm!.round()} km'}';
            return ListView(padding: const EdgeInsets.all(16), children: [
              AppCard(
                onTap: _changeLocation,
                child: Row(children: [
                  const Icon(Icons.my_location),
                  const SizedBox(width: 12),
                  Expanded(child: Text(header, style: const TextStyle(fontWeight: FontWeight.w700))),
                  const Icon(Icons.edit_outlined, size: 18),
                ]),
              ),
              SectionTitle('Freigegebene Vereine', trailing: '${list.length}'),
              if (list.isEmpty) const InfoBox(title: 'Keine Vereine gefunden', body: 'Vergrößere den Umkreis oder ändere deinen Standort.'),
              for (final c in list)
                AppCard(
                  child: Row(children: [
                    Crest(c.name),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        Text('${c.plz} ${c.city} · ${c.state}', style: const TextStyle(color: AppColors.muted, fontSize: 13.5)),
                      ]),
                    ),
                    if (c.km != null) TagChip('${c.km!.round()} km', color: AppColors.neonCyan),
                  ]),
                ),
              if (_withoutPlz > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('$_withoutPlz Vereine ohne Postleitzahl werden bei der Umkreissuche nicht angezeigt.', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                ),
            ]);
          },
        ),
      );
}
