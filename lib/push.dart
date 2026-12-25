import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'config.dart';
import 'firebase_options.dart';

/// Push-Benachrichtigungen (nur Android, nur wenn beim Bau Firebase-Daten hinterlegt waren).
Future<void> initPush() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  final o = pushOptions;
  if (o == null) return;
  try {
    await Firebase.initializeApp(options: o);
    final m = FirebaseMessaging.instance;
    Future<void> register() async {
      try {
        if (db.auth.currentUser == null) return;
        await m.requestPermission();
        final t = await m.getToken();
        if (t != null) await db.rpc('register_device_token', params: {'p_token': t});
      } catch (_) {}
    }

    db.auth.onAuthStateChange.listen((s) {
      if (s.session != null) register();
    });
    m.onTokenRefresh.listen((_) => register());
    await register();
  } catch (_) {
    // Ohne Push funktioniert die App ganz normal weiter.
  }
}
