import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'config.dart';
import 'mehr.dart';
import 'theme.dart';

List<List<List<String>>> _roundRobin(List<String> teams) {
  final t = [...teams];
  if (t.length.isOdd) t.add('');
  final n = t.length;
  final rounds = <List<List<String>>>[];
  for (var r = 0; r < n - 1; r++) {
    final ms = <List<String>>[];
    for (var i = 0; i < n ~/ 2; i++) {
      final a = t[i];
      final b = t[n - 1 - i];
      if (a.isNotEmpty && b.isNotEmpty) ms.add(r.isEven ? [a, b] : [b, a]);
    }
    rounds.add(ms);
    t.insert(1, t.removeLast());
  }
  return rounds;
}

/// Jeder gegen jeden: Spielplan mit Uhrzeiten für ein Turnier auf einem Platz.
class SpielplanScreen extends StatefulWidget {
  const SpielplanScreen({super.key, required this.title, required this.teams});
  final String title;
  final List<String> teams;
  @override
  State<SpielplanScreen> createState() => _SpielplanState();
}

class _SpielplanState extends State<SpielplanScreen> {
  TimeOfDay _start = const TimeOfDay(hour: 10, minute: 0);
  final _dur = TextEditingController(text: '12');
  final _pause = TextEditingController(text: '3');

  @override
  void dispose() {
    _dur.dispose();
    _pause.dispose();
    super.dispose();
  }

  String _clock(int minutes) => '${zwei((minutes ~/ 60) % 24)}:${zwei(minutes % 60)}';

  List<String> _lines() {
    final dur = int.tryParse(_dur.text.trim()) ?? 12;
    final pause = int.tryParse(_pause.text.trim()) ?? 3;
    var t = _start.hour * 60 + _start.minute;
    final out = <String>[];
    final rounds = _roundRobin(widget.teams);
    for (var r = 0; r < rounds.length; r++) {
      out.add('Runde ${r + 1}');
      for (final m in rounds[r]) {
        out.add('${_clock(t)} Uhr: ${m[0]} gegen ${m[1]}');
        t += dur + pause;
      }
    }
    out.add('Ende ca. ${_clock(t - pause)} Uhr');
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.teams.length < 2 ? <String>[] : _lines();
    return Scaffold(
      appBar: AppBar(title: const Text('Spielplan')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        Text('${widget.teams.length} Mannschaften, jeder gegen jeden, ein Platz', style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final t = await showTimePicker(context: context, initialTime: _start);
                if (t != null) setState(() => _start = t);
              },
              icon: const Icon(Icons.schedule),
              label: Text('Beginn ${zwei(_start.hour)}:${zwei(_start.minute)}'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: _dur, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Spielzeit (Min.)', border: OutlineInputBorder()))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: _pause, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Pause (Min.)', border: OutlineInputBorder()))),
        ]),
        const SizedBox(height: 14),
        if (lines.isEmpty) const InfoBox(title: 'Zu wenige Mannschaften', body: 'Für einen Spielplan braucht es mindestens zwei angemeldete Vereine.'),
        for (final l in lines)
          Padding(
            padding: EdgeInsets.only(top: l.startsWith('Runde') ? 12 : 2, bottom: 2),
            child: Text(l, style: TextStyle(fontWeight: l.startsWith('Runde') ? FontWeight.w800 : FontWeight.w500, fontSize: l.startsWith('Runde') ? 16 : 15, color: l.startsWith('Runde') ? AppColors.gold : null)),
          ),
        const SizedBox(height: 16),
        if (lines.isNotEmpty)
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: '${widget.title}\n\n${lines.join('\n')}'));
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Spielplan kopiert. Du kannst ihn jetzt einfügen und verschicken.')));
            },
            icon: const Icon(Icons.copy),
            label: const Text('Spielplan kopieren'),
          ),
      ]),
    );
  }
}
