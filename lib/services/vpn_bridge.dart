import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../core/app_config.dart';

class VpnNativeStatus {
  final String state; // disconnected, connecting, connected, disconnecting
  final String name;
  final int rxBytes;
  final int txBytes;
  final int lastHandshake;

  const VpnNativeStatus({
    required this.state,
    required this.name,
    required this.rxBytes,
    required this.txBytes,
    required this.lastHandshake,
  });

  factory VpnNativeStatus.fromMap(Map<Object?, Object?> map) {
    int toInt(Object? v) {
      if (v is int) return v;
      if (v is double) return v.toInt();
      return int.tryParse('$v') ?? 0;
    }

    return VpnNativeStatus(
      state: (map['state'] as String?) ?? 'disconnected',
      name: (map['name'] as String?) ?? '',
      rxBytes: toInt(map['rxBytes']),
      txBytes: toInt(map['txBytes']),
      lastHandshake: toInt(map['lastHandshake']),
    );
  }

  static const empty = VpnNativeStatus(
    state: 'disconnected',
    name: '',
    rxBytes: 0,
    txBytes: 0,
    lastHandshake: 0,
  );
}

class SpeedTestResult {
  final double averageMbps;
  final double peakMbps;
  final int bytesDownloaded;
  final int elapsedMs;

  const SpeedTestResult({
    required this.averageMbps,
    required this.peakMbps,
    required this.bytesDownloaded,
    required this.elapsedMs,
  });
}

class VpnBridge {
  final MethodChannel _channel;

  VpnBridge({MethodChannel? channel}) : _channel = channel ?? const MethodChannel(AppConfig.methodChannelName);

  Future<VpnNativeStatus> getStatus() async {
    try {
      final res = await _channel.invokeMethod<Map<Object?, Object?>>('getStatus');
      if (res != null) return VpnNativeStatus.fromMap(res);
    } on MissingPluginException {
      // Not running on a mobile platform (e.g. unit test host).
    } on PlatformException {
      // Transient native error; keep last UI state.
    }
    return VpnNativeStatus.empty;
  }

  Future<VpnNativeStatus> getTraffic() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return getStatus();
    }
    try {
      final res = await _channel.invokeMethod<Map<Object?, Object?>>('getTraffic');
      if (res != null) return VpnNativeStatus.fromMap(res);
    } on PlatformException {
      // ignore transient provider message errors
    }
    return getStatus();
  }

  Future<VpnNativeStatus> connect({required String config, required String name}) async {
    final res = await _channel
        .invokeMethod<Map<Object?, Object?>>('connect', {'config': config, 'name': name})
        .timeout(const Duration(seconds: 45));
    return res != null ? VpnNativeStatus.fromMap(res) : VpnNativeStatus.empty;
  }

  Future<VpnNativeStatus> disconnect() async {
    final res = await _channel
        .invokeMethod<Map<Object?, Object?>>('disconnect')
        .timeout(const Duration(seconds: 15));
    return res != null ? VpnNativeStatus.fromMap(res) : VpnNativeStatus.empty;
  }

  /// Measures network RTT to the server host.
  /// Prefers native ICMP ping on Android; falls back to TCP connect RTT on iOS/other.
  Future<int?> measurePing(String host, int port) async {
    if (host.isEmpty) return null;
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      try {
        final ms = await _channel.invokeMethod<int>('pingHost', {'host': host, 'port': port});
        if (ms != null && ms > 0) return ms;
      } on MissingPluginException {
        // Fall through to TCP RTT.
      } on PlatformException {
        // Fall through to TCP RTT.
      }
    }
    // Fallback: TCP connection handshake RTT (works on TCP-reachable hosts).
    for (var attempt = 0; attempt < 2; attempt++) {
      final sw = Stopwatch()..start();
      Socket? socket;
      try {
        socket = await Socket.connect(host, port, timeout: const Duration(milliseconds: 2000));
        sw.stop();
        await socket.close();
        return sw.elapsedMilliseconds;
      } on SocketException catch (e) {
        // Connection refused immediately still measures RTT to a reachable host.
        final msg = e.message.toLowerCase();
        if (msg.contains('refused') && sw.elapsedMilliseconds < 2000) {
          return sw.elapsedMilliseconds;
        }
        socket?.destroy();
      } on TimeoutException {
        socket?.destroy();
      }
    }
    return null;
  }

  Future<String?> fetchPublicIp() async {
    final client = http.Client();
    try {
      final r1 = await client.get(Uri.parse('https://api.ipify.org?format=json')).timeout(const Duration(seconds: 7));
      if (r1.statusCode == 200) {
        final map = jsonDecode(r1.body);
        if (map is Map && map['ip'] is String) return map['ip'] as String;
      }
    } catch (_) {
      // Try fallback endpoint below.
    }
    try {
      final r2 = await client.get(Uri.parse('https://api64.ipify.org')).timeout(const Duration(seconds: 6));
      if (r2.statusCode == 200 && r2.body.trim().isNotEmpty) return r2.body.trim();
    } catch (_) {
      // Return null if both fail.
    } finally {
      client.close();
    }
    return null;
  }

  /// Real download speed test streaming bytes from Cloudflare's speed endpoint.
  Future<SpeedTestResult> runSpeedTest({
    void Function(double currentMbps, double peakMbps)? onProgress,
    bool Function()? shouldCancel,
  }) async {
    final client = http.Client();
    const targetBytes = 8 * 1024 * 1024; // 8 MB sample
    final sw = Stopwatch()..start();
    int received = 0;
    double peak = 0;
    double current = 0;
    int lastBytes = 0;
    var lastSample = Duration.zero;
    StreamSubscription<List<int>>? sub;
    final done = Completer<void>();

    try {
      final request = http.Request('GET', Uri.parse('https://speed.cloudflare.com/__down?bytes=$targetBytes'));
      final response = await client.send(request).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw HttpException('Speed test server returned HTTP ${response.statusCode}');
      }

      sub = response.stream.listen(
        (chunk) {
          if (done.isCompleted) return;
          received += chunk.length;
          final elapsed = sw.elapsed;
          final deltaMs = (elapsed - lastSample).inMilliseconds;
          if (deltaMs >= 200) {
            final instMbps = (received - lastBytes) * 8 / (deltaMs * 1000);
            if (instMbps.isFinite) {
              current = current == 0 ? instMbps : (current * 0.45 + instMbps * 0.55);
              if (current > peak) peak = current;
            }
            lastBytes = received;
            lastSample = elapsed;
            onProgress?.call(current, peak);
          }
          final cancelled = shouldCancel?.call() ?? false;
          if (received >= targetBytes || elapsed.inSeconds >= 10 || cancelled) {
            sub?.pause();
            if (!done.isCompleted) done.complete();
          }
        },
        onError: (Object e) {
          if (!done.isCompleted) done.completeError(e);
        },
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
      );

      await done.future.timeout(const Duration(seconds: 14), onTimeout: () {
        sub?.pause();
      });
    } finally {
      await sub?.cancel();
      client.close();
    }

    final totalSec = sw.elapsedMilliseconds / 1000.0;
    final avgMbps = totalSec > 0.05 ? (received * 8 / (sw.elapsedMilliseconds * 1000.0)) : 0.0;
    return SpeedTestResult(
      averageMbps: double.parse(avgMbps.clamp(0, 100000).toStringAsFixed(2)),
      peakMbps: double.parse(peak.clamp(0, 100000).toStringAsFixed(2)),
      bytesDownloaded: received,
      elapsedMs: sw.elapsedMilliseconds,
    );
  }
}
