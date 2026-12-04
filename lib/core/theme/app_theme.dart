import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static const radiusCard = 18.0;
  static const radiusTile = 16.0;
  static const radiusButton = 14.0;
  static const radiusInput = 12.0;

  /// Families shipped in the app (pubspec `fonts:`); others come from Google Fonts.
  static const bundledFonts = {'ShipporiMincho', 'ZenKakuGothicNew', 'NotoSerifSC', 'NotoSansSC'};

  static TextStyle font(String family, [TextStyle style = const TextStyle()]) =>
      bundledFonts.contains(family) ? style.copyWith(fontFamily: family) : GoogleFonts.getFont(family, textStyle: style);

  /// Title / big-number style in the brand's display face (YUME: Shippori
  /// Mincho). Falls back to the body face for brands without one.
  static TextStyle display({double fontSize = 21, FontWeight? fontWeight, Color? color, double? height}) {
    final p = AppColors.palette;
    final style = TextStyle(
        fontSize: fontSize, fontWeight: fontWeight ?? p.displayWeight, color: color ?? p.titleColor, height: height);
    return font(p.displayFont ?? p.bodyFont, style);
  }

  /// Status bar icons readable on the palette's background.
  static SystemUiOverlayStyle overlay(BrandPalette p) => p.dark
      ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
      : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent);

  /// The ASAH theme (sign-in, HQ, area managers).
  static ThemeData light() => of(BrandPalette.asah);

  /// The theme of [p], the palette [AppColors] is using.
  static ThemeData of(BrandPalette p) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: p.primary,
        brightness: p.brightness,
        primary: p.primary,
        onPrimary: p.onPrimary,
        secondary: p.accent,
        onSecondary: p.onAccent,
        surface: p.surface,
        onSurface: p.text,
        onSurfaceVariant: p.textSecondary,
        outline: p.inputBorder,
        outlineVariant: p.border,
        error: p.danger,
      ),
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      dialogTheme: DialogThemeData(backgroundColor: p.surface),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.surface, surfaceTintColor: Colors.transparent),
    );
    final text = (bundledFonts.contains(p.bodyFont)
            ? base.textTheme.apply(fontFamily: p.bodyFont)
            : GoogleFonts.getTextTheme(p.bodyFont, base.textTheme))
        .apply(
      bodyColor: p.text,
      displayColor: p.text,
    );
    TextStyle? title(TextStyle? s) => p.displayFont == null
        ? s
        : font(p.displayFont!, s?.copyWith(fontWeight: p.displayWeight, color: p.titleColor) ?? const TextStyle());

    final buttonShape = p.pillButtons
        ? const StadiumBorder()
        : RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusButton));
    const buttonText = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);

    return base.copyWith(
      textTheme: text.copyWith(
        headlineMedium: title(text.headlineMedium?.copyWith(fontSize: 24, fontWeight: FontWeight.w800)),
        titleLarge: title(text.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
        titleMedium: text.titleMedium?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
        titleSmall: text.titleSmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
        bodyLarge: text.bodyLarge?.copyWith(fontSize: 16),
        bodyMedium: text.bodyMedium?.copyWith(fontSize: 14),
        bodySmall: text.bodySmall?.copyWith(fontSize: 13, color: p.textSecondary),
        labelSmall: text.labelSmall?.copyWith(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.surface,
        foregroundColor: p.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: overlay(p),
        titleTextStyle: font(
            p.displayFont ?? p.bodyFont,
            TextStyle(
                fontSize: 18,
                fontWeight: p.displayFont == null ? FontWeight.w700 : p.displayWeight,
                color: p.titleColor)),
        shape: Border(bottom: BorderSide(color: p.border)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          disabledBackgroundColor: p.track,
          disabledForegroundColor: p.textMuted,
          minimumSize: const Size.fromHeight(52),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.pillButtons ? p.primary : p.text,
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: p.pillButtons ? p.primary : p.inputBorder, width: p.pillButtons ? 1 : 1.5),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: TextStyle(color: p.textMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: BorderSide(color: p.inputBorder, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: BorderSide(color: p.inputBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusInput),
          borderSide: BorderSide(color: p.danger, width: 1.5),
        ),
        labelStyle: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.navBar,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.solidAccents ? p.primary : p.primarySoft,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600,
              color: states.contains(WidgetState.selected) ? p.primary : p.textSecondary,
            )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? (p.solidAccents ? p.onPrimary : p.primary)
                  : p.textSecondary,
            )),
      ),
      dividerTheme: DividerThemeData(color: p.divider, thickness: 1, space: 1),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary),
      // Brand looks: brand-colored action button and selected segment instead
      // of the containers Material derives from the seed (ASAH keeps those).
      floatingActionButtonTheme: p.ornate
          ? FloatingActionButtonThemeData(
              backgroundColor: p.primary,
              foregroundColor: p.onPrimary,
              shape: p.pillButtons ? const StadiumBorder() : null,
              extendedTextStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            )
          : null,
      segmentedButtonTheme: p.ornate
          ? SegmentedButtonThemeData(
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: p.primarySoft,
                selectedForegroundColor: p.primary,
                foregroundColor: p.textSecondary,
                side: BorderSide(color: p.inputBorder),
              ),
            )
          : null,
      chipTheme: base.chipTheme.copyWith(
        side: BorderSide(color: p.inputBorder, width: 1.5),
        selectedColor: p.primarySoft,
        shape: const StadiumBorder(),
      ),
    );
  }
}
