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

  static const String appName = 'OsjaVPN';
  static const String methodChannelName = 'osja_vpn/control';
}
