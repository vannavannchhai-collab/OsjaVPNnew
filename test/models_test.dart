import 'package:flutter_test/flutter_test.dart';
import 'package:osja_vpn/core/strings.dart';
import 'package:osja_vpn/models/vpn_server.dart';
import 'package:osja_vpn/models/vless_link.dart';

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

  const validVless =
      'vless://b831381d-6324-4d53-ad4f-8cda48b30811@example.com:443?encryption=none&security=tls&sni=cdn.example.com&type=ws&path=%2Fvless#My%20Server';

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

  test('VlessLink parses standard TLS + WebSocket links', () {
    final link = VlessLink.tryParse(validVless)!;
    expect(link.uuid, 'b831381d-6324-4d53-ad4f-8cda48b30811');
    expect(link.host, 'example.com');
    expect(link.port, 443);
    expect(link.remark, 'My Server');
    expect(link.security, 'tls');
    expect(link.transport, 'ws');
    expect(link.sni, 'cdn.example.com');
    expect(link.path, '/vless');
    expect(link.isTls, isTrue);
    expect(link.isReality, isFalse);
  });

  test('VlessLink parses Reality links and defaults the port', () {
    const reality =
        'vless://b831381d-6324-4d53-ad4f-8cda48b30811@1.2.3.4:8443?encryption=none&security=reality&sni=www.microsoft.com&fp=chrome&pbk=xR8mHwP5xV2qC1bN3dF7sK9tL4zM8aQ6wE2rT5yU1iO&sid=6ba85179&type=tcp&flow=xtls-rprx-vision#Reality%20Node';
    final link = VlessLink.tryParse(reality)!;
    expect(link.host, '1.2.3.4');
    expect(link.port, 8443);
    expect(link.isReality, isTrue);
    expect(link.fingerprint, 'chrome');
    expect(link.realityPublicKey, startsWith('xR8mHw'));
    expect(link.flow, 'xtls-rprx-vision');

    final noPort = VlessLink.tryParse('vless://uuid123@node.example.net?security=none#Bare')!;
    expect(noPort.port, 443);
  });

  test('VlessLink handles IPv6 hosts, spaced remarks, and rejects bad input', () {
    final v6 = VlessLink.tryParse('vless://uuid@[2001:db8::5]:2053?type=ws#V6')!;
    expect(v6.host, '2001:db8::5');
    expect(v6.port, 2053);

    final spaced = VlessLink.tryParse('vless://uuid@example.org:443?security=tls#My Server')!;
    expect(spaced.remark, 'My Server');

    expect(VlessLink.tryParse('https://example.com'), isNull);
    expect(VlessLink.tryParse('vless://@example.com:443'), isNull);
    expect(VlessLink.tryParse('vless://uuid@'), isNull);
    expect(VlessLink.tryParse(''), isNull);
    expect(VlessLink.looksLikeVless('[Interface]'), isFalse);
  });

  test('VpnServer builds and round-trips VLESS profiles', () {
    final link = VlessLink.tryParse(validVless)!;
    final server = VpnServer.fromVlessLink(link, label: 'Test VLESS');
    expect(server.protocol, VpnProtocol.vless);
    expect(server.isVless, isTrue);
    expect(server.custom, isTrue);
    expect(server.config, validVless);
    expect(server.host, 'example.com');
    expect(server.port, 443);

    final restored = VpnServer.fromJson(server.toJson());
    expect(restored.protocol, VpnProtocol.vless);
    expect(restored.host, 'example.com');

    // Legacy JSON entries without an explicit protocol are auto-detected.
    final legacy = VpnServer.fromJson({'id': 'x', 'country': 'Legacy', 'config': validVless});
    expect(legacy.isVless, isTrue);

    // WireGuard bodies keep being detected as WireGuard.
    final legacyWg = VpnServer.fromJson({
      'id': 'y',
      'country': 'Legacy WG',
      'config': validConf,
    });
    expect(legacyWg.isVless, isFalse);
  });

  test('VpnServer config validation covers both protocols', () {
    expect(VpnServer.isVlessText(validVless), isTrue);
    expect(VpnServer.isValidVless(validVless), isTrue);
    expect(VpnServer.isValidVless('vless://broken'), isFalse);
    expect(VpnServer.detectProtocol(validVless), VpnProtocol.vless);
    expect(VpnServer.detectProtocol(validConf), VpnProtocol.wireguard);
    expect(VpnServer.isValidVpnConfig(validVless), isTrue);
    expect(VpnServer.isValidVpnConfig(validConf), isTrue);
    expect(VpnServer.isValidVpnConfig('hello'), isFalse);
  });
}
