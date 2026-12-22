import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/vpn_server.dart';
import '../state/settings_controller.dart';
import '../state/vpn_controller.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

enum ServerSort { latency, load, name }

class ServersScreen extends StatefulWidget {
  final VoidCallback? onServerChosen;

  const ServersScreen({super.key, this.onServerChosen});

  @override
  State<ServersScreen> createState() => _ServersScreenState();
}

class _ServersScreenState extends State<ServersScreen> {
  final TextEditingController _search = TextEditingController();
  String _region = 'all';
  ServerSort _sort = ServerSort.latency;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final vpn = context.watch<VpnController>();
    final s = settings.s;
    final query = _search.text.trim().toLowerCase();

    final filtered = vpn.servers.where((sv) {
      final matchRegion = _region == 'all'
          ? true
          : _region == 'custom'
              ? (sv.custom || sv.region == 'custom')
              : sv.region == _region;
      final haystack = '${sv.country} ${sv.countryKm} ${sv.city} ${sv.host}'.toLowerCase();
      return matchRegion && (query.isEmpty || haystack.contains(query));
    }).toList();

    filtered.sort((a, b) {
      switch (_sort) {
        case ServerSort.latency:
          return vpn.effectiveLatency(a).compareTo(vpn.effectiveLatency(b));
        case ServerSort.load:
          return a.load.compareTo(b.load);
        case ServerSort.name:
          return a.country.compareTo(b.country);
      }
    });

