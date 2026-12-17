// Prime Heaven Admin — design system.
//
// Rules applied here (from the installed design skills, with exact values):
//   Unslop: 4px spacing grid; one tinted neutral ramp; three text roles;
//     one accent used rarely; quiet chrome; no hue gradients, no glows,
//     no coloured shadows; nested radii (inner = outer - gap); one icon
//     set at one size and stroke; sentence case; no emoji; no hype words;
//     motion = one curve cubic-bezier(0.22,1,0.36,1), 500ms layout /
//     300ms colour, transform + opacity only.
//   Landing-page-design: spacing tokens 0/2/4/8/12/16/24/32/40/48/64/80/96;
//     Tailwind type scale; named text styles only; borders all the way
//     round or not at all; flat backgrounds; Phosphor icons; full state
//     set on every control (hover/active/focus/loading/empty/error).
//   Design-taste: one system, equal edges, real content, quiet
//     micro-interactions, no violet for its own sake (violet here is the
//     shop's real brand colour, #5D3FD3, so it stays as the one accent).
//
// JABIR'S TASTE OVERRIDES THE SKILL CAPS where they make things look thin
// (established 2026-11-26, Admin App round 3): Manrope 800 for headings
// and the wordmark, Manrope 500/700 body, Newsreader 700 for the brand
// and page titles, 26px SOLID filled icons in 40px tiles, 48px nav rows.
// No 400-weight text anywhere, no duotone/outline-only icons.
//
// Palette is the web Admin App's own tokens (client/src/theme.css):
// paper #F5F2EC, surface #FFFDF9, ink #211D19, navy #17123A.

import 'package:flutter/material.dart';

class AppColors {
  // Neutrals (warm paper ramp, tinted toward the shop floor).
  static const Color paper = Color(0xFFF5F2EC);
  static const Color surface = Color(0xFFFFFDF9);
  static const Color raised = Color(0xFFEDEAE2);
  static const Color sunken = Color(0xFFE3DED2);
  static const Color ink = Color(0xFF211D19);
  static const Color secondary = Color(0xFF5C564E);
  static const Color faint = Color(0xFF8A8478);

  // The one accent: the shop's real brand violet. Used rarely — primary
  // action, active nav row, the one number that matters, the chart line.
  static const Color accent = Color(0xFF5D3FD3);
  static const Color accentDeep = Color(0xFF4A2FB8);
  static const Color accentSoft = Color(0xFFEFECFB);

  // Navy: drawer + brand only. Never a page background.
  static const Color navy = Color(0xFF17123A);
  static const Color navyDeep = Color(0xFF100C2A);
  static const Color navyRaised = Color(0xFF221A4E);
  static const Color navyLabel = Color(0xFFB9B2C9);

  // Gold: the signature accent. One thin rule in the brand tile ONLY —
  // never under every heading (the web audit: it read as scribble).
  static const Color zari = Color(0xFFC9A24D);

  // Semantic colours, toned down to sit inside the palette.
  static const Color good = Color(0xFF2F6B45);
  static const Color goodSoft = Color(0xFFE9F2EC);
  static const Color bad = Color(0xFFA63A32);
  static const Color badSoft = Color(0xFFF8ECEA);
  static const Color warn = Color(0xFF8A6D1F);
  static const Color warnSoft = Color(0xFFF5EFDD);

  // Hairline border: ink at ~8% opacity, all the way round or not at all.
  static const Color hairline = Color(0x14211D19);
}

class AppSpacing {
  // Only these values (landing-page-design B2). Nothing between them.
  static const double s0 = 0;
  static const double s25 = 2;
  static const double s50 = 4;
  static const double s75 = 8;
  static const double s100 = 12;
  static const double s200 = 16;
  static const double s300 = 24;
  static const double s400 = 32;
  static const double s500 = 40;
  static const double s600 = 48;
  static const double s700 = 64;
  static const double s800 = 80;
  static const double s900 = 96;

  // Page edges and card padding.
  static const double page = 16;
  static const double card = 16;
  static const double cardLarge = 24;

  // Friendly aliases used by the screens (same 4px grid, same values).
  static const double xs = s50; // 4
  static const double sm = s75; // 8
  static const double md = s200; // 16
  static const double lg = s300; // 24

  // Jabir's bold rule: 48px nav rows, 26px icons in 40px tiles.
  static const double navRow = s600; // 48
  static const double iconTile = s500; // 40
  static const double iconSize = 26;
}

class AppRadii {
  // Nested radius formula: inner = outer - gap (min 4).
  static const double card = 16;
  static const double panel = 20;
  static const double control = 10;
  static const double tile = 12;
  static const double chip = 8;

  // Friendly aliases used by the screens.
  static const double sm = chip; // 8
  static const double md = tile; // 12
  static const double lg = card; // 16
  static const double pill = 999;
}

class AppMotion {
  // The one easing curve (Unslop pass 9 / landing-page-design B7).
  static const Curve curve = Cubic(0.22, 1, 0.36, 1);
  static const Duration layout = Duration(milliseconds: 500);
  static const Duration color = Duration(milliseconds: 300);
}

/// Named text styles only (landing-page-design B1). No loose size+weight
/// anywhere else in the app. Sizes are Tailwind scale steps.
class AppText {
  static const String sans = 'Manrope';
  static const String serif = 'Newsreader';
  static const String mono = 'GeistMono';

