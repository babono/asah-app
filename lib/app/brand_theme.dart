import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/offline/local_store.dart';
import '../core/supabase/supabase_providers.dart';
import '../core/theme/brand_palette.dart';
import '../features/session/session_provider.dart';

/// The look of the app for the signed-in person: the brand of their own
/// outlet. HQ and area managers (no outlet of their own) and the sign-in
/// screen use ASAH. Remembered per person so the app opens in the right
/// colors before the session has loaded.
final brandThemeProvider = Provider<BrandTheme>((ref) {
  final uid = ref.watch(currentUserIdProvider);
  if (uid == null) return BrandTheme.asah;
  final store = ref.watch(localStoreProvider);
  final key = 'pref:brand_theme:$uid';
  final session = ref.watch(sessionProvider).value;
  if (session == null) return BrandTheme.fromKey(store.getString(key));
  final outletId = session.profile.outletId;
  final theme = outletId == null ? BrandTheme.asah : session.outlets[outletId]?.brandTheme ?? BrandTheme.asah;
  if (store.getString(key) != theme.name) unawaited(store.setString(key, theme.name));
  return theme;
});
