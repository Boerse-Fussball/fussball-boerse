import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppColors {
  static const green = Color(0xFF0B7A43);
  static const deep = Color(0xFF064E2C);
  static const lawn = Color(0xFF14A25F);
  static const gold = Color(0xFFF2B632);
  static const blue = Color(0xFF345B91);
  static const ink = Color(0xFF14231B);
  static const mist = Color(0xFFF1F6F2);
  static const muted = Color(0xFF7F8E86);
  static Color neon = const Color(0xFFFFE23B);
  static Color neonCyan = const Color(0xFFFFB020);
  static Color night = const Color(0xFF05070D);
  static Color panel = const Color(0xFF0C1426);
  static Color panelHigh = const Color(0xFF15213A);
  static Color onNeon = Colors.black;
  static Color sceneA = const Color(0xFFFFE23B);
  static Color sceneB = const Color(0xFFFFB020);
  static Color glowA = const Color(0x30FFE23B);
  static Color glowB = const Color(0x552A5BD7);
  static List<Color> hero = const [Color(0xFF0A1020), Color(0xFF101A33), Color(0xFF2B2A1E)];
  static List<Color> bg = const [Color(0xFF04060B), Color(0xFF0A1226), Color(0xFF111F3D)];
  static Alignment bgBegin = Alignment.topCenter;
  static Alignment bgEnd = Alignment.bottomCenter;
  static double cardAlpha = 0.5;
  static bool shine = false;
}

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
Color accent(BuildContext c) => isDark(c) ? AppColors.neon : AppColors.green;
Color fieldColor(BuildContext c) => isDark(c) ? AppColors.panelHigh : AppColors.mist;

class AppPalette {
  const AppPalette({
    required this.id,
    required this.label,
    required this.dark,
    required this.neon,
    required this.neon2,
    required this.night,
    required this.panel,
    required this.panelHigh,
    required this.onNeon,
    required this.bg,
    required this.glowA,
    required this.glowB,
    required this.hero,
    required this.sceneA,
    required this.sceneB,
    this.bgBegin = Alignment.topCenter,
    this.bgEnd = Alignment.bottomCenter,
    this.cardAlpha = 0.5,
    this.shine = false,
  });
  final String id, label;
  final bool dark, shine;
  final Color neon, neon2, night, panel, panelHigh, onNeon, glowA, glowB, sceneA, sceneB;
  final List<Color> bg, hero;
  final Alignment bgBegin, bgEnd;
  final double cardAlpha;
}

const appPalettes = <AppPalette>[
  AppPalette(
    id: 'nacht',
    label: 'Nacht-Gelb',
    dark: true,
    neon: Color(0xFFFFE23B),
    neon2: Color(0xFFFFB020),
    night: Color(0xFF05070D),
    panel: Color(0xFF0C1426),
    panelHigh: Color(0xFF15213A),
    onNeon: Colors.black,
    bg: [Color(0xFF04060B), Color(0xFF0A1226), Color(0xFF111F3D)],
    glowA: Color(0x30FFE23B),
    glowB: Color(0x552A5BD7),
    hero: [Color(0xFF0A1020), Color(0xFF101A33), Color(0xFF2B2A1E)],
    sceneA: Color(0xFFFFE23B),
    sceneB: Color(0xFFFFB020),
  ),
  AppPalette(
    id: 'gold',
    label: 'Gold',
    dark: true,
    neon: Color(0xFFFFE9A0),
    neon2: Color(0xFFFF9F1C),
    night: Color(0xFF1B1305),
    panel: Color(0xFF2B1E08),
    panelHigh: Color(0xFF3E2C0C),
    onNeon: Color(0xFF1B1305),
    bg: [Color(0xFF3B2A06), Color(0xFF8F6A12), Color(0xFFD9A92E), Color(0xFFF4D77A), Color(0xFFC28F22), Color(0xFF6B4B0B)],
    glowA: Color(0x66FFF6D0),
    glowB: Color(0x55FF9F1C),
    hero: [Color(0xFF2B1E08), Color(0xFF5A410C), Color(0xFF9A7316)],
    sceneA: Color(0xFFFFFAE0),
    sceneB: Color(0xFFFFB84D),
    bgBegin: Alignment.topLeft,
    bgEnd: Alignment.bottomRight,
    cardAlpha: 0.66,
    shine: true,
  ),
  AppPalette(
    id: 'eis',
    label: 'Eisblau',
    dark: true,
    neon: Color(0xFF00E5FF),
    neon2: Color(0xFF4D8DFF),
    night: Color(0xFF03060D),
    panel: Color(0xFF081426),
    panelHigh: Color(0xFF10243F),
    onNeon: Colors.black,
    bg: [Color(0xFF03060D), Color(0xFF071428), Color(0xFF0B2A4A)],
    glowA: Color(0x3000E5FF),
    glowB: Color(0x554D8DFF),
    hero: [Color(0xFF06101F), Color(0xFF0B2A4A), Color(0xFF12507A)],
    sceneA: Color(0xFF00E5FF),
    sceneB: Color(0xFF4D8DFF),
  ),
  AppPalette(
    id: 'rasen',
    label: 'Rasen (hell)',
    dark: false,
    neon: Color(0xFF0B7A43),
    neon2: Color(0xFF14A25F),
    night: Color(0xFFF1F6F2),
    panel: Color(0xFFFFFFFF),
    panelHigh: Color(0xFFE6F4EC),
    onNeon: Colors.white,
    bg: [Color(0xFFF1F6F2), Color(0xFF14A25F)],
    glowA: Color(0x00FFFFFF),
    glowB: Color(0x00FFFFFF),
    hero: [Color(0xFF064E2C), Color(0xFF0B7A43), Color(0xFF14A25F)],
    sceneA: Color(0xFF0B7A43),
    sceneB: Color(0xFF14A25F),
  ),
];

