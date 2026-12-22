import 'dart:math' as math;

import 'vless_link.dart';

/// Tunnel protocol of a server profile.
class VpnProtocol {
  VpnProtocol._();

  static const wireguard = 'wireguard';
  static const vless = 'vless';
}

class VpnServer {
  final String id;
  final String country;
  final String countryKm;
  final String countryCode;
  final String flag;
  final String city;
  final String region;
  final int load;
  final int baseLatency;
  final bool placeholder;
  final bool custom;
  final String config;

  /// Either [VpnProtocol.wireguard] (a wg-quick config in [config])
  /// or [VpnProtocol.vless] (a raw `vless://` share link in [config]).
  final String protocol;

  const VpnServer({
    required this.id,
    required this.country,
    required this.countryKm,
    required this.countryCode,
    required this.flag,
    required this.city,
    required this.region,
    required this.load,
    required this.baseLatency,
    required this.config,
    this.protocol = VpnProtocol.wireguard,
    this.placeholder = false,
    this.custom = false,
  });

  bool get isVless => protocol == VpnProtocol.vless;

  String localizedCountry(bool km) => km && countryKm.isNotEmpty ? countryKm : country;

  String get endpoint => endpointParts.$1;
  String get host {
    final parts = endpointParts;
    return parts.$1;
  }

  int get port => endpointParts.$2;

  (String, int) get endpointParts {
    if (isVless) {
      final link = VlessLink.tryParse(config);
      if (link != null) return (link.host, link.port);
      return ('', 0);
    }
    return parseEndpoint(config);
  }

  static (String, int) parseEndpoint(String config) {
    for (final raw in config.split('\n')) {
      final line = raw.trim();
      if (!line.toLowerCase().startsWith('endpoint')) continue;
      final eq = line.indexOf('=');
      if (eq < 0) continue;
      final value = line.substring(eq + 1).trim();
      if (value.startsWith('[')) {
        final close = value.indexOf(']');
        if (close > 1) {
          final h = value.substring(1, close);
          final rest = value.substring(close + 1);
          final p = rest.startsWith(':') ? int.tryParse(rest.substring(1)) : null;
          return (h, p ?? 51820);
        }
      }
      final lastColon = value.lastIndexOf(':');
      if (lastColon > 0) {
        final h = value.substring(0, lastColon);
        final p = int.tryParse(value.substring(lastColon + 1));
        return (h, p ?? 51820);
      }
      if (value.isNotEmpty) return (value, 51820);
    }
    return ('', 51820);
  }

  static bool isValidWgQuick(String text) {
    final lower = text.toLowerCase();
    final hasInterface = lower.contains('[interface]');
    final hasPeer = lower.contains('[peer]');
    final hasPrivate = RegExp(r'privatekey\s*=', caseSensitive: false).hasMatch(text);
    final hasPublic = RegExp(r'publickey\s*=', caseSensitive: false).hasMatch(text);
    final hasAddress = RegExp(r'address\s*=', caseSensitive: false).hasMatch(text);
    final hasEndpoint = RegExp(r'endpoint\s*=', caseSensitive: false).hasMatch(text);
    return hasInterface && hasPeer && hasPrivate && hasPublic && hasAddress && hasEndpoint;
  }

  /// True when [text] is a single valid `vless://` share link.
  static bool isValidVless(String text) => VlessLink.tryParse(text) != null;

  /// True when [text] starts with a vless scheme (cheap check, no parsing).
  static bool isVlessText(String text) => VlessLink.looksLikeVless(text);

  /// Detects the protocol of a config body: a vless link or a wg-quick config.
  static String detectProtocol(String config) =>
      isVlessText(config) ? VpnProtocol.vless : VpnProtocol.wireguard;

  /// True for any config the app can connect with: WireGuard wg-quick text
  /// or a raw `vless://` share link.
  static bool isValidVpnConfig(String text) =>
      isVlessText(text) ? isValidVless(text) : isValidWgQuick(text);

