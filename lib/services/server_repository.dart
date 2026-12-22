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
      return parseServerList(jsonDecode(raw));
    } catch (_) {
      return [];
    }
  }

  List<VpnServer> parseServerList(dynamic decoded) {
    dynamic listNode = decoded;
    if (decoded is Map<String, dynamic> && decoded['servers'] is List) {
      listNode = decoded['servers'];
    }
    if (listNode is! List) return [];
    final result = <VpnServer>[];
    for (final item in listNode) {
      if (item is Map<String, dynamic>) {
        final server = VpnServer.fromJson(item);
        if (VpnServer.isValidVpnConfig(server.config)) {
          result.add(server);
        }
      } else if (item is Map) {
        final server = VpnServer.fromJson(item.cast<String, dynamic>());
        if (VpnServer.isValidVpnConfig(server.config)) {
          result.add(server);
        }
      }
    }
    return result;
  }

  Future<List<VpnServer>> loadRemote(String url) async {
    final clean = url.trim();
    if (clean.isEmpty) return [];
    final resp = await _client.get(Uri.parse(clean)).timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) {
      throw Exception('Remote server list HTTP ${resp.statusCode}');
    }
    return parseServerList(jsonDecode(utf8.decode(resp.bodyBytes)));
  }
}