final ValueNotifier<AppPalette> paletteNotifier = ValueNotifier<AppPalette>(appPalettes.first);

void applyPalette(AppPalette p) {
  AppColors.neon = p.neon;
  AppColors.neonCyan = p.neon2;
  AppColors.night = p.night;
  AppColors.panel = p.panel;
  AppColors.panelHigh = p.panelHigh;
  AppColors.onNeon = p.onNeon;
  AppColors.sceneA = p.sceneA;
  AppColors.sceneB = p.sceneB;
  AppColors.glowA = p.glowA;
  AppColors.glowB = p.glowB;
  AppColors.hero = p.hero;
  AppColors.bg = p.bg;
  AppColors.bgBegin = p.bgBegin;
  AppColors.bgEnd = p.bgEnd;
  AppColors.cardAlpha = p.cardAlpha;
  AppColors.shine = p.shine;
}

Future<void> loadThemeMode() async {
  try {
    final p = await SharedPreferences.getInstance();
    final id = p.getString('app_theme');
    final found = appPalettes.where((x) => x.id == id);
    if (found.isNotEmpty) paletteNotifier.value = found.first;
  } catch (_) {}
  applyPalette(paletteNotifier.value);
}

Future<void> setPalette(AppPalette p) async {
  applyPalette(p);
  paletteNotifier.value = p;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_theme', p.id);
  } catch (_) {}
}

class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Design', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('Wähle dein Farbdesign. Die App öffnet danach neu auf der Startseite.', style: TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            ValueListenableBuilder<AppPalette>(
              valueListenable: paletteNotifier,
              builder: (context, current, _) => Wrap(spacing: 10, runSpacing: 10, children: [
                for (final p in appPalettes) _ThemeTile(p, selected: p.id == current.id),
              ]),
            ),
          ]),
        ),
      );
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile(this.p, {required this.selected});
  final AppPalette p;
  final bool selected;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setPalette(p),
        child: Container(
          width: 146,
          height: 84,
          padding: const EdgeInsets.all(10),
          alignment: Alignment.bottomLeft,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(begin: p.bgBegin, end: p.bgEnd, colors: p.bg),
            border: Border.all(color: selected ? p.neon : Colors.white24, width: selected ? 2.5 : 1),
            boxShadow: selected ? [BoxShadow(color: p.neon.withValues(alpha: 0.55), blurRadius: 14)] : null,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(selected ? Icons.check_circle : Icons.circle_outlined, size: 18, color: p.neon),
            const SizedBox(width: 6),
            Flexible(
              child: Text(p.label, style: TextStyle(color: p.dark ? Colors.white : const Color(0xFF14231B), fontWeight: FontWeight.w800, fontSize: 13, shadows: const [Shadow(color: Color(0x99000000), blurRadius: 4)])),
            ),
          ]),
        ),
      );
}

