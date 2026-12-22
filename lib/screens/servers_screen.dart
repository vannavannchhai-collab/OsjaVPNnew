import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/vpn_controller.dart';
import '../models/vpn_server.dart';
import '../widgets/vless_config_dialog.dart';

class ServersScreen extends StatefulWidget {
  final VpnController controller;

  const ServersScreen({super.key, required this.controller});

  @override
  State<ServersScreen> createState() => _ServersScreenState();
}

class _ServersScreenState extends State<ServersScreen> {
  String _query = '';

  Future<void> _openVlessDialog({VpnServer? existing}) async {
    final initialEntry = (existing != null && existing.isVless)
        ? VlessEntry.parse(existing.config, customName: existing.country)
        : null;

    final entry = await showVlessConfigDialog(context, initial: initialEntry);
    if (entry == null || !mounted) return;

    final saved = existing != null
        ? widget.controller.updateServerConfig(
            existing,
            entry.uri,
            newLabel: entry.name,
          )
        : widget.controller.importConfigText(entry.uri, label: entry.name);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved
              ? 'បានរក្សាទុក VLESS: ${entry.name}'
              : 'តំណ VLESS មិនត្រឹមត្រូវ។',
        ),
      ),
    );
  }

  Future<void> _copyVless(VpnServer server) async {
    final uri = server.config.trim();
    final messenger = ScaffoldMessenger.of(context);
    if (!server.isVless || !uri.startsWith('vless://')) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Server នេះមិនមានតំណ VLESS ទេ។')),
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: uri));
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(content: Text('បានចម្លង VLESS: ${server.country}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final filtered = widget.controller.servers.where((s) {
          if (s.placeholder) return false;
          if (_query.trim().isEmpty) return true;
          final q = _query.trim().toLowerCase();
          return s.country.toLowerCase().contains(q) ||
              s.city.toLowerCase().contains(q) ||
              s.host.toLowerCase().contains(q);
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('ម៉ាស៊ីនបម្រើ'),
            actions: [
              IconButton(
                tooltip: 'បន្ថែម / Paste VLESS Link',
                icon: const Icon(Icons.add_link_rounded),
                onPressed: () => _openVlessDialog(),
              ),
              IconButton(
                tooltip: 'Import ឯកសារ VLESS/TXT/CONF',
                icon: const Icon(Icons.file_open_outlined),
                onPressed: () async {
                  final res = await widget.controller.pickAndImportFile();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('លទ្ធផល Import: $res')),
                  );
                },
              ),
              IconButton(
                tooltip: 'Refresh ពី GitHub / Remote',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: () => widget.controller.refreshOnlineServers(),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'ស្វែងរកឈ្មោះ ឬ Host...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: FilledButton.icon(
                          onPressed: () => _openVlessDialog(),
                          icon: const Icon(Icons.content_paste_rounded),
                          label: const Text('Paste VLESS Link'),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final server = filtered[index];
                          final isSelected =
                              widget.controller.selectedServer?.id == server.id;
                          final protocolLabel =
                              server.isVless ? 'VLESS' : 'WireGuard';
                          final ping = widget.controller.pingResults[server.id];

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: isSelected
                                    ? const Color(0xFF14D48A)
                                    : Colors.white12,
                              ),
                            ),
                            child: ListTile(
                              leading: Text(
                                server.isVless ? '⚡' : server.flag,
                                style: const TextStyle(fontSize: 22),
                              ),
                              title: Text(server.country),
                              subtitle: Text(
                                '$protocolLabel • ${server.host}:${server.port}'
                                '${ping != null ? ' • $ping ms' : ''}',
                              ),
                              onTap: () => widget.controller.selectServer(server),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (server.isVless)
                                    IconButton(
                                      tooltip: 'Copy VLESS',
                                      icon: const Icon(Icons.copy_rounded),
                                      onPressed: () => _copyVless(server),
                                    ),
                                  IconButton(
                                    tooltip: 'កែសម្រួល VLESS',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () =>
                                        _openVlessDialog(existing: server),
                                  ),
                                  IconButton(
                                    tooltip: 'ភ្ជាប់',
                                    icon: const Icon(Icons.play_arrow_rounded),
                                    onPressed: () =>
                                        widget.controller.connect(server: server),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
