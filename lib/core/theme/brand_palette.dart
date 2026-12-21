import 'package:flutter/material.dart';

/// Brand looks built into the app. `brands.theme` in the database picks one;
/// brands without a theme, and people not tied to one outlet (HQ, area
/// managers), get [asah].
enum BrandTheme {
  asah,
  yume,
  bandarNelayan('bandar_nelayan');

  const BrandTheme([this._key]);
  final String? _key;

  /// The value in `brands.theme`.
  String get key => _key ?? name;

  static BrandTheme fromKey(String? key) =>
      values.where((t) => t.key == key).firstOrNull ?? BrandTheme.asah;

  BrandPalette get palette => switch (this) {
        BrandTheme.asah => BrandPalette.asah,
        BrandTheme.yume => BrandPalette.yume,
        BrandTheme.bandarNelayan => BrandPalette.bandarNelayan,
      };
}

/// Decorative line pattern of a brand.
enum BrandPattern {
  none,

  /// YUME: seigaiha (青海波) scales behind the top of every tab, fading down.
  seigaiha,

  /// Bandar Nelayan: shuiwen (水纹) water ripples on the navy header band.
  ripple,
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
    required this.success,
    required this.successSoft,
    required this.videoBackground,
    required this.photoPlaceholder,
    required this.bodyFont,
    this.displayFont,
    this.displayWeight = FontWeight.w600,
    this.titleTint,
    this.seal,
    this.sealDouble = false,
    this.ornaments = const {},
    this.ornamentTint,
    this.pattern = BrandPattern.none,
    this.patternOpacity = 0.16,
    this.band = false,
    this.bandRaised,
    this.bandLine,
    this.pillButtons = false,
    this.solidAccents = false,
    this.filledChips = false,
    this.raisedTiles = false,
    this.cardRadius = 14,
    this.featureCard,
    this.featureBorder,
  });

  final Brightness brightness;
  final Color primary, primaryDark, primarySoft, onPrimary, onPrimaryMuted, accent, onAccent, hero, onHero;
  final Color background, surface, surfaceSunken, navBar, border, divider, track, inputBorder, dashed;
  final Color text, textStrong, textSecondary, textMuted, icon;
  final Color info, infoSoft, warning, warningSoft, danger, dangerDark, dangerSoft, dangerBorder, belowTarget;

  /// Good results only (done, passed, on track, clean): never for buttons.
  final Color success, successSoft;
  final Color videoBackground, photoPlaceholder;

  /// Font family for body text and controls: one bundled in the app
  /// (pubspec `fonts:`) or else a Google Fonts family fetched at runtime.
  final String bodyFont;

  /// Font family for titles and big numbers; [bodyFont] when null.
  final String? displayFont;
  final FontWeight displayWeight;

  /// Color of titles and big numbers when not [text] (Bandar Nelayan: navy).
  final Color? titleTint;
  Color get titleColor => titleTint ?? text;

  /// Character shown in a square seal next to the outlet name (YUME: 夢).
  final String? seal;

  /// Seal in a double frame (Bandar Nelayan 渔) instead of a single line.
  final bool sealDouble;

  /// Small characters beside section titles, by section: today, checklists,
  /// issues, training.
  final Map<String, String> ornaments;
  final Color? ornamentTint;
  Color get ornamentColor => ornamentTint ?? primary;

  final BrandPattern pattern;
  final double patternOpacity;

  /// Brand-colored band behind the manager Today header and its stat tiles.
  final bool band;

  /// Raised surface and hairline on the band (bell button).
  final Color? bandRaised, bandLine;

  /// Fully rounded buttons instead of rounded rectangles.
  final bool pillButtons;

  /// Filled brand avatars, icon tiles and nav indicator (instead of soft/outlined).
  final bool solidAccents;

  /// Late/missed chips get a soft red fill as well as the red outline.
  final bool filledChips;

  /// Stat tiles float with a soft shadow (they overlap the band).
  final bool raisedTiles;

  final double cardRadius;

  /// Background and border of highlighted cards (AI photo check entry).
  final Color? featureCard, featureBorder;

  bool get dark => brightness == Brightness.dark;

  /// Brand ornaments on: seal, characters beside section titles, brand avatars.
  bool get ornate => seal != null;

  /// Default look (sign-in, HQ, area managers): the PT Juta Berlian colour
  /// guideline (December 2026). Plum is for what you can tap or where you
  /// are; loss / gain / warning colours only for status; IBM Plex Sans.
  static const asah = BrandPalette(
    brightness: Brightness.light,
    primary: Color(0xFF9B295F), // Plum
    primaryDark: Color(0xFF7F204A), // Deep plum
    primarySoft: Color(0xFFF8EBF1), // Soft plum
    onPrimary: Colors.white,
    onPrimaryMuted: Color(0xFFF0D3E0),
    accent: Color(0xFFC4A36F), // Gold (only on plum / as a fill; never under white text)
    onAccent: Color(0xFF2B1722),
    hero: Color(0xFF7F204A),
    onHero: Colors.white,
    background: Color(0xFFF8F6F7), // Page
    surface: Color(0xFFFFFFFF), // Surface
    surfaceSunken: Color(0xFFFBF9FA),
    navBar: Color(0xFFFFFFFF),
    border: Color(0xFFE3DADE), // Line
    divider: Color(0xFFEDE6E9),
    track: Color(0xFFEDE6E9),
    inputBorder: Color(0xFFD6CAD0),
    dashed: Color(0xFFA8979F),
    text: Color(0xFF2B1722), // Ink
    textStrong: Color(0xFF3F2A35),
    textSecondary: Color(0xFF6C5A64), // Muted
    textMuted: Color(0xFF6C5A64),
    icon: Color(0xFF8A7882),
    info: Color(0xFF7F204A),
    infoSoft: Color(0xFFF8EBF1), // Soft plum: info notes
    warning: Color(0xFF7D5A12),
    warningSoft: Color(0xFFF8F0DC),
    danger: Color(0xFFB93A0A), // Loss / error
    dangerDark: Color(0xFF8E2C07),
    dangerSoft: Color(0xFFFDEBE2),
    dangerBorder: Color(0xFFF2C6B2),
    belowTarget: Color(0xFFB93A0A),
    success: Color(0xFF2A7350),
    successSoft: Color(0xFFE2F1E8),
    videoBackground: Color(0xFF2B1722),
    photoPlaceholder: Color(0xFFE3DADE),
    bodyFont: 'IBM Plex Sans',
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
    success: Color(0xFF86C49A),
    successSoft: Color(0xFF15241A),
    videoBackground: Color(0xFF0A0907),
    photoPlaceholder: Color(0xFF2A2519),
    bodyFont: 'ZenKakuGothicNew',
    displayFont: 'ShipporiMincho',
    seal: '夢',
    ornaments: {'today': '今日', 'checklists': '点検', 'issues': '課題', 'training': '研修'},
    pattern: BrandPattern.seigaiha,
    pillButtons: true,
    featureCard: Color(0xFF1A1710),
    featureBorder: Color(0xFF5A4A2C),
  );

  /// Bandar Nelayan "Navy & Bone" (藏青与骨白): a navy harbour header over a
  /// bone-white page, water ripples on the header, cinnabar only for late.
  static const bandarNelayan = BrandPalette(
    brightness: Brightness.light,
    primary: Color(0xFF14284B), // navy
    primaryDark: Color(0xFF0E1D38),
    primarySoft: Color(0xFFE4E9F2), // navy tint
    onPrimary: Color(0xFFF3EEE3), // bone
    onPrimaryMuted: Color(0xFFB8C2D6),
    accent: Color(0xFFC9D2E2),
    onAccent: Color(0xFF14284B),
    hero: Color(0xFF14284B),
    onHero: Color(0xFFF3EEE3),
    background: Color(0xFFF3EEE3), // bone
    surface: Color(0xFFFBF9F4), // bone card
    surfaceSunken: Color(0xFFF7F3EA),
    navBar: Color(0xFFFBF9F4),
    border: Color(0xFFE2DACB),
    divider: Color(0xFFECE5D8),
    track: Color(0xFFE8E1D3),
    inputBorder: Color(0xFFD6CDBB),
    dashed: Color(0xFFB5AE9F),
    text: Color(0xFF1B2333),
    textStrong: Color(0xFF2A3346),
    textSecondary: Color(0xFF4C5468), // slate
    textMuted: Color(0xFF636A7A),
    icon: Color(0xFF636A7A),
    info: Color(0xFF2F5A8F),
    infoSoft: Color(0xFFE9EDF4),
    warning: Color(0xFF8A5A12),
    warningSoft: Color(0xFFF8ECD6),
    danger: Color(0xFFA82E1C), // cinnabar text
    dangerDark: Color(0xFF8E2617),
    dangerSoft: Color(0xFFFBEAE5),
    dangerBorder: Color(0xFFE7B9AE),
    belowTarget: Color(0xFFB4321F),
    success: Color(0xFF2F6B45),
    successSoft: Color(0xFFE3EEE2),
    videoBackground: Color(0xFF14284B),
    photoPlaceholder: Color(0xFFE2DACB),
    bodyFont: 'NotoSansSC',
    displayFont: 'NotoSerifSC',
    displayWeight: FontWeight.w700,
    titleTint: Color(0xFF14284B),
    seal: '渔',
    sealDouble: true,
    ornaments: {'today': '今日', 'checklists': '检查', 'issues': '问题', 'training': '培训'},
    ornamentTint: Color(0xFF636A7A),
    pattern: BrandPattern.ripple,
    patternOpacity: 0.14,
    band: true,
    bandRaised: Color(0xFF1C3460),
    bandLine: Color(0xFF3B5079),
    pillButtons: true,
    solidAccents: true,
    filledChips: true,
    raisedTiles: true,
    cardRadius: 12,
    featureCard: Color(0xFFE9EDF4),
    featureBorder: Color(0xFFC9D2E2),
  );
}
