import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/config/app_config.dart';
import '../core/l10n/l10n.dart';
import '../core/l10n/locale_controller.dart';
import '../core/supabase/supabase_providers.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../features/notifications/push_service.dart';
import 'brand_theme.dart';
import 'router.dart';

/// The phone app for staff, mentors and outlet and area managers.
class AsahApp extends ConsumerStatefulWidget {
  const AsahApp({super.key});

  /// Wraps every screen, above dialogs and sheets. Integration tests use it to
  /// add captions to demo recordings; the app never sets it.
  @visibleForTesting
  static Widget Function(Widget app)? debugWrapper;

  @override
  ConsumerState<AsahApp> createState() => _AsahAppState();
}

class _AsahAppState extends ConsumerState<AsahApp> {
  static final _themes = <BrandTheme, ThemeData>{};

  @override
  void initState() {
    super.initState();
    PushService.start(
      db: ref.read(supabaseProvider),
      open: (route) => ref.read(routerProvider).push(route),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    // Screens read AppColors directly, so a new brand (sign-in, sign-out)
    // switches the palette and rebuilds everything below the key.
    final brand = ref.watch(brandThemeProvider);
    final palette = brand.palette;
    AppColors.use(palette);
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: _themes.putIfAbsent(brand, () => AppTheme.of(palette)),
      // The palette swaps at once (AppColors is global); animating between two
      // brands' themes would only lerp text styles that do not match and throw.
      themeAnimationDuration: Duration.zero,
      routerConfig: ref.watch(routerProvider),
      locale: locale ?? const Locale('id'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) {
        Intl.defaultLocale = Localizations.localeOf(context).languageCode;
        final app = AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.overlay(palette),
          child: KeyedSubtree(key: ValueKey(brand), child: child ?? const SizedBox.shrink()),
        );
        return AsahApp.debugWrapper?.call(app) ?? app;
      },
    );
  }
}
