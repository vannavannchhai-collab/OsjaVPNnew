import 'package:flutter_v2ray/flutter_v2ray.dart';

import 'vpn_bridge.dart';

/// Thin wrapper around the `flutter_v2ray` plugin (embedded Xray core).
///
/// The plugin only implements Android; callers must guard other platforms
/// before using this engine. The client is created lazily so plain unit and
/// widget tests never touch the plugin's platform channels.
class VlessEngine {
  FlutterV2ray? _client;
  bool _initialized = false;
  VpnNativeStatus _status = VpnNativeStatus.empty;
  String _remark = '';

  /// Last status pushed by the Xray core (or an empty/disconnected value).
  VpnNativeStatus get currentStatus => _status;

  String get lastState => _status.state;

  /// Creates the plugin client on first use.
  ///
  /// The status callback uses an inferred parameter type because the plugin
  /// keeps V2RayStatus in a sub-library that may not be re-exported.
  FlutterV2ray _ensureClient() {
    return _client ??= FlutterV2ray(
      onStatusChanged: (status) {
        _status = VpnNativeStatus(
          state: _mapState(status.state),
          name: _remark,
          rxBytes: status.download,
          txBytes: status.upload,
          lastHandshake: 0,
        );
      },
    );
  }

  /// Maps the plugin's uppercase state strings onto the tunnel state names
  /// used across the app. Order matters: DISCONNECTED contains CONNECTED.
  static String _mapState(String raw) {
    final s = raw.trim().toUpperCase();
    if (s.contains('DISCONNECTED')) return 'disconnected';
    if (s.contains('DISCONNECTING')) return 'disconnecting';
    if (s.contains('CONNECTING')) return 'connecting';
    if (s.contains('CONNECTED')) return 'connected';
    return 'disconnected';
  }

  /// Initializes the Xray core once; safe to call repeatedly.
  Future<void> ensureInitialized() async {
    final client = _ensureClient();
    if (!_initialized) {
      await client.initializeV2Ray();
      _initialized = true;
    }
  }

  /// Requests the Android VPN permission. Returns true when granted.
  Future<bool> requestPermission() async {
    await ensureInitialized();
    return _client!.requestPermission();
  }

  /// Starts the tunnel for a raw `vless://` share link.
  ///
  /// The link is parsed into a full Xray configuration by the plugin itself,
  /// which keeps every transport/TLS/Reality variant working without
  /// duplicating that logic here.
  Future<void> connect({required String vlessLink, required String remark}) async {
    await ensureInitialized();
    final parsed = FlutterV2ray.parseFromURL(vlessLink);
    final fullConfig = parsed.getFullConfiguration();
    _remark = remark;
    _status = VpnNativeStatus(
      state: 'connecting',
      name: remark,
      rxBytes: 0,
      txBytes: 0,
      lastHandshake: 0,
    );
    await _client!.startV2Ray(
      remark: remark,
      config: fullConfig,
    );
  }

  /// Stops the tunnel. Safe to call when not running.
  Future<void> disconnect() async {
    await _client?.stopV2Ray();
    _status = VpnNativeStatus.empty;
  }
}
