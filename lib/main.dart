import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'screens/main_shell.dart';
import 'services/auth_service.dart';
import 'services/sound_service.dart';
import 'services/storage_service.dart';
import 'state/auth_controller.dart';
import 'state/settings_controller.dart';
import 'state/vpn_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.bgDark,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final sound = SoundService();
  final storage = StorageService();
  final settings = SettingsController(sound: sound);
  await settings.load();

  final auth = AuthController(
    authService: AuthService(),
    storage: storage,
    sound: sound,
    getBaseUrl: () => settings.apiBaseUrl,
    getGroupUrl: () => settings.groupUrl,
  );

  final vpn = VpnController(
    sound: sound,
    getServersUrl: () => settings.serversUrl,
  );

  runApp(
    OsjaApp(
      settings: settings,
      auth: auth,
      vpn: vpn,
      sound: sound,
    ),
  );

  // Kick off non-blocking bootstrapping after the first frame is visible.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    auth.init();
    vpn.init();
  });
}

class OsjaApp extends StatelessWidget {
  final SettingsController settings;
  final AuthController auth;
  final VpnController vpn;
  final SoundService? sound;

  const OsjaApp({
    super.key,
    required this.settings,
    required this.auth,
    required this.vpn,
    this.sound,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: vpn),
        if (sound != null) Provider<SoundService>.value(value: sound!),
      ],
      child: Consumer<SettingsController>(
        builder: (context, s, _) {
          return MaterialApp(
            title: 'OsjaVPN',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: s.darkMode ? ThemeMode.dark : ThemeMode.light,
            home: const RootGate(),
          );
        },
      ),
    );
  }
}
