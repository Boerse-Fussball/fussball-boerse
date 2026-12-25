import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

const siteUrl = 'https://boerse-fussball.github.io/fussball-boerse/';

/// Link zur Länderseite mit den aktuellen Testspiel-Gesuchen. Für andere
/// Sportarten oder unbekannte Länder führt der Link zur Startseite.
String regionUrl(String state, {bool football = true}) {
  if (!football || state.trim().isEmpty) return siteUrl;
  final slug = state.trim().toLowerCase().replaceAll('ä', 'ae').replaceAll('ö', 'oe').replaceAll('ü', 'ue').replaceAll('ß', 'ss').replaceAll(' ', '-');
  const known = {
    'baden-wuerttemberg', 'bayern', 'berlin', 'brandenburg', 'bremen', 'hamburg', 'hessen', 'mecklenburg-vorpommern', 'niedersachsen',
    'nordrhein-westfalen', 'rheinland-pfalz', 'saarland', 'sachsen', 'sachsen-anhalt', 'schleswig-holstein', 'thueringen',
  };
  return known.contains(slug) ? '${siteUrl}testspiele-$slug.html' : siteUrl;
}

class ShareButtons extends StatelessWidget {
  const ShareButtons({super.key, required this.text});
  final String text;

  Future<void> _whatsapp(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final ok = await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
      if (!ok) throw Exception('nicht geöffnet');
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      messenger.showSnackBar(const SnackBar(content: Text('WhatsApp ließ sich nicht öffnen. Der Text ist kopiert, du kannst ihn einfügen.')));
    }
  }

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(const SnackBar(content: Text('Text und Link sind kopiert.')));
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _whatsapp(context),
            icon: const Icon(Icons.share_outlined),
            label: const Text('Teilen'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _copy(context),
            icon: const Icon(Icons.copy_outlined),
            label: const Text('Kopieren'),
          ),
        ),
      ]);
}
