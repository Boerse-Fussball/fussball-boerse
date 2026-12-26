import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'theme.dart';

/// Nummer dieses Baus. Wird beim Bauen gesetzt (--dart-define=BUILD_NR=...).
/// Bei 0 ist die Prüfung aus: Web-App (immer aktuell) und Play-Store-Paket
/// (dort liefert der Play Store die Updates).
const _buildNr = int.fromEnvironment('BUILD_NR');

const _releasesApi = 'https://api.github.com/repos/Boerse-Fussball/fussball-boerse/releases?per_page=30';

class AppUpdate {
  const AppUpdate(this.nr, this.url);
  final int nr;
  final String url;
}

/// Sucht in der Liste der Veröffentlichungen die neueste für diese Plattform.
/// Liefert nur dann etwas, wenn sie neuer ist als [current] und die Datei schon bereitliegt.
AppUpdate? newestUpdate(List<dynamic> releases, {required String prefix, required String fileEnding, required int current}) {
  AppUpdate? best;
  for (final r in releases) {
    if (r is! Map || r['draft'] == true) continue;
    final tag = '${r['tag_name']}';
    if (!tag.startsWith('$prefix-')) continue;
    final nr = int.tryParse(tag.substring(prefix.length + 1));
    if (nr == null || nr <= current || (best != null && nr <= best.nr)) continue;
    for (final a in (r['assets'] as List?) ?? const []) {
      if (a is Map && '${a['name']}'.endsWith(fileEnding) && a['state'] == 'uploaded') {
        best = AppUpdate(nr, '${a['browser_download_url']}');
      }
    }
  }
  return best;
}

Future<AppUpdate?> _fetchUpdate() async {
  if (kIsWeb || _buildNr == 0) return null;
  final (String, String)? target = switch (defaultTargetPlatform) {
    TargetPlatform.android => ('build', '.apk'),
    TargetPlatform.windows => ('windows', '.zip'),
    TargetPlatform.iOS => ('ios', '.ipa'),
    _ => null,
  };
  if (target == null) return null;
  try {
    final res = await http.get(Uri.parse(_releasesApi), headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) return null;
    return newestUpdate(jsonDecode(res.body) as List<dynamic>, prefix: target.$1, fileEnding: target.$2, current: _buildNr);
  } catch (_) {
    return null; // Ohne Internet wird später erneut geprüft.
  }
}

/// Hinweisband auf neue Versionen. Prüft beim Start und wenn die App wieder geöffnet wird.
/// Je neuer Version erscheint zusätzlich einmal ein Fenster.
class UpdateBanner extends StatefulWidget {
  const UpdateBanner({super.key});
  @override
  State<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends State<UpdateBanner> {
  static AppUpdate? _update;
  static DateTime? _lastCheck;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _check);
    _check();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final now = DateTime.now();
    if (_lastCheck != null && now.difference(_lastCheck!) < const Duration(hours: 1)) return;
    _lastCheck = now;
    final u = await _fetchUpdate();
    if (u == null || !mounted) return;
    setState(() => _update = u);
    final prefs = await SharedPreferences.getInstance();
    if ((prefs.getInt('update_gezeigt') ?? 0) >= u.nr || !mounted) return;
    await prefs.setInt('update_gezeigt', u.nr);
    if (mounted) await _showInfo(u);
  }

  String get _howTo => switch (defaultTargetPlatform) {
        TargetPlatform.android => 'Tippe nach dem Herunterladen auf die Datei und dann auf „Installieren“. Die neue Version kommt einfach über die alte, deine Anmeldung bleibt erhalten.',
        TargetPlatform.windows => 'Schließe nach dem Herunterladen die App, entpacke die ZIP-Datei und starte die App aus dem neuen Ordner.',
        _ => 'Installiere die Datei auf demselben Weg wie beim ersten Mal.',
      };

  Future<void> _download(AppUpdate u) async {
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(u.url), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Der Download konnte nicht geöffnet werden. Nutze oben „Hilfe“ und dann „App laden und aktualisieren“.')));
    }
  }

  Future<void> _showInfo(AppUpdate u) async {
    final load = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Neue Version verfügbar'),
        content: Text('Es gibt ein Update für die Fußball-Börse. $_howTo'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Später')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Jetzt laden')),
        ],
      ),
    );
    if (load == true) await _download(u);
  }

  @override
  Widget build(BuildContext context) {
    final u = _update;
    if (u == null) return const SizedBox.shrink();
    return Material(
      color: AppColors.green,
      child: InkWell(
        onTap: () => _showInfo(u),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(children: [
            Icon(Icons.system_update, color: Colors.white, size: 20),
            SizedBox(width: 10),
            Expanded(child: Text('Neue Version verfügbar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
            Text('Laden', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }
}
