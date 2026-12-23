import 'dart:async';

import 'package:flutter_v2ray_plus/flutter_v2ray.dart';

import 'vpn_bridge.dart';

/// Thin wrapper around the `flutter_v2ray_plus` plugin (embedded Xray core).
///
/// Works on Android (VpnService + tun2socks) and iOS (XrayTunnel packet
/// tunnel extension). The client is created lazily and the status stream is
/// only subscribed after [ensureInitialized], so plain unit and widget tests
/// never touch the plugin's platform channels.
class VlessEngine {
  VlessEngine({this.iosAppBundleId = 'com.osjavpn.app'});

  /// Bundle ID of the iOS app; the native side appends `.XrayTunnel` itself.
  final String iosAppBundleId;

  FlutterV2ray? _client;
  bool _initialized = false;
  StreamSubscription<dynamic>? _statusSub;
  VpnNativeStatus _status = VpnNativeStatus.empty;
  String _remark = '';

  /// Last status pushed by the Xray core (or an empty/disconnected value).
  VpnNativeStatus get currentStatus => _status;

  String get lastState => _status.state;

  /// Creates the plugin client on first use and subscribes to status events.
  FlutterV2ray _ensureClient() {
    if (_client != null) return _client!;
    final client = FlutterV2ray();
    _statusSub = client.onStatusChanged.listen(
      (status) {
        _status = VpnNativeStatus(
          state: _mapState(status.state),
          name: _remark,
          rxBytes: status.download,
          txBytes: status.upload,
          lastHandshake: 0,
        );
      },
      onError: (_) {
        // Status updates are best-effort; ignore channel errors (e.g. when
        // the platform side is not available).
      },
    );
    _client = client;
    return client;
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
  ///
  /// On iOS the packet tunnel extension's bundle ID and App Group are
  /// derived from [iosAppBundleId] (`<id>.XrayTunnel` / `group.<id>`),
  /// matching what `setup_ios_extension.py` writes into the Xcode project.
  Future<void> ensureInitialized() async {
    final client = _ensureClient();
    if (!_initialized) {
      await client.initializeVless(
        providerBundleIdentifier: iosAppBundleId,
        groupIdentifier: 'group.$iosAppBundleId',
      );
      _initialized = true;
    }
  }

  /// Requests the VPN permission (Android VpnService consent; iOS loads the
  /// tunnel profile, which triggers the VPN permission dialog).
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
    await _client!.startVless(
      remark: remark,
      config: fullConfig,
    );
  }

  /// Stops the tunnel. Safe to call when not running.
  Future<void> disconnect() async {
    await _client?.stopVless();
    _status = VpnNativeStatus.empty;
  }

  /// Cancels the status subscription.
  void dispose() {
    unawaited(_statusSub?.cancel());
    _statusSub = null;
  }
}
