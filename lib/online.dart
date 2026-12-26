import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'config.dart';

/// Zeigt, wie viele Personen gerade online sind (anonym, nur eine Zufallsnummer pro Start).
class OnlineBadge extends StatefulWidget {
  const OnlineBadge({super.key});
  @override
  State<OnlineBadge> createState() => _OnlineBadgeState();
}

class _OnlineBadgeState extends State<OnlineBadge> {
  late final String _id = _uuid();
  Timer? _t;
  int _n = 0;

  static String _uuid() {
    final r = Random.secure();
    String h(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
    return '${h(8)}-${h(4)}-4${h(3)}-${'89ab'[r.nextInt(4)]}${h(3)}-${h(12)}';
  }

  @override
  void initState() {
    super.initState();
    _ping();
    _t = Timer.periodic(const Duration(seconds: 60), (_) => _ping());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _ping() async {
    try {
      final r = await db.rpc('online_ping', params: {'p_id': _id});
      if (mounted && r is num) setState(() => _n = r.toInt());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_n <= 0) return const SizedBox.shrink();
    return Tooltip(
      message: 'Personen gerade online',
      child: Container(
        width: 84,
        height: 16,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Color(0x590B1020),
          border: Border(top: BorderSide(color: Color(0x99FFE23B)), right: BorderSide(color: Color(0x99FFE23B))),
          borderRadius: BorderRadius.only(topRight: Radius.circular(8)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFF3DDC84), shape: BoxShape.circle)),
          const SizedBox(width: 4),
          Text('$_n online', style: const TextStyle(color: Color(0xFFF2F1EC), fontSize: 10.5, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}
