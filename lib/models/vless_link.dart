/// Parser for VLESS share links (`vless://uuid@host:port?params#remark`).
///
/// The raw link is kept verbatim in [raw] because the Xray engine re-parses it
/// into a full configuration at connect time; this class only needs to extract
/// the fields the UI shows (name, endpoint, transport).
class VlessLink {
  final String raw;
  final String uuid;
  final String host;
  final int port;
  final String remark;

  /// All query parameters of the link, lower-cased keys.
  final Map<String, String> params;

  const VlessLink._({
    required this.raw,
    required this.uuid,
    required this.host,
    required this.port,
    required this.remark,
    required this.params,
  });

  /// Parses [input]; returns null when it is not a usable vless:// link.
  static VlessLink? tryParse(String input) {
    var text = input.trim();
    // Tolerate links wrapped in quotes or angle brackets when pasted from chat apps.
    while (text.startsWith('<') || text.startsWith('"') || text.startsWith("'")) {
      text = text.substring(1);
    }
    while (text.endsWith('>') || text.endsWith('"') || text.endsWith("'")) {
      text = text.substring(0, text.length - 1);
    }
    text = text.trim();
    if (!text.toLowerCase().startsWith('vless://')) return null;

    // Chat apps sometimes paste remarks with raw spaces ("#My Server");
    // percent-encode them so the URI parser accepts the link.
    var uri = Uri.tryParse(text);
    if (uri == null && text.contains(' ')) {
      uri = Uri.tryParse(text.replaceAll(' ', '%20'));
    }
    if (uri == null || uri.scheme.toLowerCase() != 'vless') return null;

    final uuid = uri.userInfo.trim();
    var host = uri.host.trim();
    // Uri.tryParse leaves an empty host for links like `vless://uuid@host` (no
    // path, no port); try the authority segment as a last resort.
    if (host.isEmpty) {
      final authority = uri.authority;
      final at = authority.indexOf('@');
      final candidate = at >= 0 ? authority.substring(at + 1) : authority;
      host = candidate.trim();
    }
    if (uuid.isEmpty || host.isEmpty) return null;

    var port = uri.port;
    if (port <= 0) port = 443;

    var remark = uri.fragment.trim();
    if (remark.isEmpty && text.contains('#')) {
      remark = text.substring(text.lastIndexOf('#') + 1).trim();
    }
    try {
      remark = Uri.decodeComponent(remark);
    } catch (_) {
      // Keep the raw fragment when it is not percent-encoded.
    }

    final params = <String, String>{};
    uri.queryParameters.forEach((key, value) {
      params[key.toLowerCase()] = value;
    });

    return VlessLink._(
      raw: text,
      uuid: uuid,
      host: host,
      port: port,
      remark: remark,
      params: params,
    );
  }

  /// True when the text looks like a VLESS link (scheme check only).
  static bool looksLikeVless(String input) =>
      input.trim().toLowerCase().startsWith('vless://');

  String param(String key) => params[key] ?? '';

  /// TLS mode: `none`, `tls` or `reality`.
  String get security => param('security').isEmpty ? 'none' : param('security').toLowerCase();

  /// Transport: `tcp`, `ws`, `grpc`, `httpupgrade`, `xhttp`...
  String get transport => param('type').isEmpty ? 'tcp' : param('type').toLowerCase();

  String get sni => param('sni');
  String get path => param('path');
  String get serviceName => param('serviceName');
  String get flow => param('flow');
  String get fingerprint => param('fp');
  String get realityPublicKey => param('pbk');
  String get realityShortId => param('sid');

  bool get isReality => security == 'reality';
  bool get isTls => security == 'tls' || isReality;

  String get displaySecurity => isReality ? 'Reality' : (isTls ? 'TLS' : 'None');

  /// A short protocol summary, e.g. `VLESS • WS • TLS`.
  String get summary => 'VLESS • ${transport.toUpperCase()} • $displaySecurity';

  static const _tldFlags = <String, String>{
    'kh': '🇰🇭',
    'sg': '🇸🇬',
    'jp': '🇯🇵',
    'kr': '🇰🇷',
    'th': '🇹🇭',
    'vn': '🇻🇳',
    'hk': '🇭🇰',
    'cn': '🇨🇳',
    'tw': '🇹🇼',
    'my': '🇲🇾',
    'id': '🇮🇩',
    'in': '🇮🇳',
    'us': '🇺🇸',
    'uk': '🇬🇧',
    'gb': '🇬🇧',
    'de': '🇩🇪',
    'fr': '🇫🇷',
    'nl': '🇳🇱',
    'ru': '🇷🇺',
    'au': '🇦🇺',
    'ca': '🇨🇦',
    'eu': '🇪🇺',
  };

  /// Best-effort emoji flag derived from the host's top-level domain.
  String get flag {
    final dot = host.lastIndexOf('.');
    if (dot > 0 && dot < host.length - 1) {
      final tld = host.substring(dot + 1).toLowerCase();
      return _tldFlags[tld] ?? '⚡';
    }
    return '⚡';
  }

  /// Two-letter region code for filtering, derived like [flag].
  String get regionCode {
    final dot = host.lastIndexOf('.');
    if (dot > 0 && dot < host.length - 1) {
      final tld = host.substring(dot + 1).toLowerCase();
      return _tldFlags.containsKey(tld) ? tld.toUpperCase() : 'UN';
    }
    return 'UN';
  }

  /// Label shown in lists: the link remark, or `host:port` when unnamed.
  String get displayName => remark.isNotEmpty ? remark : '$host:$port';
}
