import 'package:flutter/material.dart';

/// Brand looks built into the app. `brands.theme` in the database picks one;
/// brands without a theme, and people not tied to one outlet (HQ, area
/// managers), get [asah].
enum BrandTheme {
  asah,
  yume;

  static BrandTheme fromKey(String? key) =>
      values.where((t) => t.name == key).firstOrNull ?? BrandTheme.asah;

  BrandPalette get palette => switch (this) {
        BrandTheme.asah => BrandPalette.asah,
        BrandTheme.yume => BrandPalette.yume,
      };
}

class BrandPalette {
  const BrandPalette({
    required this.brightness,
    required this.primary,
    required this.primaryDark,
    required this.primarySoft,
    required this.onPrimary,
    required this.onPrimaryMuted,
    required this.accent,
    required this.onAccent,
    required this.hero,
    required this.onHero,
    required this.background,
    required this.surface,
    required this.surfaceSunken,
    required this.navBar,
    required this.border,
    required this.divider,
    required this.track,
    required this.inputBorder,
    required this.dashed,
    required this.text,
    required this.textStrong,
    required this.textSecondary,
    required this.textMuted,
    required this.icon,
    required this.info,
    required this.infoSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerDark,
    required this.dangerSoft,
    required this.dangerBorder,
    required this.belowTarget,
    required this.videoBackground,
    required this.photoPlaceholder,
    required this.bodyFont,
    this.displayFont,
    this.seal,
    this.pattern = false,
    this.pillButtons = false,
  });

  final Brightness brightness;
  final Color primary, primaryDark, primarySoft, onPrimary, onPrimaryMuted, accent, onAccent, hero, onHero;
  final Color background, surface, surfaceSunken, navBar, border, divider, track, inputBorder, dashed;
  final Color text, textStrong, textSecondary, textMuted, icon;
  final Color info, infoSoft, warning, warningSoft, danger, dangerDark, dangerSoft, dangerBorder, belowTarget;
  final Color videoBackground, photoPlaceholder;

  /// Google Fonts family for body text and controls.
  final String bodyFont;

  /// Google Fonts family for titles and big numbers; [bodyFont] when null.
  final String? displayFont;

  /// Character shown in a square seal next to the outlet name (YUME: 夢).
  final String? seal;

  /// Draws the seigaiha wave pattern behind tab headers.
  final bool pattern;

  /// Fully rounded buttons instead of rounded rectangles.
  final bool pillButtons;

  bool get dark => brightness == Brightness.dark;

  /// Brand ornaments on: seal, kanji beside section titles, outlined avatars.
  bool get ornate => seal != null;

  /// Palette from the ASAH design canvas.
  static const asah = BrandPalette(
    brightness: Brightness.light,
    primary: Color(0xFF0E5A4B),
    primaryDark: Color(0xFF0A4338),
    primarySoft: Color(0xFFE3EFEA),
    onPrimary: Colors.white,
    onPrimaryMuted: Color(0xFFCFE3DC),
    accent: Color(0xFFF4B860),
    onAccent: Color(0xFF3D2A08),
    hero: Color(0xFF0E5A4B),
    onHero: Colors.white,
    background: Color(0xFFF6F5F1),
    surface: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFFAFAF7),
    navBar: Color(0xFFFFFFFF),
    border: Color(0xFFE4E2DC),
    divider: Color(0xFFEDEBE5),
    track: Color(0xFFEDEBE5),
    inputBorder: Color(0xFFD6D3CC),
    dashed: Color(0xFFA9AEA9),
    text: Color(0xFF1A1D1B),
    textStrong: Color(0xFF3A403D),
    textSecondary: Color(0xFF5B615E),
    textMuted: Color(0xFF6B716E),
    icon: Color(0xFF8A8F8C),
    info: Color(0xFF1D4F86),
    infoSoft: Color(0xFFEAF1F8),
    warning: Color(0xFF92400E),
    warningSoft: Color(0xFFFDF0DC),
    danger: Color(0xFFB42318),
    dangerDark: Color(0xFF8F1C13),
    dangerSoft: Color(0xFFFDECEA),
    dangerBorder: Color(0xFFF3C4BE),
    belowTarget: Color(0xFFC2410C),
    videoBackground: Color(0xFF1F2A26),
    photoPlaceholder: Color(0xFFDCD9D1),
    bodyFont: 'Plus Jakarta Sans',
  );

  /// YUME "Sumi & Kin" (墨と金): ink-black ground, gold for brand and action,
  /// vermilion only for what is late or wrong.
  static const yume = BrandPalette(
    brightness: Brightness.dark,
    primary: Color(0xFFC9A45C), // kin
    primaryDark: Color(0xFFE3C98A), // kin light (hover / pressed on dark)
    primarySoft: Color(0xFF2A2314),
    onPrimary: Color(0xFF0E0D0B),
    onPrimaryMuted: Color(0xFFA39B8B),
    accent: Color(0xFFC9A45C),
    onAccent: Color(0xFF0E0D0B),
    hero: Color(0xFF1A1710),
    onHero: Color(0xFFF3EDE1),
    background: Color(0xFF0E0D0B), // sumi
    surface: Color(0xFF17150F), // urushi
    surfaceSunken: Color(0xFF12110D),
    navBar: Color(0xFF0A0907),
    border: Color(0xFF2E281D),
    divider: Color(0xFF262117),
    track: Color(0xFF2A2519),
    inputBorder: Color(0xFF3A3224),
    dashed: Color(0xFF5C5548),
    text: Color(0xFFF3EDE1), // washi
    textStrong: Color(0xFFE6DFD1),
    textSecondary: Color(0xFFA39B8B), // ishi
    textMuted: Color(0xFF8C8476),
    icon: Color(0xFF8C8476),
    info: Color(0xFF8FB3DC),
    infoSoft: Color(0xFF141C26),
    warning: Color(0xFFE0A84E),
    warningSoft: Color(0xFF2A2111),
    danger: Color(0xFFEF7A62), // shu
    dangerDark: Color(0xFFF29A86),
    dangerSoft: Color(0xFF2A1812),
    dangerBorder: Color(0xFF6B3226),
    belowTarget: Color(0xFFE5674E),
    videoBackground: Color(0xFF0A0907),
    photoPlaceholder: Color(0xFF2A2519),
    bodyFont: 'Zen Kaku Gothic New',
    displayFont: 'Shippori Mincho',
    seal: '夢',
    pattern: true,
    pillButtons: true,
  );
}
