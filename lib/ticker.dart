import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

const _newsUrl = 'https://boerse-fussball.github.io/fussball-boerse/news.json';

class _News {
  final String t, l, s;
  const _News(this.t, this.l, this.s);
}

/// Laufband mit aktuellen Fußball-Schlagzeilen (Titel und Link, Quellen: Sportschau, kicker, Tagesschau).
class NewsTicker extends StatefulWidget {
  const NewsTicker({super.key});
  @override
  State<NewsTicker> createState() => _NewsTickerState();
}

class _NewsTickerState extends State<NewsTicker> {
  final _ctrl = ScrollController();
  List<_News> _items = [];
  Timer? _timer;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await http.get(Uri.parse(_newsUrl)).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return;
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final list = (j['items'] as List)
          .map((e) => _News('${e['t']}', '${e['l']}', '${e['s']}'))
          .where((n) => n.l.startsWith('http'))
          .toList();
      if (!mounted || list.isEmpty) return;
      setState(() => _items = list);
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(milliseconds: 33), (_) => _tick());
    } catch (_) {
      // Ohne Netz bleibt der Ticker einfach unsichtbar.
    }
  }

  void _tick() {
    if (_paused || !_ctrl.hasClients) return;
    final max = _ctrl.position.maxScrollExtent;
    if (max <= 0) return;
    var next = _ctrl.offset + 1.2;
    if (next >= max / 2) next -= max / 2;
    _ctrl.jumpTo(next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  List<Widget> _row() => [
        for (final n in _items) ...[
          GestureDetector(
            onTap: () => launchUrl(Uri.parse(n.l), mode: LaunchMode.externalApplication),
            child: Text(n.t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ),
          Text('  (${n.s})', style: const TextStyle(fontSize: 11, color: Colors.white60)),
          const SizedBox(width: 28),
        ],
      ];

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: const Color(0xFF0B1020).withValues(alpha: 0.6),
        border: const Border(top: BorderSide(color: Color(0x99FFE23B))),
      ),
      child: Row(children: [
        Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          color: const Color(0xE6FFE23B),
          child: const Text('⚽ Ticker', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 13)),
        ),
        Expanded(
          child: Listener(
            onPointerDown: (_) => _paused = true,
            onPointerUp: (_) => _paused = false,
            onPointerCancel: (_) => _paused = false,
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: SingleChildScrollView(
                controller: _ctrl,
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [..._row(), ..._row()]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