ThemeData buildDarkTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.neon, brightness: Brightness.dark).copyWith(
    primary: AppColors.neon,
    onPrimary: AppColors.onNeon,
    secondary: AppColors.neonCyan,
    surface: AppColors.panel,
    surfaceContainerHighest: AppColors.panelHigh,
    outline: AppColors.neon.withValues(alpha: 0.5),
  );
  final neonSide = BorderSide(color: AppColors.neon.withValues(alpha: 0.55), width: 1.2);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.night.withValues(alpha: 0.8),
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: Border(bottom: BorderSide(color: AppColors.neon.withValues(alpha: 0.4))),
    ),
    cardTheme: CardThemeData(
      color: AppColors.panel,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: neonSide),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.night.withValues(alpha: 0.8),
      indicatorColor: AppColors.neon.withValues(alpha: 0.2),
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.neon,
        foregroundColor: AppColors.onNeon,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.neon,
        side: neonSide,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: AppColors.neon)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.neon,
      foregroundColor: AppColors.onNeon,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.panelHigh,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.neon.withValues(alpha: 0.3))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.neon, width: 1.6)),
    ),
    chipTheme: ChipThemeData(
      side: BorderSide(color: AppColors.neon.withValues(alpha: 0.4)),
      backgroundColor: AppColors.panel,
      selectedColor: AppColors.neon.withValues(alpha: 0.25),
      checkmarkColor: AppColors.neon,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: neonSide),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: const BorderRadius.vertical(top: Radius.circular(26)), side: neonSide),
    ),
    listTileTheme: ListTileThemeData(iconColor: AppColors.neon),
    sliderTheme: SliderThemeData(activeTrackColor: AppColors.neon, thumbColor: AppColors.neon),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.panelHigh,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: neonSide),
    ),
  );
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.green, brightness: Brightness.light);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.mist,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 2,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(color: Colors.white, elevation: 0, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: const Color(0xFFD5EEDD),
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.green,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.green,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
  );
}

class PitchPainter extends CustomPainter {
  const PitchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stripe = Paint()..color = Colors.white.withValues(alpha: 0.05);
    const bands = 8;
    for (var i = 0; i < bands; i += 2) {
      canvas.drawRect(Rect.fromLTWH(size.width / bands * i, 0, size.width / bands, size.height), stripe);
    }
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final r = Rect.fromLTWH(14, 14, size.width - 28, size.height - 28);
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(16)), line);
    canvas.drawLine(Offset(size.width / 2, r.top), Offset(size.width / 2, r.bottom), line);
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), size.height * 0.2, line);
    final boxH = r.height * 0.52;
    final boxW = r.width * 0.13;
    canvas.drawRect(Rect.fromLTWH(r.left, size.height / 2 - boxH / 2, boxW, boxH), line);
    canvas.drawRect(Rect.fromLTWH(r.right - boxW, size.height / 2 - boxH / 2, boxW, boxH), line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class PitchHero extends StatelessWidget {
  const PitchHero({super.key, required this.badge, required this.title, required this.subtitle, this.child});
  final String badge, title, subtitle;
  final Widget? child;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Container(
          foregroundDecoration: isDark(context)
              ? BoxDecoration(borderRadius: BorderRadius.circular(26), border: Border.all(color: AppColors.neon.withValues(alpha: 0.8), width: 1.6))
              : null,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark(context) ? AppColors.hero : const [AppColors.deep, AppColors.green, AppColors.lawn],
            ),
          ),
          child: CustomPaint(
            painter: const PitchPainter(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
                  child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: .8)),
                ),
                const SizedBox(height: 14),
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 25, height: 1.15, fontWeight: FontWeight.w900, letterSpacing: .2)),
                const SizedBox(height: 10),
                Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 14.5, height: 1.4)),
                if (child != null) ...[const SizedBox(height: 18), child!],
              ]),
            ),
          ),
        ),
      );
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.accent, this.onTap, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final Color? accent;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final bg = dark ? AppColors.panel.withValues(alpha: AppColors.cardAlpha) : Colors.white;
    return Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: dark ? Border.all(color: AppColors.neon.withValues(alpha: 0.5), width: 1.2) : null,
          boxShadow: [
            dark
                ? BoxShadow(color: AppColors.neon.withValues(alpha: 0.2), blurRadius: 16, spreadRadius: 0.5)
                : const BoxShadow(color: Color(0x1A064E2C), blurRadius: 18, offset: Offset(0, 6)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: BackdropFilter(
            filter: dark ? ImageFilter.blur(sigmaX: 12, sigmaY: 12) : ImageFilter.blur(sigmaX: 0.001, sigmaY: 0.001),
            child: Material(
            color: bg,
            child: InkWell(
              onTap: onTap,
              child: Container(
                padding: padding,
                decoration: accent == null ? null : BoxDecoration(border: Border(left: BorderSide(color: (dark && accent == AppColors.green) ? AppColors.neon : accent!, width: 5))),
                child: child,
              ),
            ),
            ),
          ),
        ),
      );
  }
}

