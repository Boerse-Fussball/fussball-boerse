import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/auth_screen.dart';
import 'supabase_client.dart';

/// Zeigt den Inhalt nur, wenn jemand angemeldet ist; sonst die Anmeldung.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.builder});
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: db.auth.onAuthStateChange,
      builder: (context, _) {
        if (db.auth.currentSession == null) return const AuthScreen();
        return builder(context);
      },
    );
  }
}
