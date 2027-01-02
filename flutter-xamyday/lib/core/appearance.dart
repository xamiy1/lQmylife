// Appearance: accent colour, dark-mode lightness, font size and corner radius.
// Ported from the web's ACCENTS (life-app/index.html 1049–1050), applyPalette() (1332),
// applyPreferences() (1333) and the helpers hexToHsl/hslToHex/withL/withLS (1054–1056).
// Title colour (titleAccent auto/custom) and the animations switch are applied. Gloss (a CSS shine) and the
// animation speed (CSS timings) are stored but not drawn: the Dart screens have no matching effect yet.
import 'dart:math';

import 'package:flutter/material.dart';

class Accent {
  const Accent(this.p1, this.p2);
  final String p1;
  final String p2;
}

const Map<String, Accent> accents = {
  'blue': Accent('#4f7cff', '#7a5cff'),
  'emerald': Accent('#10b981', '#059669'),
  'orange': Accent('#f97316', '#ef4444'),
  'violet': Accent('#a855f7', '#ec4899'),
  'ocean': Accent('#06b6d4', '#2563eb'),
  'rose': Accent('#f43f5e', '#be123c'),
  'gold': Accent('#f59e0b', '#b45309'),
  'mint': Accent('#34d399', '#0f766e'),
  'indigo': Accent('#6366f1', '#4338ca'),
  'ruby': Accent('#e11d48', '#7f1d1d'),
  'teal': Accent('#14b8a6', '#0f766e'),
  'sky': Accent('#38bdf8', '#0369a1'),
  'lavender': Accent('#c084fc', '#7e22ce'),
  'coral': Accent('#fb7185', '#ea580c'),
  'lime': Accent('#84cc16', '#3f6212'),
  'slate': Accent('#64748b', '#334155'),
  'candy': Accent('#f472b6', '#8b5cf6'),
  'aurora': Accent('#2dd4bf', '#a3e635'),
  'copper': Accent('#d97706', '#9a3412'),
  'ice': Accent('#67e8f9', '#818cf8'),
};

/// Web ACCENT_NAMES (ar, en), in the web's order.
const Map<String, List<String>> accentNames = {
  'blue': ['أزرق', 'Blue'],
  'emerald': ['زمردي', 'Emerald'],
  'orange': ['برتقالي', 'Orange'],
  'violet': ['بنفسجي', 'Violet'],
  'ocean': ['محيطي', 'Ocean'],
  'rose': ['وردي', 'Rose'],
  'gold': ['ذهبي', 'Gold'],
  'mint': ['نعناعي', 'Mint'],
  'indigo': ['نيلي', 'Indigo'],
  'ruby': ['ياقوتي', 'Ruby'],
  'teal': ['تركوازي', 'Teal'],
  'sky': ['سماوي', 'Sky'],
  'lavender': ['لافندر', 'Lavender'],
  'coral': ['مرجاني', 'Coral'],
  'lime': ['ليموني', 'Lime'],
  'slate': ['رمادي أردوازي', 'Slate'],
  'candy': ['حلوى', 'Candy'],
  'aurora': ['شفق قطبي', 'Aurora'],
  'copper': ['نحاسي', 'Copper'],
  'ice': ['جليدي', 'Ice'],
};

// ---- colour helpers (same maths as the web) ----

/// [hue in degrees, saturation 0–100, lightness 0–100].
List<double> hexToHsl(String hex) {
  final r = int.parse(hex.substring(1, 3), radix: 16) / 255;
  final g = int.parse(hex.substring(3, 5), radix: 16) / 255;
  final b = int.parse(hex.substring(5, 7), radix: 16) / 255;
  final mx = max(r, max(g, b));
  final mn = min(r, min(g, b));
  final l = (mx + mn) / 2;
  double h = 0;
  double s = 0;
  if (mx != mn) {
    final d = mx - mn;
    s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
    if (mx == r) {
      h = (g - b) / d + (g < b ? 6 : 0);
    } else if (mx == g) {
      h = (b - r) / d + 2;
    } else {
      h = (r - g) / d + 4;
    }
    h /= 6;
  }
  return [h * 360, s * 100, l * 100];
}

String hslToHex(double h, double s, double l) {
  final hh = ((h % 360) + 360) % 360;
  final ss = max(0.0, min(100.0, s)) / 100;
  final ll = max(0.0, min(100.0, l)) / 100;
  final c = (1 - (2 * ll - 1).abs()) * ss;
  final x = c * (1 - ((hh / 60) % 2 - 1).abs());
  final m = ll - c / 2;
  double r;
  double g;
  double b;
  if (hh < 60) {
    r = c; g = x; b = 0;
  } else if (hh < 120) {
    r = x; g = c; b = 0;
  } else if (hh < 180) {
    r = 0; g = c; b = x;
  } else if (hh < 240) {
    r = 0; g = x; b = c;
  } else if (hh < 300) {
    r = x; g = 0; b = c;
  } else {
    r = c; g = 0; b = x;
  }
  String to(double v) => ((v + m) * 255).round().toRadixString(16).padLeft(2, '0');
  return '#${to(r)}${to(g)}${to(b)}';
}

String withL(String hex, double l) {
  final hsl = hexToHsl(hex);
  return hslToHex(hsl[0], hsl[1], l);
}

String withLS(String hex, double l, double s) {
  final hsl = hexToHsl(hex);
  return hslToHex(hsl[0], s, l);
}

Color hexColor(String hex) => Color(int.parse('FF${hex.substring(1)}', radix: 16));

