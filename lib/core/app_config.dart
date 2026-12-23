class AppConfig {
  AppConfig._();

  /// Baked at build time via:
  /// --dart-define=OSJA_API_BASE_URL=https://osjavpn-gate.YOUR_SUBDOMAIN.workers.dev
  static const String apiBaseUrlDefault =
      String.fromEnvironment('OSJA_API_BASE_URL', defaultValue: '');

  /// Telegram group invite URL (public or private invite link).
  static const String telegramGroupUrlDefault = String.fromEnvironment(
    'TELEGRAM_GROUP_URL',
    defaultValue: 'https://t.me/',
  );

  /// Optional remote JSON catalog URL of servers (can be GitHub raw file).
  static const String serversUrlDefault = String.fromEnvironment(
    'OSJA_SERVERS_URL',
    defaultValue: '',
  );

  /// iOS app bundle identifier. The XrayTunnel VLESS extension is configured
  /// as `<id>.XrayTunnel` and its App Group as `group.<id>` — keep this in
  /// sync with `scripts/setup_ios_extension.py --bundle-id` and the GitHub
  /// Actions `IOS_BUNDLE_ID` variable.
  static const String iosAppBundleId = String.fromEnvironment(
    'OSJA_IOS_BUNDLE_ID',
    defaultValue: 'com.osjavpn.app',
  );

  static const String appName = 'OsjaVPN';
  static const String methodChannelName = 'osja_vpn/control';
}
