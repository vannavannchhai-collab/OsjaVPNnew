import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../models/vpn_server.dart';

class ServerRepository {
  final http.Client _client;

  ServerRepository({http.Client? client}) : _client = client ?? http.Client();

  Future<List<VpnServer>> loadBundled() async {
    try {
      final raw = await rootBundle.loadString('assets/servers.json');
      return parseRemoteContent(raw);
    } catch (_) {
      return [];
    }
  }

  bool _isSupportedConfig(String config) =>
      VpnServer.isValidVless(config) || VpnServer.isValidWgQuick(config);

  List<VpnServer> parseServerList(dynamic decoded) {
    dynamic listNode = decoded;
    if (decoded is Map<String, dynamic> && decoded['servers'] is List) {
      listNode = decoded['servers'];
    } else if (decoded is Map && decoded['servers'] is List) {
      listNode = decoded['servers'];
    }
    if (listNode is! List) return [];

    final result = <VpnServer>[];
    for (final item in listNode) {
      if (item is! Map) continue;
      final server = VpnServer.fromJson(item.cast<String, dynamic>());
      if (server.placeholder) continue;
      if (_isSupportedConfig(server.config)) {
        result.add(server);
      }
    }
    return result;
  }

  List<VpnServer> parseTextList(String rawText) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList();

    final result = <VpnServer>[];
    final wgBuffer = <String>[];

    void flushWg() {
      if (wgBuffer.isEmpty) return;
      final block = wgBuffer.join('\n').trim();
      wgBuffer.clear();
      if (VpnServer.isValidWgQuick(block)) {
        result.add(
          VpnServer.fromWgConfig(
            block,
            overrideId: 'gh-wg-${block.hashCode.abs()}',
            custom: false,
          ),
        );
      }
    }

    for (final line in lines) {
      if (VpnServer.isValidVless(line)) {
        flushWg();
        result.add(
          VpnServer.fromVlessUri(
            line,
            overrideId: 'gh-vless-${line.hashCode.abs()}',
            custom: false,
          ),
        );
        continue;
      }

      if (line.toLowerCase().startsWith('[interface]') && wgBuffer.isNotEmpty) {
        flushWg();
      }
      wgBuffer.add(line);
    }
    flushWg();

    return result;
  }

  List<VpnServer> parseRemoteContent(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return [];
    try {
      final decoded = jsonDecode(trimmed);
      final parsed = parseServerList(decoded);
      if (parsed.isNotEmpty) return parsed;
    } catch (_) {}
    return parseTextList(trimmed);
  }

  Future<List<VpnServer>> loadRemote(String url) async {
    final clean = url.trim();
    if (clean.isEmpty) return [];
    final resp = await _client
        .get(Uri.parse(clean))
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      throw Exception('Remote server list HTTP ${resp.statusCode}');
    }
    final body = utf8.decode(resp.bodyBytes);
    return parseRemoteContent(body);
  }
}