    final regions = [
      ('all', s.allRegions),
      ('asia', s.asia),
      ('europe', s.europe),
      ('america', s.america),
      ('custom', s.myServers),
    ];

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(Responsive.hPadding(context), 12, Responsive.hPadding(context), 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(s.serversTab, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
                    IconButton.filledTonal(
                      tooltip: s.pasteVlessBtn,
                      onPressed: () => showPasteLinkDialog(context),
                      icon: const Icon(Icons.content_paste_rounded),
                    ),
                    const SizedBox(width: 6),
                    IconButton.outlined(
                      tooltip: s.importConfig,
                      onPressed: () async {
                        final res = await vpn.pickAndImportFile();
                        if (!context.mounted) return;
                        if (res == 'ok') {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.importSuccess)));
                        } else if (res != 'cancelled') {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.invalidConfig)));
                        }
                      },
                      icon: const Icon(Icons.file_open_rounded),
                    ),
                    const SizedBox(width: 6),
                    IconButton.outlined(
                      tooltip: s.pingAll,
                      onPressed: vpn.isPingingAll ? null : () => vpn.pingAllServers(targets: filtered),
                      icon: Icon(vpn.isPingingAll ? Icons.hourglass_top_rounded : Icons.network_ping_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: s.searchServers,
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    suffixIcon: query.isNotEmpty
                        ? IconButton(icon: const Icon(Icons.clear, size: 18), onPressed: () => setState(() => _search.clear()))
                        : null,
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final r in regions)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            label: Text(r.$2, style: const TextStyle(fontSize: 12)),
                            selected: _region == r.$1,
                            onSelected: (_) => setState(() => _region = r.$1),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text('${filtered.length} ${s.serversTab}', style: const TextStyle(fontSize: 12, color: AppColors.textMutedDark)),
                    ),
                    if (settings.serversUrl.isNotEmpty)
                      IconButton(
                        tooltip: s.refreshServersBtn,
                        onPressed: () => vpn.refreshOnlineServers(),
                        icon: const Icon(Icons.cloud_download_outlined, size: 20),
                      ),
                    DropdownButton<ServerSort>(
                      value: _sort,
                      isDense: true,
                      underline: const SizedBox.shrink(),
                      items: [
                        DropdownMenuItem(value: ServerSort.latency, child: Text(s.sortLatency, style: const TextStyle(fontSize: 12))),
                        DropdownMenuItem(value: ServerSort.load, child: Text(s.sortLoad, style: const TextStyle(fontSize: 12))),
                        DropdownMenuItem(value: ServerSort.name, child: Text(s.sortName, style: const TextStyle(fontSize: 12))),
                      ],
                      onChanged: (v) => setState(() => _sort = v ?? ServerSort.latency),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final pad = Responsive.hPadding(context);
                final w = box.maxWidth - pad * 2;
                final cols = w >= 980 ? 3 : (w >= 620 ? 2 : 1);
                if (vpn.servers.isEmpty) {
                  return _EmptyServersCard(
                    onPaste: () => showPasteLinkDialog(context),
                    onPickFile: () async {
                      final res = await vpn.pickAndImportFile();
                      if (!context.mounted) return;
                      if (res == 'ok') {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.importSuccess)));
                      } else if (res != 'cancelled') {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.invalidConfig)));
                      }
                    },
                  );
                }
                if (filtered.isEmpty) {
                  return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.noServersMatch, textAlign: TextAlign.center)));
                }
                return GridView.builder(
                  padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: Responsive.gridItemExtent(context, base: 146),
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final sv = filtered[index];
                    return _ServerCard(
                      server: sv,
                      selected: vpn.selectedServer?.id == sv.id,
                      measuredPing: vpn.pingResults[sv.id],
                      pingFailed: vpn.pingFailed.contains(sv.id),
                      onSelect: () {
                        vpn.selectServer(sv);
                        widget.onServerChosen?.call();
                      },
                      onConnect: () async {
                        vpn.selectServer(sv);
                        widget.onServerChosen?.call();
                        await startServerWithPlaceholderCheck(context, sv);
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ServerCard extends StatelessWidget {
  final VpnServer server;
  final bool selected;
  final int? measuredPing;
  final bool pingFailed;
  final VoidCallback onSelect;
  final VoidCallback onConnect;

  const _ServerCard({
    required this.server,
    required this.selected,
    required this.measuredPing,
    required this.pingFailed,
    required this.onSelect,
    required this.onConnect,
  });

  @override
  Widget build(BuildContext context) {
    final s = Provider.of<SettingsController>(context).s;
    final vpn = Provider.of<VpnController>(context, listen: false);
    final ping = pingFailed ? null : (measuredPing ?? server.baseLatency);

    return GlowCard(
      highlight: selected,
      padding: const EdgeInsets.all(12),
      borderColor: selected ? AppColors.mint : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: InkWell(
              onTap: onSelect,
              onLongPress: () => showConfigEditorDialog(context, existing: server),
              borderRadius: BorderRadius.circular(12),
              child: Row(
                children: [
                  FlagBadge(flag: server.flag, size: 44),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(server.localizedCountry(s.km), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 3),
                        Text(server.isVless ? '${s.vlessBadge} • ${server.city}' : server.city, style: const TextStyle(fontSize: 11, color: AppColors.textMutedDark), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  PingBadge(pingMs: ping, isApprox: measuredPing == null && server.placeholder),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (server.load.clamp(2, 100)) / 100.0,
              minHeight: 4,
              backgroundColor: Theme.of(context).dividerColor,
              color: server.load < 60 ? AppColors.mint : AppColors.amber,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('${s.loadLabel} ${server.load}%', style: const TextStyle(fontSize: 10, color: AppColors.textMutedDark)),
                    if (server.placeholder)
                      _MiniTag(text: s.sampleBadge, color: AppColors.amber)
                    else if (server.isVless)
                      _MiniTag(text: s.vlessBadge, color: AppColors.cyan)
                    else if (server.custom)
                      _MiniTag(text: s.customBadge, color: AppColors.mint),
                  ],
                ),
              ),
              InkWell(
                onTap: () => showConfigEditorDialog(context, existing: server),
                child: Padding(padding: const EdgeInsets.all(5), child: Icon(Icons.edit_outlined, size: 18, color: Colors.white.withValues(alpha: 0.6))),
              ),
              if (server.custom)
                InkWell(
                  onTap: () => vpn.deleteCustomServer(server.id),
                  child: Padding(padding: const EdgeInsets.all(5), child: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.coral)),
                ),
              const SizedBox(width: 4),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(52, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                ),
                onPressed: onConnect,
                child: const Icon(Icons.play_arrow_rounded, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String text;
  final Color color;

  const _MiniTag({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: TextStyle(fontSize: 9.5, color: color, fontWeight: FontWeight.w700), textScaler: const TextScaler.linear(1.0)),
    );
  }
}

/// Shown on the Servers tab when the user has no profiles at all — the
/// built-in sample machines were removed, so this invites pasting a
/// real VLESS link instead.
class _EmptyServersCard extends StatelessWidget {
  final VoidCallback onPaste;
  final VoidCallback onPickFile;

  const _EmptyServersCard({required this.onPaste, required this.onPickFile});

  @override
  Widget build(BuildContext context) {
    final s = Provider.of<SettingsController>(context).s;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: AppColors.cyan.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(Icons.content_paste_rounded, size: 34, color: AppColors.cyan),
            ),
            const SizedBox(height: 14),
            Text(s.emptyServersTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(s.emptyServersBody, style: const TextStyle(fontSize: 12, color: AppColors.textMutedDark), textAlign: TextAlign.center),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: onPaste,
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  label: Text(s.emptyServersCta, style: const TextStyle(fontSize: 13)),
                ),
                OutlinedButton.icon(
                  onPressed: onPickFile,
                  icon: const Icon(Icons.file_open_rounded, size: 18),
                  label: Text(s.pickFileBtn, style: const TextStyle(fontSize: 13)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
