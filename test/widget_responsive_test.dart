import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:osja_vpn/main.dart';
import 'package:osja_vpn/services/auth_service.dart';
import 'package:osja_vpn/services/sound_service.dart';
import 'package:osja_vpn/services/storage_service.dart';
import 'package:osja_vpn/state/auth_controller.dart';
import 'package:osja_vpn/state/settings_controller.dart';
import 'package:osja_vpn/state/vpn_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final sizes = <String, Size>{
    'small-320x568': const Size(320, 568),
    'android-360x800': const Size(360, 800),
    'iphone-390x844': const Size(390, 844),
    'landscape-568x320': const Size(568, 320),
    'tablet-768x1024': const Size(768, 1024),
    'tablet-1024x768': const Size(1024, 768),
  };

  for (final entry in sizes.entries) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('All tabs fit ${entry.key} textScale=$scale', (tester) async {
        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = scale;

        SharedPreferences.setMockInitialValues({});
        final sound = SoundService(disablePlatformAudio: true);
        final settings = SettingsController(sound: sound);
        final vpn = VpnController(sound: sound);
        final auth = AuthController(
          authService: AuthService(),
          storage: StorageService(),
          sound: sound,
          getBaseUrl: () => '',
          getGroupUrl: () => 'https://t.me/test_group',
          openExternal: (uri) async => true,
        );

        await tester.runAsync(() async {
          await settings.load();
          await vpn.init();
        });
        auth.enterDebugPreview();

        await tester.pumpWidget(OsjaApp(settings: settings, auth: auth, vpn: vpn, sound: sound));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        expect(find.text('OsjaVPN'), findsWidgets);
        expect(tester.takeException(), isNull, reason: 'Home overflow ${entry.key} scale=$scale');

        final navDests = find.byType(NavigationDestination);
        if (navDests.evaluate().isNotEmpty) {
          for (var i = 1; i < 4; i++) {
            await tester.tap(navDests.at(i));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 120));
            expect(tester.takeException(), isNull, reason: 'Tab $i overflow ${entry.key} scale=$scale');
          }
        } else {
          for (final icon in [Icons.dns_outlined, Icons.widgets_outlined, Icons.tune_rounded]) {
            await tester.tap(find.byIcon(icon).first);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 120));
            expect(tester.takeException(), isNull, reason: 'Rail $icon overflow ${entry.key} scale=$scale');
          }
        }

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        auth.dispose();
        vpn.dispose();
        settings.dispose();
        sound.dispose();
      });
    }
  }

  testWidgets('Telegram gate screen fits small phone without overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.2;
    SharedPreferences.setMockInitialValues({});
    final sound = SoundService(disablePlatformAudio: true);
    final settings = SettingsController(sound: sound);
    final vpn = VpnController(sound: sound);
    final auth = AuthController(
      authService: AuthService(),
      storage: StorageService(),
      sound: sound,
      getBaseUrl: () => '',
      getGroupUrl: () => 'https://t.me/test_group',
      openExternal: (uri) async => true,
    );
    await tester.runAsync(() async {
      await settings.load();
      await auth.init();
    });
    await tester.pumpWidget(OsjaApp(settings: settings, auth: auth, vpn: vpn, sound: sound));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.textContaining('Telegram'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Tapping check-now without backend shows a helpful error banner instead of crashing.
    final checkBtn = find.text('ពិនិត្យឡើងវិញឥឡូវនេះ');
    await tester.ensureVisible(checkBtn);
    await tester.pump();
    await tester.tap(checkBtn);
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    auth.dispose();
    vpn.dispose();
    settings.dispose();
    sound.dispose();
  });

  testWidgets('Language toggle switches UI between Khmer and English', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sound = SoundService(disablePlatformAudio: true);
    final settings = SettingsController(sound: sound);
    final vpn = VpnController(sound: sound);
    final auth = AuthController(
      authService: AuthService(),
      storage: StorageService(),
      sound: sound,
      getBaseUrl: () => '',
      getGroupUrl: () => 'https://t.me/test_group',
      openExternal: (uri) async => true,
    );
    await tester.runAsync(() => settings.load());
    auth.enterDebugPreview();
    await tester.pumpWidget(OsjaApp(settings: settings, auth: auth, vpn: vpn, sound: sound));
    await tester.pump();
    expect(find.text('ទំព័រដើម'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.language_rounded));
    await tester.pump();
    expect(find.text('Home'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    auth.dispose();
    vpn.dispose();
    settings.dispose();
    sound.dispose();
  });
}
