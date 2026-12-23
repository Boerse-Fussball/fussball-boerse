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
  static const neon = Color(0xFFFFE23B);
  static const neonCyan = Color(0xFFFFB020);
  static const night = Color(0xFF0A1630);
  static const panel = Color(0xFF13294F);
  static const panelHigh = Color(0xFF1C376A);
}

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
Color accent(BuildContext c) => isDark(c) ? AppColors.neon : AppColors.green;
Color fieldColor(BuildContext c) => isDark(c) ? AppColors.panelHigh : AppColors.mist;

final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.dark);

Future<void> loadThemeMode() async {
  try {
    final p = await SharedPreferences.getInstance();
    final v = p.getString('theme_mode');
    themeModeNotifier.value = v == 'light' ? ThemeMode.light : (v == 'system' ? ThemeMode.system : ThemeMode.dark);
  } catch (_) {}
}

Future<void> setThemeMode(ThemeMode m) async {
  themeModeNotifier.value = m;
  try {
    final p = await SharedPreferences.getInstance();
    await p.setString('theme_mode', m == ThemeMode.light ? 'light' : (m == ThemeMode.system ? 'system' : 'dark'));
  } catch (_) {}
}

ThemeData buildDarkTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.neon, brightness: Brightness.dark).copyWith(
    primary: AppColors.neon,
    onPrimary: Colors.black,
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
      backgroundColor: const Color(0xEB0A1630),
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
      backgroundColor: const Color(0xEB0A1630),
      indicatorColor: AppColors.neon.withValues(alpha: 0.2),
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.neon,
        foregroundColor: Colors.black,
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
      foregroundColor: Colors.black,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.panelHigh,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.neon.withValues(alpha: 0.3))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.neon, width: 1.6)),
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
    listTileTheme: const ListTileThemeData(iconColor: AppColors.neon),
    sliderTheme: const SliderThemeData(activeTrackColor: AppColors.neon, thumbColor: AppColors.neon),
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
              colors: isDark(context) ? const [Color(0xFF12264A), Color(0xFF1B3A6E), Color(0xFF3A3A33)] : const [AppColors.deep, AppColors.green, AppColors.lawn],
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
    final bg = dark ? AppColors.panel.withValues(alpha: 0.82) : Colors.white;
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
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: isDark(context) ? const [AppColors.neon, AppColors.neonCyan] : const [AppColors.green, AppColors.lawn])),
        child: Text(_initials, style: TextStyle(color: isDark(context) ? Colors.black : Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.36)),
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
          Expanded(child: Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
          if (trailing != null) Text(trailing!, style: const TextStyle(color: AppColors.muted)),
        ]),
      );
}
