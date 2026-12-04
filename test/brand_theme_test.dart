import 'package:asah/app/brand_theme.dart';
import 'package:asah/core/offline/local_store.dart';
import 'package:asah/core/supabase/supabase_providers.dart';
import 'package:asah/core/theme/app_colors.dart';
import 'package:asah/features/session/models.dart';
import 'package:asah/features/session/session_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Staff and outlet managers see their outlet's brand; HQ, area managers and
/// the sign-in screen see ASAH.
void main() {
  const renon = Outlet(id: 'renon', name: 'YUME Renon', brandId: 'yume', areaId: 'a', brandTheme: BrandTheme.yume);
  const nelayan =
      Outlet(id: 'bn', name: 'Bandar Nelayan', brandId: 'bn', areaId: 'a', brandTheme: BrandTheme.bandarNelayan);
  const other = Outlet(id: 'x', name: 'Other', brandId: 'x', areaId: 'a');
  const outlets = {'renon': renon, 'bn': nelayan, 'x': other};

  Future<ProviderContainer> signedIn(String? uid, Session? session, {Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    final store = await LocalStore.open();
    final c = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      currentUserIdProvider.overrideWith((ref) => uid),
      sessionProvider.overrideWith((ref) async => session),
    ]);
    addTearDown(c.dispose);
    await c.read(sessionProvider.future);
    return c;
  }

  Session person(String? outletId) => Session(
        profile: Profile(id: 'u', fullName: 'Made Ayu', outletId: outletId),
        grants: const [],
        outlets: outlets,
      );

  test('the brands table picks the look; unknown values fall back to ASAH', () {
    expect(BrandTheme.fromKey('yume'), BrandTheme.yume);
    expect(BrandTheme.fromKey(null), BrandTheme.asah);
    expect(BrandTheme.fromKey('bandar_nelayan'), BrandTheme.bandarNelayan);
    expect(BrandTheme.fromKey('someday'), BrandTheme.asah);
    for (final o in [renon, nelayan]) {
      expect(Outlet.fromJson(o.toJson()).brandTheme, o.brandTheme, reason: 'kept in the offline session cache');
    }
  });

  test('YUME staff get the YUME look and it is remembered for next launch', () async {
    final c = await signedIn('u', person('renon'));
    expect(c.read(brandThemeProvider), BrandTheme.yume);
    expect(c.read(localStoreProvider).getString('pref:brand_theme:u'), 'yume');
  });

  test('Bandar Nelayan staff get theirs, stored under the database key', () async {
    final c = await signedIn('u', person('bn'));
    expect(c.read(brandThemeProvider), BrandTheme.bandarNelayan);
    expect(c.read(localStoreProvider).getString('pref:brand_theme:u'), 'bandar_nelayan');
  });

  test('brands without a look, HQ and signed-out screens get ASAH', () async {
    expect((await signedIn('u', person('x'))).read(brandThemeProvider), BrandTheme.asah);
    expect((await signedIn('u', person(null))).read(brandThemeProvider), BrandTheme.asah);
    expect((await signedIn(null, null)).read(brandThemeProvider), BrandTheme.asah);
  });

  test('before the session loads, the remembered look is used', () async {
    SharedPreferences.setMockInitialValues({'pref:brand_theme:u': 'bandar_nelayan'});
    final store = await LocalStore.open();
    final c = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      currentUserIdProvider.overrideWith((ref) => 'u'),
      sessionProvider.overrideWith((ref) => Future<Session?>.delayed(const Duration(days: 1))),
    ]);
    addTearDown(c.dispose);
    expect(c.read(brandThemeProvider), BrandTheme.bandarNelayan);
  });
}
