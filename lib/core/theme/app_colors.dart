import 'package:flutter/material.dart';

import 'brand_palette.dart';

export 'brand_palette.dart' show BrandPalette, BrandPattern, BrandTheme;

/// The colors of the active brand (see [BrandPalette]). Screens read them as
/// `AppColors.primary`; the app sets the palette from the signed-in person's
/// outlet and rebuilds every screen when it changes (sign-in, sign-out).
class AppColors {
  AppColors._();

  static BrandPalette _p = BrandPalette.asah;
  static BrandPalette get palette => _p;
  static void use(BrandPalette palette) => _p = palette;

  static Color get primary => _p.primary;
  static Color get primaryDark => _p.primaryDark;
  static Color get primarySoft => _p.primarySoft;
  static Color get onPrimary => _p.onPrimary;
  static Color get onPrimaryMuted => _p.onPrimaryMuted;
  static Color get accent => _p.accent;
  static Color get onAccent => _p.onAccent;
  static Color get hero => _p.hero;
  static Color get onHero => _p.onHero;

  static Color get background => _p.background;
  static Color get surface => _p.surface;
  static Color get surfaceSunken => _p.surfaceSunken;
  static Color get navBar => _p.navBar;
  static Color get border => _p.border;
  static Color get divider => _p.divider;
  static Color get track => _p.track;
  static Color get inputBorder => _p.inputBorder;
  static Color get dashed => _p.dashed;

  static Color get text => _p.text;
  static Color get textStrong => _p.textStrong;
  static Color get textSecondary => _p.textSecondary;
  static Color get textMuted => _p.textMuted;
  static Color get icon => _p.icon;

  static Color get info => _p.info;
  static Color get infoSoft => _p.infoSoft;
  static Color get warning => _p.warning;
  static Color get warningSoft => _p.warningSoft;
  static Color get danger => _p.danger;
  static Color get dangerDark => _p.dangerDark;
  static Color get dangerSoft => _p.dangerSoft;
  static Color get dangerBorder => _p.dangerBorder;
  static Color get belowTarget => _p.belowTarget;
  static Color get success => _p.success;
  static Color get successSoft => _p.successSoft;

  static Color get videoBackground => _p.videoBackground;
  static Color get photoPlaceholder => _p.photoPlaceholder;
}
