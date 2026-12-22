import 'dart:math' as math;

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
    this.placeholder = false,
    this.custom = false,
  });

  bool get isVless => isValidVless(config);

  String localizedCountry(bool km) =>
      km && countryKm.isNotEmpty ? countryKm : country;

  String get endpoint => endpointParts.$1;
  String get host => endpointParts.$1;
  int get port => endpointParts.$2;

  (String, int) get endpointParts => parseEndpoint(config);

  static bool isValidVless(String text) {
    final trimmed = text.trim();
    if (!trimmed.startsWith('vless://')) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    return uri.userInfo.trim().isNotEmpty && uri.host.trim().isNotEmpty;
  }

  static String extractVlessRemark(String text) {
    final trimmed = text.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.fragment.isEmpty) return '';
    try {
      return Uri.decodeComponent(uri.fragment).trim();
    } catch (_) {
      return uri.fragment.trim();
    }
  }

  static (String, int) parseEndpoint(String config) {
    final trimmed = config.trim();

    if (trimmed.startsWith('vless://')) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null && uri.host.isNotEmpty) {
        final port = uri.port == 0 ? 443 : uri.port;
        return (uri.host, port);
      }
      return ('', 443);
    }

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
    final hasPrivate =
        RegExp(r'privatekey\s*=', caseSensitive: false).hasMatch(text);
    final hasPublic =
        RegExp(r'publickey\s*=', caseSensitive: false).hasMatch(text);
    final hasAddress =
        RegExp(r'address\s*=', caseSensitive: false).hasMatch(text);
    final hasEndpoint =
        RegExp(r'endpoint\s*=', caseSensitive: false).hasMatch(text);
    return hasInterface &&
        hasPeer &&
        hasPrivate &&
        hasPublic &&
        hasAddress &&
        hasEndpoint;
  }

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
      };

  static VpnServer fromVlessUri(
    String vlessUri, {
    String? label,
    String? overrideId,
    bool placeholder = false,
    bool custom = true,
  }) {
    final clean = vlessUri.trim();
    final (host, port) = parseEndpoint(clean);
    final remark = extractVlessRemark(clean);
    final id = overrideId ??
        'vless-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(999)}';
    final name = (label != null && label.trim().isNotEmpty)
        ? label.trim()
        : (remark.isNotEmpty ? remark : 'VLESS $host');

    return VpnServer(
      id: id,
      country: name,
      countryKm: '',
      countryCode: 'VL',
      flag: '⚡',
      city: host.isEmpty ? 'VLESS' : '$host:$port',
      region: 'custom',
      load: 0,
      baseLatency: 50,
      placeholder: placeholder,
      custom: custom,
      config: clean,
    );
  }

  static VpnServer fromWgConfig(
    String config, {
    String? label,
    String? overrideId,
    bool placeholder = false,
    bool custom = true,
  }) {
    final clean = config.trim();
    final (host, port) = parseEndpoint(clean);
    final id = overrideId ??
        'custom-${DateTime.now().microsecondsSinceEpoch}-${math.Random().nextInt(999)}';
    final name = (label != null && label.trim().isNotEmpty)
        ? label.trim()
        : 'Custom $host';
    return VpnServer(
      id: id,
      country: name,
      countryKm: '',
      countryCode: 'MY',
      flag: '🛡️',
      city: host.isEmpty ? 'WireGuard' : '$host:$port',
      region: 'custom',
      load: 0,
      baseLatency: 50,
      placeholder: placeholder,
      custom: custom,
      config: clean,
    );
  }
}
