import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme.dart';

// Diese beiden Werte sind für Apps gedacht und dürfen im Code stehen.
// Der Zugriff wird durch die Datenbankregeln (Row Level Security) geschützt.
const supabaseUrl = 'https://xgbpskqkyplaewyxvpoz.supabase.co';
const supabaseAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InhnYnBza3FreXBsYWV3eXh2cG96Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTc4NDY1MDQsImV4cCI6MjExMzQyMjUwNH0.UsLPicoa99RYJDgcIIDeATW2UmlSfxPWGIAcqf-PUDM';

SupabaseClient get db => Supabase.instance.client;

const bundeslaender = [
  'Baden-Württemberg',
  'Bayern',
  'Berlin',
  'Brandenburg',
  'Bremen',
  'Hamburg',
  'Hessen',
  'Mecklenburg-Vorpommern',
  'Niedersachsen',
  'Nordrhein-Westfalen',
  'Rheinland-Pfalz',
  'Saarland',
  'Sachsen',
  'Sachsen-Anhalt',
  'Schleswig-Holstein',
  'Thüringen',
];

String germanDate(String iso) {
  final p = iso.split('-');
  return p.length == 3 ? '${p[2]}.${p[1]}.${p[0]}' : iso;
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String friendlyError(Object e) {
  if (e is PostgrestException) {
    if (e.code == '42501') {
      return 'Dafür fehlt dir die Berechtigung. Ist dein Verein aktiv und nicht gesperrt? Du kannst höchstens drei Vereine anlegen.';
    }
    if (e.code == '23505') return 'Das hast du bereits gemeldet oder angelegt.';
    return e.message;
  }
  return 'Das hat nicht geklappt. Prüfe deine Internetverbindung.';
}

// Legt nach der Anmeldung einmalig das Profil an.
Future<void> ensureProfile() async {
  final user = db.auth.currentUser;
  if (user == null) return;
  try {
    final existing = await db.from('profiles').select('id').eq('id', user.id).maybeSingle();
    if (existing == null) {
      final meta = user.userMetadata?['display_name'];
      final name = (meta is String && meta.trim().isNotEmpty) ? meta.trim() : (user.email ?? 'Nutzer').split('@').first;
      await db.from('profiles').insert({'id': user.id, 'display_name': name});
    }
  } catch (_) {
    // Das Profil wird beim nächsten Start erneut versucht.
  }
}

class InfoBox extends StatelessWidget {
  const InfoBox({super.key, required this.title, required this.body});
  final String title, body;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark(context) ? AppColors.panel.withValues(alpha: 0.7) : const Color(0xFFEAF3EE),
          borderRadius: BorderRadius.circular(16),
          border: isDark(context) ? Border.all(color: AppColors.neonCyan.withValues(alpha: 0.5)) : null,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(body, style: const TextStyle(height: 1.35)),
        ]),
      );
}

class PickerField extends StatelessWidget {
  const PickerField({super.key, required this.label, required this.value, required this.options, required this.onSelected});
  final String label;
  final String? value;
  final List<String> options;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () async {
          final result = await showDialog<String>(
            context: context,
            builder: (ctx) => SimpleDialog(
              title: Text(label),
              children: [
                for (final o in options) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, o), child: Text(o)),
              ],
            ),
          );
          if (result != null) onSelected(result);
        },
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), suffixIcon: const Icon(Icons.arrow_drop_down)),
          child: Text(value ?? 'Bitte wählen'),
        ),
      );
}