class Crest extends StatelessWidget {
  const Crest(this.name, {super.key, this.size = 46});
  final String name;
  final double size;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final p = parts.first;
      return p.substring(0, p.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: isDark(context) ? [AppColors.neon, AppColors.neonCyan] : const [AppColors.green, AppColors.lawn])),
        child: Text(_initials, style: TextStyle(color: isDark(context) ? AppColors.onNeon : Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.36)),
      );
}

class TagChip extends StatelessWidget {
  const TagChip(this.label, {super.key, this.color = AppColors.green});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = (color == AppColors.green && isDark(context)) ? AppColors.neon : color;
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
        child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: c, letterSpacing: .2)),
      );
  }
}

class InfoPill extends StatelessWidget {
  const InfoPill(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: fieldColor(context), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: accent(context)),
          const SizedBox(width: 5),
          Flexible(child: Text(text, style: const TextStyle(fontSize: 13))),
        ]),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 22, 2, 12),
        child: Row(children: [
          Expanded(child: Text(text, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, shadows: isDark(context) ? const [Shadow(color: Color(0xAA000000), blurRadius: 6)] : null))),
          if (trailing != null) Text(trailing!, style: const TextStyle(color: AppColors.muted)),
        ]),
      );
}


/// Hintergrund hinter dem Glas: Lichtflecken, Glanz (Gold) und ein Neon-Fußballmotiv je Seite.
class GlassGlow extends StatelessWidget {
  const GlassGlow({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Stack(children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0.95, -0.85), radius: 0.9, colors: [AppColors.glowA, AppColors.glowA.withValues(alpha: 0)])),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(-0.95, 0.85), radius: 1.0, colors: [AppColors.glowB, AppColors.glowB.withValues(alpha: 0)])),
            ),
          ),
          if (AppColors.shine)
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(-1, -1),
                    end: Alignment(1, 1),
                    colors: [Color(0x00FFFFFF), Color(0x55FFFFFF), Color(0x00FFFFFF), Color(0x33FFFFFF), Color(0x00FFFFFF)],
                    stops: [0.08, 0.22, 0.4, 0.68, 0.85],
                  ),
                ),
              ),
            ),
          const Positioned.fill(child: NeonBackdrop()),
        ]),
      );
}

final ValueNotifier<int> neonSceneNotifier = ValueNotifier<int>(0);

class _Pose {
  const _Pose({required this.head, required this.ball, required this.lines, required this.streaks});
  final List<double> head, ball;
  final List<List<double>> lines, streaks;
}

const List<_Pose> _poses = [
  _Pose(head: [0.3105, 0.5762, 0.0625], ball: [0.8301, 0.2100, 0.0605], lines: [[0.3828, 0.5518, 0.4590, 0.5273, 0.5469, 0.4785], [0.5469, 0.4785, 0.6562, 0.3906, 0.7520, 0.2930], [0.5469, 0.4785, 0.6738, 0.5469, 0.6396, 0.6494], [0.3955, 0.5615, 0.3223, 0.6836, 0.2344, 0.7275], [0.4199, 0.5469, 0.4883, 0.6494, 0.5859, 0.6836]], streaks: [[0.7617, 0.2832, 0.7910, 0.2520], [0.2002, 0.8398, 0.7959, 0.8398]]),
  _Pose(head: [0.4200, 0.1700, 0.0550], ball: [0.9000, 0.7000, 0.0450], lines: [[0.4200, 0.2450, 0.4600, 0.5200], [0.4600, 0.5200, 0.4500, 0.7200, 0.4000, 0.9200], [0.4600, 0.5200, 0.6200, 0.6000, 0.8000, 0.6800], [0.4300, 0.2700, 0.3200, 0.4000, 0.2400, 0.5000], [0.4300, 0.2700, 0.5400, 0.3600, 0.6200, 0.3000]], streaks: [[0.9300, 0.6200, 0.9800, 0.5500], [0.1500, 0.9300, 0.8500, 0.9300]]),
  _Pose(head: [0.5000, 0.1600, 0.0550], ball: [0.7000, 0.9100, 0.0500], lines: [[0.5000, 0.2350, 0.4500, 0.5000], [0.4500, 0.5000, 0.3000, 0.6600, 0.1700, 0.7900], [0.4500, 0.5000, 0.5800, 0.6400, 0.5700, 0.8600], [0.4900, 0.2600, 0.6200, 0.3800, 0.7100, 0.3300], [0.4900, 0.2600, 0.3600, 0.3600, 0.3000, 0.4700]], streaks: [[0.1000, 0.9400, 0.9000, 0.9400], [0.1200, 0.4000, 0.2600, 0.4000], [0.0800, 0.5200, 0.2200, 0.5200]]),
];

