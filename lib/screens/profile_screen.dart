import 'package:flutter/material.dart';

import '../supabase_client.dart';
import 'auth_screen.dart';
import 'legal_screens.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: db.auth.onAuthStateChange,
      builder: (context, _) {
        final user = db.auth.currentUser;
        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Profil', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          if (user == null) ...[
            const Text('Melde dich an, um deinen Verein zu registrieren und Spiele einzustellen.'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AuthScreen())),
              child: const Text('Anmelden / Registrieren'),
            ),
          ] else ...[
            Text('Angemeldet als ${user.email ?? ''}'),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: () => db.auth.signOut(), child: const Text('Abmelden')),
          ],
          const Divider(height: 32),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.info_outline),
            title: const Text('Impressum'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ImprintScreen())),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Datenschutzerklärung'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyScreen())),
          ),
          if (user != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_outline),
              title: const Text('Konto löschen'),
              subtitle: const Text('So bittest du um die Löschung deiner Daten'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DeleteAccountScreen())),
            ),
        ]);
      },
    );
  }
}