  static String extractPrivateKey(String text) {
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.toLowerCase().startsWith('privatekey')) {
        final idx = line.indexOf('=');
        if (idx >= 0) return line.substring(idx + 1).trim();
      }
    }
    return '';
  }

  VpnServer copyWith({
    String? id,
    String? country,
    String? countryKm,
    String? countryCode,
    String? flag,
    String? city,
    String? region,
    int? load,
    int? baseLatency,
    bool? placeholder,
    bool? custom,
    String? config,
    String? protocol,
  }) {
    return VpnServer(
      id: id ?? this.id,
      country: country ?? this.country,
      countryKm: countryKm ?? this.countryKm,
      countryCode: countryCode ?? this.countryCode,
      flag: flag ?? this.flag,
      city: city ?? this.city,
      region: region ?? this.region,
      load: load ?? this.load,
      baseLatency: baseLatency ?? this.baseLatency,
      placeholder: placeholder ?? this.placeholder,
      custom: custom ?? this.custom,
      config: config ?? this.config,
      protocol: protocol ?? this.protocol,
    );
  }

  factory VpnServer.fromJson(Map<String, dynamic> json) {
    final cfg = (json['config'] as String? ?? '').trim();
    final id = (json['id'] as String?) ?? 'srv-${cfg.hashCode.abs()}';
    final country = (json['country'] as String?) ?? 'Custom Server';
    return VpnServer(
      id: id,
      country: country,
      countryKm: (json['countryKm'] as String?) ?? '',
      countryCode: (json['countryCode'] as String?) ?? 'UN',
      flag: (json['flag'] as String?) ?? '🌐',
      city: (json['city'] as String?) ?? 'Custom Endpoint',
      region: (json['region'] as String?) ?? 'custom',
      load: (json['load'] as num?)?.toInt() ?? 0,
      baseLatency: (json['baseLatency'] as num?)?.toInt() ?? 50,
      placeholder: (json['placeholder'] as bool?) ?? false,
      custom: (json['custom'] as bool?) ?? false,
      config: cfg,
      protocol: (json['protocol'] as String?) ?? detectProtocol(cfg),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'country': country,
        'countryKm': countryKm,
        'countryCode': countryCode,
        'flag': flag,
        'city': city,
        'region': region,
        'load': load,
        'baseLatency': baseLatency,
        'placeholder': placeholder,
        'custom': custom,
        'config': config,
        'protocol': protocol,
      };

  static VpnServer fromWgConfig(
    String config, {
    String? label,
    String? overrideId,
    bool placeholder = false,
    bool custom = true,
  }) {
    final clean = config.trim();
    final host = parseEndpoint(clean).$1;
    final id = overrideId ?? 'custom-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(999)}';
    final name = (label != null && label.trim().isNotEmpty) ? label.trim() : 'Custom $host';
    return VpnServer(
      id: id,
      country: name,
      countryKm: '',
      countryCode: 'MY',
      flag: '🛡️',
      city: host.isEmpty ? 'WireGuard' : '$host:${parseEndpoint(clean).$2}',
      region: custom ? 'custom' : 'custom',
      load: 0,
      baseLatency: 50,
      placeholder: placeholder,
      custom: custom,
      config: clean,
    );
  }

  /// Builds a custom server profile out of a parsed `vless://` share link.
  /// [config] keeps the raw link; the Xray engine re-parses it at connect time.
  static VpnServer fromVlessLink(
    VlessLink link, {
    String? label,
    String? overrideId,
  }) {
    final id = overrideId ?? 'vless-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(999)}';
    final name = (label != null && label.trim().isNotEmpty)
        ? label.trim()
        : link.displayName;
    return VpnServer(
      id: id,
      country: name,
      countryKm: '',
      countryCode: link.regionCode,
      flag: link.flag,
      city: '${link.host}:${link.port}',
      region: 'custom',
      load: 0,
      baseLatency: 50,
      placeholder: false,
      custom: true,
      config: link.raw,
      protocol: VpnProtocol.vless,
    );
  }
}
