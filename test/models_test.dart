import 'package:flutter_test/flutter_test.dart';
import 'package:osja_vpn/core/strings.dart';
import 'package:osja_vpn/models/vpn_server.dart';

void main() {
  const validConf = '''[Interface]
PrivateKey = cDH2b3h9N1k4x8z1cDH2b3h9N1k4x8z1cDH2b3h9N1k=
Address = 10.8.0.2/32
DNS = 1.1.1.1

[Peer]
PublicKey = kDH2b3h9N1k4x8z1cDH2b3h9N1k4x8z1cDH2b3h9N1k=
AllowedIPs = 0.0.0.0/0
Endpoint = sg.example.com:51820
''';

  test('VpnServer validates WireGuard config structure', () {
    expect(VpnServer.isValidWgQuick(validConf), isTrue);
    expect(VpnServer.isValidWgQuick('[Interface]\nPrivateKey = abc'), isFalse);
    expect(VpnServer.isValidWgQuick(''), isFalse);
  });

  test('VpnServer extracts endpoints for IPv4, IPv6, and hostnames', () {
    final hostConf = '$validConf\n# test';
    expect(VpnServer.parseEndpoint(hostConf), ('sg.example.com', 51820));

    final ipv4 = validConf.replaceAll('Endpoint = sg.example.com:51820', 'Endpoint = 1.2.3.4:443');
    expect(VpnServer.parseEndpoint(ipv4), ('1.2.3.4', 443));

    final ipv6 = validConf.replaceAll('Endpoint = sg.example.com:51820', 'Endpoint = [2001:db8::1]:51821');
    expect(VpnServer.parseEndpoint(ipv6), ('2001:db8::1', 51821));
  });

  test('VpnServer JSON serialization round-trip', () {
    final server = VpnServer.fromWgConfig(validConf, label: 'Test SG');
    final restored = VpnServer.fromJson(server.toJson());
    expect(restored.id, server.id);
    expect(restored.country, 'Test SG');
    expect(restored.config, validConf.trim());
    expect(restored.custom, isTrue);
  });

  test('Khmer and English strings switch properly', () {
    expect(S(true).homeTab, isNot(S(false).homeTab));
    expect(S(true).gateTitle, contains('Telegram'));
  });
}
