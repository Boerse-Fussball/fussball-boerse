import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Jahreszeiten-Dekoration: dezent, nicht klickbar, aus bei "Animationen entfernen".
/// Winter: leichter Schnee an den Seiten und oben. Sommer: Sonnenschein von oben rechts.
/// Weihnachten: kleine Deko in den Ecken (ohne Animation). Herbst: kleine fallende Blätter.
class SaisonOverlay extends StatefulWidget {
  const SaisonOverlay({super.key});
  @override
  State<SaisonOverlay> createState() => _SaisonOverlayState();
}

class _Spec {
  final List<String> chars;
  final bool rise;
  final int count;
  final double zone; // Anteil der Bildschirmhöhe, in dem die Teilchen fallen
  final double smin, smax;
  final int top; // so viele Teilchen verteilt über die obere Kante
  final bool sun, corners, soft, snow;
  const _Spec(this.chars, this.rise, this.count, this.zone, this.smin, this.smax,
      {this.top = 0, this.sun = false, this.corners = false, this.soft = false, this.snow = false});
}

_Spec _specFor(DateTime d) {
  final m = d.month, t = d.day;
  if ((m == 12 && t >= 31) || (m == 1 && t == 1)) {
    return const _Spec(['✨', '🎉', '✨'], true, 7, 1.0, 11, 16);
  }
  if (m == 12 || (m == 1 && t <= 6)) {
    return const _Spec([], false, 0, 0.5, 0, 0, corners: true, snow: true);
  }
  if (m <= 2) return const _Spec([], false, 0, 0.5, 0, 0, snow: true);
  if (m <= 5) return const _Spec(['🌸', '🌼'], false, 6, 1.0, 10, 14);
  if (m <= 8) return const _Spec([], false, 0, 1.0, 0, 0, sun: true);
  return const _Spec(['🍂', '🍁', '🍃'], false, 9, 1.0, 9, 14);
}

class _SaisonOverlayState extends State<SaisonOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final _Spec _spec;
  late final List<_P> _ps;
  late final List<_F> _flakes;

  @override
  void initState() {
    super.initState();
    _spec = _specFor(DateTime.now());
    final fr = math.Random(11);
    _flakes = _spec.snow
        ? List.generate(46, (i) {
            final links = i.isEven;
            final band = 0.05 * fr.nextDouble();
            return _F(
              x: links ? band : 1 - band,
              phase: fr.nextDouble(),
              period: 14 + fr.nextDouble() * 12,
              r: 0.7 + fr.nextDouble() * 1.0,
              sway: 2 + fr.nextDouble() * 4,
              op: 0.5 + fr.nextDouble() * 0.4,
            );
          })
        : const [];
    final r = math.Random(7);
    _ps = List.generate(_spec.count, (i) {
      final onTop = i < _spec.top;
      final left = r.nextBool();
      final band = 0.09 * r.nextDouble();
      return _P(
        ch: _spec.chars[i % _spec.chars.length],
        x: onTop ? 0.2 + r.nextDouble() * 0.6 : (left ? band : 1 - band),
        size: _spec.smin + r.nextDouble() * (_spec.smax - _spec.smin),
        opacity: _spec.soft ? 0.35 + r.nextDouble() * 0.3 : 0.55 + r.nextDouble() * 0.35,
        period: 16 + r.nextDouble() * 12,
        phase: r.nextDouble(),
        dx: (r.nextDouble() - 0.5) * 30,
      );
    });
    final needAnim = _spec.count > 0 || _spec.sun || _spec.snow;
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 3600));
    if (needAnim) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    if (still && !_spec.corners && !_spec.sun) return const SizedBox.shrink();
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final secs = _c.value * 3600;
            return Stack(clipBehavior: Clip.hardEdge, children: [
              if (_spec.sun) _sun(still ? 0 : secs),
              if (_spec.snow && !still) Positioned.fill(child: CustomPaint(painter: _SnowPainter(_flakes, secs, _spec.zone))),
              if (_spec.corners) ..._corners(h),
              if (!still)
                for (final p in _ps) _one(p, secs, w, h),
            ]);
          },
        );
      }),
    );
  }

  Widget _sun(double secs) {
    final pulse = 0.85 + 0.15 * math.sin(secs * math.pi * 2 / 9);
    return Positioned(
      right: -110,
      top: -110,
      child: Opacity(
        opacity: pulse,
        child: Container(
          width: 340,
          height: 340,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [Color(0x8CFFD65A), Color(0x38FFC846), Color(0x00FFC846)], stops: [0.0, 0.42, 0.72]),
          ),
        ),
      ),
    );
  }

  // Kleiner Weihnachtsmann, der vom rechten Rand aus grüßt (steht still).
  List<Widget> _corners(double h) => [
        Positioned(
          right: -9,
          top: h * 0.4,
          child: Transform.rotate(angle: -0.35, child: const Text('🎅', style: TextStyle(fontSize: 26, decoration: TextDecoration.none))),
        ),
        Positioned(
          right: 16,
          top: h * 0.4 - 8,
          child: const Text('👋', style: TextStyle(fontSize: 13, decoration: TextDecoration.none)),
        ),
      ];

  Widget _one(_P p, double secs, double w, double h) {
    final prog = ((secs / p.period) + p.phase) % 1.0;
    final span = (_spec.zone * h) + 0.05 * h;
    final y = _spec.rise ? h * 1.02 - prog * (h * 1.1) : -0.05 * h + prog * span;
    final dx = math.sin(prog * math.pi * 2) * p.dx;
    final fade = math.min(1.0, math.min(prog, 1 - prog) * 6);
    return Positioned(
      left: p.x * w - p.size / 2 + dx,
      top: y,
      child: Opacity(
        opacity: p.opacity * fade,
        child: Text(p.ch, style: TextStyle(fontSize: p.size, decoration: TextDecoration.none)),
      ),
    );
  }
}

class _P {
  final String ch;
  final double x, size, opacity, period, phase, dx;
  _P({required this.ch, required this.x, required this.size, required this.opacity, required this.period, required this.phase, required this.dx});
}

class _F {
  const _F({required this.x, required this.phase, required this.period, required this.r, required this.sway, required this.op});
  final double x, phase, period, r, sway, op;
}

/// Ganz feiner, weißer Rieselschnee, nur an den Rändern.
class _SnowPainter extends CustomPainter {
  _SnowPainter(this.flakes, this.secs, this.zone);
  final List<_F> flakes;
  final double secs, zone;

  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()..isAntiAlias = true;
    for (final f in flakes) {
      final prog = ((secs / f.period) + f.phase) % 1.0;
      final fade = math.min(1.0, math.min(prog, 1 - prog) * 6);
      final x = f.x * s.width + math.sin(prog * math.pi * 4 + f.phase * 6) * f.sway;
      final y = prog * zone * s.height;
      paint.color = Colors.white.withOpacity(f.op * fade);
      canvas.drawCircle(Offset(x, y), f.r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SnowPainter old) => true;
}