/// Zeichnet ein Fußballmotiv als Neon-Linienbild (Fallrückzieher, Schuss, Dribbling).
class NeonScenePainter extends CustomPainter {
  const NeonScenePainter(this.scene);
  final int scene;

  @override
  void paint(Canvas canvas, Size size) {
    final pose = _poses[scene % _poses.length];
    Offset p(double x, double y) => Offset(x * size.width, y * size.height);
    Path polyline(List<double> l) {
      final path = Path()..moveTo(l[0] * size.width, l[1] * size.height);
      for (var i = 2; i + 1 < l.length; i += 2) {
        path.lineTo(l[i] * size.width, l[i + 1] * size.height);
      }
      return path;
    }

    final w = size.width * 0.017;
    void neon(Path path, Color glow, Color core, double width) {
      final base = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, base..strokeWidth = width * 4..color = glow.withValues(alpha: 0.35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16));
      canvas.drawPath(path, base..strokeWidth = width * 2..color = glow.withValues(alpha: 0.7)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
      canvas.drawPath(path, base..maskFilter = null..strokeWidth = width..color = glow);
      canvas.drawPath(path, base..strokeWidth = width * 0.4..color = core);
    }

    final fig = Path();
    for (final l in pose.lines) {
      fig.addPath(polyline(l), Offset.zero);
    }
    fig.addOval(Rect.fromCircle(center: p(pose.head[0], pose.head[1]), radius: pose.head[2] * size.width));
    neon(fig, AppColors.sceneA, const Color(0xFFFFFFFF), w);

    final ball = Path()..addOval(Rect.fromCircle(center: p(pose.ball[0], pose.ball[1]), radius: pose.ball[2] * size.width));
    final c = p(pose.ball[0], pose.ball[1]);
    final r = pose.ball[2] * size.width;
    final penta = Path();
    for (var i = 0; i < 5; i++) {
      final a = -1.5708 + i * 1.2566;
      final pt = Offset(c.dx + r * 0.42 * math.cos(a), c.dy + r * 0.42 * math.sin(a));
      i == 0 ? penta.moveTo(pt.dx, pt.dy) : penta.lineTo(pt.dx, pt.dy);
    }
    penta.close();
    ball.addPath(penta, Offset.zero);
    neon(ball, AppColors.sceneB, const Color(0xFFFFFFFF), w * 0.7);

    final streak = Path();
    for (final l in pose.streaks) {
      streak.addPath(polyline(l), Offset.zero);
    }
    neon(streak, AppColors.sceneB, const Color(0xFFFFFFFF), w * 0.35);
  }

  @override
  bool shouldRepaint(covariant NeonScenePainter oldDelegate) => oldDelegate.scene != scene;
}

class NeonBackdrop extends StatelessWidget {
  const NeonBackdrop({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: neonSceneNotifier,
        builder: (context, scene, _) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 700),
          child: LayoutBuilder(
            key: ValueKey<int>(scene),
            builder: (context, c) {
              final side = math.min(c.maxWidth * 1.05, c.maxHeight * 0.62);
              return Align(
                alignment: const Alignment(0.15, 0.55),
                child: Opacity(
                  opacity: 0.34,
                  child: RepaintBoundary(child: CustomPaint(size: Size(side, side), painter: NeonScenePainter(scene))),
                ),
              );
            },
          ),
        ),
      );
}
