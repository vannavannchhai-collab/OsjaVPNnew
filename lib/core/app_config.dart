class AppConfig {
  AppConfig._();

  /// Baked at build time via:
  /// --dart-define=OSJA_API_BASE_URL=https://osjavpnnew.khkjkj610.workers.dev
  static const String apiBaseUrlDefault = String.fromEnvironment(
    'OSJA_API_BASE_URL',
    defaultValue: 'https://osjavpnnew.khkjkj610.workers.dev',
  );

  /// Telegram group invite URL (set via --dart-define=TELEGRAM_GROUP_URL=... or in app settings).
  static const String telegramGroupUrlDefault = String.fromEnvironment(
    'TELEGRAM_GROUP_URL',
    defaultValue: '',
  );

  /// Optional remote JSON catalog URL of servers (can be GitHub raw file).
  static const String serversUrlDefault = String.fromEnvironment(
    'OSJA_SERVERS_URL',
    defaultValue: '',
  );

  static const String appName = 'OsjaVPN';
  static const String methodChannelName = 'osja_vpn/control';
}