// ---- preferences ----

Map<String, dynamic> _prefs(Map<String, dynamic> db) =>
    db['preferences'] is Map ? (db['preferences'] as Map).cast<String, dynamic>() : <String, dynamic>{};

/// Web body font-small / medium / large: --fs-base 13px / 15px / 17px. Used as a text scale on 15px.
double appearanceTextScale(Map<String, dynamic> db) {
  switch (_prefs(db)['fontSize']) {
    case 'small':
      return 13 / 15;
    case 'large':
      return 17 / 15;
    default:
      return 1.0;
  }
}

/// Web body radius-sharp (--r 10px), medium (20px, default) and round (26px).
/// Platform brightness, refreshed by the app on every build (see XamydayApp).
bool systemDarkNow = false;

/// Theme choice: 'system' (default on first run, follows the phone), 'light' or 'dark'.
String themeModeOf(Map<String, dynamic> db) {
  final v = db['themeMode'];
  return v == 'light' || v == 'dark' ? v as String : 'system';
}

/// True when the dark palette is showing right now.
bool isDarkActive(Map<String, dynamic> db) {
  final m = themeModeOf(db);
  return m == 'dark' || (m == 'system' && systemDarkNow);
}

double appearanceRadius(Map<String, dynamic> db) {
  switch (_prefs(db)['radius']) {
    case 'sharp':
      return 18;
    case 'round':
      return 26;
    default:
      return 20;
  }
}

/// Web applyPalette() title colours: auto follows the accent (p1, p2 in dark mode); custom uses titleCustom1/2.
List<Color> titleColors(Map<String, dynamic> db) {
  final p = _prefs(db);
  final accent = accents[p['accent']] ?? accents['blue']!;
  final dark = isDarkActive(db);
  if (p['titleAccent'] == 'custom') {
    return [
      hexColor((p['titleCustom1'] ?? '#4f7cff').toString()),
      hexColor((p['titleCustom2'] ?? '#7a5cff').toString()),
    ];
  }
  return [
    hexColor(dark ? withL(accent.p1, 68) : accent.p1),
    hexColor(dark ? withL(accent.p2, 70) : accent.p2),
  ];
}

/// Web animations switch (no-anim class when off).
bool animationsOn(Map<String, dynamic> db) => _prefs(db)['animations'] != false;

/// Page transitions off when animations are disabled (web no-anim: animation and transition none).
class NoTransitionsBuilder extends PageTransitionsBuilder {
  const NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      child;
}

/// Web applyPalette(): primary = accent p1 (in dark mode withL(p1, 68)), secondary = p2.
/// Dark surfaces follow the web's withLS values; light surfaces are white on a tinted background.
ThemeData buildAppTheme(Map<String, dynamic> db, {required bool dark}) {
  final p = _prefs(db);
  final accent = accents[p['accent']] ?? accents['blue']!;
  final p1 = dark ? withL(accent.p1, 68) : accent.p1;
  final p2 = dark ? withL(accent.p2, 70) : accent.p2;
  final String bg;
  final String card;
  final String border;
  final String text;
  if (dark) {
    bg = withLS(p1, 7, 22);
    card = withLS(p1, 14, 16);
    border = withLS(p1, 24, 18);
    text = '#eaf0ff';
  } else {
    bg = withLS(p1, 97, 60);
    card = '#ffffff';
    border = withLS(p1, 90, 45);
    text = '#16203a';
  }
  final scheme = ColorScheme.fromSeed(
    seedColor: hexColor(p1),
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: hexColor(p1),
    secondary: hexColor(p2),
    surface: hexColor(card),
    onSurface: hexColor(text),
    outline: hexColor(border),
  );
  final radius = appearanceRadius(db);
  final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
  final field = OutlineInputBorder(borderRadius: BorderRadius.circular(radius));
  const none = NoTransitionsBuilder();
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    // Web no-anim: no ripple feedback when animations are off.
    splashFactory: animationsOn(db) ? null : NoSplash.splashFactory,
    pageTransitionsTheme: animationsOn(db)
        ? null
        : const PageTransitionsTheme(builders: {
            TargetPlatform.android: none,
            TargetPlatform.iOS: none,
            TargetPlatform.windows: none,
            TargetPlatform.linux: none,
            TargetPlatform.macOS: none,
            TargetPlatform.fuchsia: none,
          }),
    scaffoldBackgroundColor: hexColor(bg),
    cardTheme: CardThemeData(
      color: hexColor(card),
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius < 20 ? 20 : radius),
        side: BorderSide(color: hexColor(border)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: field,
      enabledBorder: field,
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide(color: hexColor(p1), width: 1.6)),
      filled: true,
      fillColor: hexColor(card).withValues(alpha: dark ? 0.6 : 0.9),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: round)),
    elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(shape: round)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: round)),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: round)),
    dialogTheme: DialogThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius + 6))),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: round, elevation: 6),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: hexColor(bg),
      foregroundColor: hexColor(text),
      titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: hexColor(text)),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    ),
    dividerTheme: DividerThemeData(color: hexColor(border), space: 1),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: hexColor(text).withValues(alpha: 0.92), borderRadius: BorderRadius.circular(10)),
      textStyle: TextStyle(color: hexColor(bg), fontSize: 12, fontWeight: FontWeight.w600),
    ),
    popupMenuTheme: PopupMenuThemeData(shape: round),
    bottomSheetTheme: BottomSheetThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(radius + 6))),
    ),
  );
}
