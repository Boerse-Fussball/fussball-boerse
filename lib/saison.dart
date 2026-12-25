import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Jahreszeiten-Dekoration an den Bildschirmrändern (wie auf der Webseite).
/// Ganz leicht, nicht klickbar, aus bei "Animationen reduzieren".
class SaisonOverlay extends StatefulWidget {
  const SaisonOverlay({super.key});
  @override
  State<SaisonOverlay> createState() => _SaisonOverlayState();
}

class _Spec {
  final List<String> chars;
  final bool rise;
  final int count;
  const _Spec(this.chars, this.rise, this.count);
}

_Spec _specFor(DateTime d) {
  final m = d.month, t = d.day;
  if ((m == 12 && t >= 31) || (m == 1 && t == 1)) {
    return const _Spec(['🎆', '✨', '🎉', '🥂'], true, 14);
  }
  if (m == 12 || (m == 1 && t <= 6)) {
    return const _Spec(['❄️', '❄️', '⭐', '🎄', '❄️', '🎁'], false, 16);
  }
  if (m <= 2) return const _Spec(['❄️', '❅', '❄️'], false, 16);
  if (m <= 5) return const _Spec(['🌸', '🌼', '🌷', '🌸'], false, 14);
  if (m <= 8) return const _Spec(['☀️', '🦋', '✨', '🌻'], true, 10);
  return const _Spec(['🍂', '🍁', '🍂', '🍃'], false, 16);
}

class _SaisonOverlayState extends State<SaisonOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final _Spec _spec;
  late final List<_P> _ps;

  @override
  void initState() {
    super.initState();
    _spec = _specFor(DateTime.now());
    final r = math.Random(7);
    _ps = List.generate(_spec.count, (i) {
      final left = r.nextBool();
      final band = 0.13 * r.nextDouble();
      return _P(
        ch: _spec.chars[i % _spec.chars.length],
        x: left ? band : 1 - band,
        size: 14 + r.nextDouble() * 14,
        opacity: 0.55 + r.nextDouble() * 0.4,
        period: 14 + r.nextDouble() * 14,
        phase: r.nextDouble(),
        dx: (r.nextDouble() - 0.5) * 50,
        rot: (r.nextDouble() - 0.5) * 6,
      );
    });
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 3600))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return const SizedBox.shrink();
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final secs = _c.value * 3600;
            return Stack(clipBehavior: Clip.hardEdge, children: [
              for (final p in _ps) _one(p, secs, w, h),
            ]);
          },
        );
      }),
    );
  }

  Widget _one(_P p, double secs, double w, double h) {
    final prog = ((secs / p.period) + p.phase) % 1.0;
    final y0 = _spec.rise ? 1.05 - 1.15 * prog : -0.05 + 1.15 * prog;
    final dx = math.sin(prog * math.pi * 2) * p.dx;
    return Positioned(
      left: p.x * w - p.size / 2 + dx,
      top: y0 * h,
      child: Opacity(
        opacity: p.opacity,
        child: Transform.rotate(
          angle: _spec.rise ? 0 : prog * p.rot,
          child: Text(p.ch, style: TextStyle(fontSize: p.size, decoration: TextDecoration.none)),
        ),
      ),
    );
  }
}

class _P {
  final String ch;
  final double x, size, opacity, period, phase, dx, rot;
  _P({required this.ch, required this.x, required this.size, required this.opacity, required this.period, required this.phase, required this.dx, required this.rot});
}
