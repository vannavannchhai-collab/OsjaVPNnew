import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:osja_vpn/services/auth_service.dart';
import 'package:osja_vpn/services/sound_service.dart';
import 'package:osja_vpn/services/storage_service.dart';
import 'package:osja_vpn/state/auth_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late bool isMember;
  late bool allowVerifyToken;
  late List<String> openedUrls;

  MockClient buildMock() {
    return MockClient((req) async {
      final path = req.url.path;
      if (path == '/api/auth/start') {
        return http.Response(
          jsonEncode({
            'ok': true,
            'nonce': 'nonce123',
            'pollKey': 'pollsecret',
            'verifyUrl': 'https://t.me/OsjaVPNBot?start=osja_nonce123',
            'groupUrl': 'https://t.me/osjavpn_group',
          }),
          200,
        );
      }
      if (path == '/api/auth/poll') {
        if (!isMember) {
          return http.Response(jsonEncode({'ok': true, 'status': 'not_member'}), 200);
        }
        return http.Response(
          jsonEncode({
            'ok': true,
            'status': 'ok',
            'token': 'session.jwt.token',
            'user': {'id': 42, 'first_name': 'Sok', 'username': 'sok'},
          }),
          200,
        );
      }
      if (path == '/api/auth/check-now') {
        if (!isMember) {
          return http.Response(jsonEncode({'ok': true, 'status': 'not_member'}), 200);
        }
        return http.Response(
          jsonEncode({
            'ok': true,
            'status': 'ok',
            'token': 'session.jwt.token',
            'user': {'id': 42, 'first_name': 'Sok', 'username': 'sok'},
          }),
          200,
        );
      }
      if (path == '/api/auth/verify') {
        if (!allowVerifyToken) {
          return http.Response(jsonEncode({'ok': false, 'error': 'NOT_GROUP_MEMBER'}), 403);
        }
        return http.Response(
          jsonEncode({
            'ok': true,
            'token': 'session.jwt.token',
            'user': {'id': 42, 'first_name': 'Sok', 'username': 'sok'},
          }),
          200,
        );
      }
      return http.Response('{"ok":false}', 404);
    });
  }

  Future<AuthController> makeController() async {
    final sound = SoundService(enabled: true, disablePlatformAudio: true);
    final storage = StorageService();
    final ctrl = AuthController(
      authService: AuthService(client: buildMock()),
      storage: storage,
      sound: sound,
      getBaseUrl: () => 'https://gate.example.workers.dev',
      getGroupUrl: () => 'https://t.me/fallback_group',
      openExternal: (uri) async {
        openedUrls.add(uri.toString());
        return true;
      },
    );
    return ctrl;
  }

  setUp(() {
    isMember = false;
    allowVerifyToken = true;
    openedUrls = [];
    SharedPreferences.setMockInitialValues({});
  });

  test('User without saved session must join group before unlocking', () async {
    final ctrl = await makeController();
    await ctrl.init();
    // Allow silent nonce prep to finish
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(ctrl.stage, AuthStage.unauthenticated);
    expect(ctrl.isConfigured, isTrue);

    // Attempt manual check while not a member.
    await ctrl.checkNow();
    expect(ctrl.stage, AuthStage.needsMembership);
    expect(ctrl.lastAttemptNotMember, isTrue);

    // Open group link works
    await ctrl.openGroup();
    expect(openedUrls.contains('https://t.me/osjavpn_group') || openedUrls.contains('https://t.me/fallback_group'), isTrue);

    // User joins group -> checkNow unlocks and stores session token.
    isMember = true;
    await ctrl.checkNow();
    expect(ctrl.stage, AuthStage.unlocked);
    expect(ctrl.user?.username, 'sok');
    expect(await StorageService().readToken(), 'session.jwt.token');
    ctrl.dispose();
  });

  test('Open bot launches deep link with nonce', () async {
    final ctrl = await makeController();
    await ctrl.init();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    await ctrl.openBot();
    expect(openedUrls, contains('https://t.me/OsjaVPNBot?start=osja_nonce123'));
    expect(ctrl.botLaunched, isTrue);
    ctrl.dispose();
  });

  test('Leaving Telegram group revokes access on next verification', () async {
    SharedPreferences.setMockInitialValues({'osja_session_token_fallback': 'session.jwt.token'});
    final ctrl = await makeController();
    await ctrl.init();
    expect(ctrl.stage, AuthStage.unlocked);

    // Simulate user leaving the group on Telegram server side.
    allowVerifyToken = false;
    ctrl.dispose();

    // Fresh app launch reads token and verifies -> rejected -> gate locked.
    final ctrl2 = await makeController();
    await ctrl2.init();
    expect(ctrl2.stage, isNot(AuthStage.unlocked));
    expect(await StorageService().readToken(), isNull);
    ctrl2.dispose();
  });

  test('Missing backend URL keeps gate locked by default', () async {
    final sound = SoundService(disablePlatformAudio: true);
    final ctrl = AuthController(
      authService: AuthService(client: buildMock()),
      storage: StorageService(),
      sound: sound,
      getBaseUrl: () => '',
      getGroupUrl: () => 'https://t.me/group',
      openExternal: (uri) async => true,
    );
    await ctrl.init();
    expect(ctrl.stage, AuthStage.unauthenticated);
    expect(ctrl.isConfigured, isFalse);
    ctrl.dispose();
  });
}