  // Page title: Newsreader 700, 30/36 (Jabir's bold rule).
  static const TextStyle pageTitle = TextStyle(
    fontFamily: serif,
    fontSize: 30,
    height: 36 / 30,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  // Section title: Manrope 800, 20/28.
  static const TextStyle sectionTitle = TextStyle(
    fontFamily: sans,
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
  );

  // Card title / list item title: Manrope 700, 16/24.
  static const TextStyle cardTitle = TextStyle(
    fontFamily: sans,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  // Body: Manrope 500, 16/24.
  static const TextStyle body = TextStyle(
    fontFamily: sans,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
  );

  // Small body: Manrope 500, 14/20.
  static const TextStyle bodySm = TextStyle(
    fontFamily: sans,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
  );

  // Secondary text: Manrope 500, 14/20, secondary colour.
  static const TextStyle bodySecondary = TextStyle(
    fontFamily: sans,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    color: AppColors.secondary,
  );

  // Caption / meta: Manrope 500, 12/16.
  static const TextStyle caption = TextStyle(
    fontFamily: sans,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    color: AppColors.faint,
  );

  // Money and figures: Geist Mono 500, tabular figures, one format (৳).
  static const TextStyle money = TextStyle(
    fontFamily: mono,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
  );
  static const TextStyle moneyLarge = TextStyle(
    fontFamily: mono,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
  );

  // Button text: Manrope 700, 16/24.
  static const TextStyle button = TextStyle(
    fontFamily: sans,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w700,
    color: Colors.white,
  );
  static const TextStyle buttonSm = TextStyle(
    fontFamily: sans,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w700,
    color: Colors.white,
  );
}

/// Icons: one set (Phosphor), solid fill, one size. The 26px / 40px tile
/// and 48px nav row are Jabir's bold rule — they override the skills'
/// 16–20px duotone caps.
class AppIcons {
  static const double size = 26;
  static const double tile = 40;
  static const double navRow = 48;
}

/// Alias text styles used by the screens. Same fonts and weights as
/// AppText, plus the extra roles the screens need (bold body, small
/// body, labels, stat values, nav labels, brand wordmark). All
/// Manrope 500/700/800 or Newsreader 700 — no 400-weight text anywhere.
class AppTextStyles {
  // Page title: Newsreader 700, 30/36.
  static const TextStyle pageTitle = AppText.pageTitle;

  // Section title: Manrope 800, 20/28.
  static const TextStyle sectionTitle = AppText.sectionTitle;

  // Brand wordmark: Manrope 800, 20/26.
  static const TextStyle brandWordmark = TextStyle(
    fontFamily: AppText.sans,
    fontSize: 20,
    height: 26 / 20,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
  );

  // Form label / stat label: Manrope 700, 14/20.
  static const TextStyle label = TextStyle(
    fontFamily: AppText.sans,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  // Small label (chips, counts): Manrope 700, 12/16.
  static const TextStyle labelSmall = TextStyle(
    fontFamily: AppText.sans,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  // Caption / meta: Manrope 500, 12/16, faint.
  static const TextStyle caption = AppText.caption;

  // Body: Manrope 500, 16/24.
  static const TextStyle body = AppText.body;

  // Bold body: Manrope 700, 16/24.
  static const TextStyle bodyBold = TextStyle(
    fontFamily: AppText.sans,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  // Small body: Manrope 500, 14/20, secondary colour.
  static const TextStyle bodySmall = AppText.bodySecondary;

  // Big stat number: Manrope 800, 28/34.
  static const TextStyle statValue = TextStyle(
    fontFamily: AppText.sans,
    fontSize: 28,
    height: 34 / 28,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
  );

  // Nav row label: Manrope 700, 15/22.
  static const TextStyle navLabel = TextStyle(
    fontFamily: AppText.sans,
    fontSize: 15,
    height: 22 / 15,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );
}

/// The app ThemeData. Light only — the admin is a daylight shop tool.
ThemeData appTheme() {
  const colorScheme = ColorScheme.light(
    primary: AppColors.accent,
    onPrimary: Colors.white,
    secondary: AppColors.navy,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    error: AppColors.bad,
  );
  return ThemeData(
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.paper,
    fontFamily: AppText.sans,
    useMaterial3: true,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: AppText.sectionTitle,
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: const BorderSide(color: AppColors.hairline),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        textStyle: AppText.button,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s100,
          vertical: AppSpacing.s75,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        textStyle: AppText.button.copyWith(color: AppColors.ink),
        side: const BorderSide(color: AppColors.hairline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s100,
          vertical: AppSpacing.s75,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      hintStyle: const TextStyle(color: Color(0xFF9A94A8), fontWeight: FontWeight.w400),
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.control),
        borderSide: const BorderSide(color: AppColors.hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.control),
        borderSide: const BorderSide(color: AppColors.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.control),
        borderSide: const BorderSide(color: AppColors.accent, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s100,
        vertical: AppSpacing.s100,
      ),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.hairline),
  );
}

/// Formats taka in the one money format used everywhere: ৳1,234.
String formatTaka(num value) {
  final negative = value < 0;
  var n = value.abs().truncate();
  final parts = <String>[];
  while (n >= 1000) {
    parts.add((n % 1000).toString().padLeft(3, '0'));
    n ~/= 1000;
  }
  parts.add(n.toString());
  final joined = parts.reversed.join(',');
  return '৳${negative ? '-' : ''}$joined';
}

/// Short relative time ("2h ago", "3d ago") for list meta.
String timeAgo(DateTime? dt) {
  if (dt == null) return '';
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 30) return '${diff.inDays}d ago';
  return '${dt.day}/${dt.month}/${dt.year}';
}
