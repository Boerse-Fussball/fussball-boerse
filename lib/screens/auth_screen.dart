import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_client.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.length < 8) {
      setState(() => _message = 'Bitte E-Mail und ein Passwort mit mindestens 8 Zeichen eingeben.');
      return;
    }
    if (_register && _name.text.trim().isEmpty) {
      setState(() => _message = 'Bitte deinen Namen eingeben.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      if (_register) {
        final res = await db.auth.signUp(email: email, password: password, data: {'display_name': _name.text.trim()});
        if (res.session == null) {
          setState(() => _message = 'Fast geschafft: Wir haben dir eine E-Mail geschickt. Bitte bestätige sie und melde dich dann an.');
        } else {
          await _ensureProfile(res.user!.id);
        }
      } else {
        final res = await db.auth.signInWithPassword(email: email, password: password);
        await _ensureProfile(res.user!.id);
      }
    } on AuthException catch (e) {
      setState(() => _message = _friendly(e.message));
    } catch (_) {
      setState(() => _message = 'Das hat nicht geklappt. Bitte prüfe deine Verbindung und versuche es erneut.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _ensureProfile(String userId) async {
    final name = _name.text.trim().isNotEmpty
        ? _name.text.trim()
        : (db.auth.currentUser?.userMetadata?['display_name'] as String? ?? 'Nutzer');
    await db.from('profiles').upsert({'id': userId, 'display_name': name});
  }

  String _friendly(String m) {
    final t = m.toLowerCase();
    if (t.contains('invalid login')) return 'E-Mail oder Passwort stimmt nicht.';
    if (t.contains('already registered')) return 'Zu dieser E-Mail gibt es schon ein Konto.';
    if (t.contains('email not confirmed')) return 'Bitte bestätige zuerst deine E-Mail.';
    return m;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_register ? 'Registrieren' : 'Anmelden')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (_register)
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Dein Name'), textCapitalization: TextCapitalization.words),
        TextField(controller: _email, decoration: const InputDecoration(labelText: 'E-Mail'), keyboardType: TextInputType.emailAddress, autocorrect: false),
        TextField(controller: _password, decoration: const InputDecoration(labelText: 'Passwort (mindestens 8 Zeichen)'), obscureText: true),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Bitte warten …' : (_register ? 'Konto erstellen' : 'Anmelden'))),
        TextButton(
          onPressed: _busy ? null : () => setState(() { _register = !_register; _message = null; }),
          child: Text(_register ? 'Ich habe schon ein Konto' : 'Neu hier? Konto erstellen'),
        ),
        if (_message != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_message!, style: const TextStyle(color: Color(0xFF17231D)))),
        const SizedBox(height: 24),
        const Text('Mit der Registrierung erklärst du, dass du die Datenschutzerklärung gelesen hast. Du findest sie im Bereich Profil.', style: TextStyle(color: Colors.black54, fontSize: 12)),
      ]),
    );
  }
}
