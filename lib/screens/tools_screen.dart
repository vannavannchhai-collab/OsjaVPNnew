import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/auth_controller.dart';
import '../state/settings_controller.dart';
import '../state/vpn_controller.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Provider.of<SettingsController>(context).s;
    final vpn = context.watch<VpnController>();
    final auth = context.watch<AuthController>();

    final tools = [
      (
        icon: Icons.speed_rounded,
        color: AppColors.cyan,
        title: s.speedTestTitle,
        subtitle: vpn.lastSpeedTest != null ? '${vpn.lastSpeedTest!.averageMbps.toStringAsFixed(1)} Mbps' : null,
        onTap: () => showSpeedTestDialog(context),
      ),
      (
        icon: Icons.network_ping_rounded,
        color: AppColors.mint,
        title: s.pingAll,
        subtitle: vpn.isPingingAll ? s.pingRunning : null,
        onTap: () => vpn.pingAllServers(),
      ),
      (
        icon: Icons.public_rounded,
        color: const Color(0xFFB388FF),
        title: s.publicIp,
        subtitle: vpn.publicIp,
        onTap: () => showPublicIpDialog(context),
      ),
      (
        icon: Icons.content_paste_rounded,
        color: AppColors.amber,
        title: s.pasteVlessBtn,
        subtitle: null,
        onTap: () => showPasteLinkDialog(context),
      ),
      (
        icon: Icons.folder_open_rounded,
        color: const Color(0xFF4DB6AC),
        title: s.pickFileBtn,
        subtitle: '.conf',
        onTap: () async {
          final res = await vpn.pickAndImportFile();
          if (!context.mounted) return;
          if (res == 'ok') {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.importSuccess)));
          } else if (res != 'cancelled') {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.invalidConfig)));
          }
        },
      ),
      (
        icon: Icons.receipt_long_rounded,
        color: const Color(0xFF90A4AE),
        title: s.connectionLogsTitle,
        subtitle: '${vpn.logs.length}',
        onTap: () => _showLogsSheet(context),
      ),
    ];

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(Responsive.hPadding(context), 12, Responsive.hPadding(context), 28),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: Responsive.contentMaxWidth(context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.toolsTab, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, box) {
                    final cols = box.maxWidth >= 960 ? 3 : (box.maxWidth >= 560 ? 2 : 1);
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: tools.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        mainAxisExtent: Responsive.gridItemExtent(context, base: 108),
                      ),
                      itemBuilder: (context, i) {
                        final t = tools[i];
                        return _ToolCard(icon: t.icon, color: t.color, title: t.title, subtitle: t.subtitle, onTap: t.onTap);
                      },
                    );
                  },
                ),
                const SizedBox(height: 18),

                // Telegram membership status card
                GlowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionTitle(title: s.telegramGroupTitle, icon: Icons.telegram),
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: AppColors.mint.withValues(alpha: 0.16),
                            child: const Icon(Icons.verified_rounded, color: AppColors.mint),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(auth.user?.displayName ?? 'Telegram', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                                const SizedBox(height: 3),
                                Text(s.memberStatusOk, style: const TextStyle(color: AppColors.mint, fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => auth.openGroup(),
                            icon: const Icon(Icons.open_in_new_rounded, size: 17),
                            label: Text(s.openTelegramGroup, style: const TextStyle(fontSize: 12)),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => auth.checkNow(),
                            icon: const Icon(Icons.verified_outlined, size: 17),
                            label: Text(s.recheckMembership, style: const TextStyle(fontSize: 12)),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (dCtx) => AlertDialog(
                                  title: Text(s.logoutBtn),
                                  content: Text(s.logoutConfirm),
                                  actions: [
                                    TextButton(onPressed: () => Navigator.pop(dCtx, false), child: Text(s.cancel)),
                                    FilledButton(onPressed: () => Navigator.pop(dCtx, true), child: Text(s.confirm)),
                                  ],
                                ),
                              );
                              if (ok == true) await auth.logout();
                            },
                            icon: const Icon(Icons.logout_rounded, size: 17, color: AppColors.coral),
                            label: Text(s.logoutBtn, style: const TextStyle(fontSize: 12, color: AppColors.coral)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Custom profiles list
                GlowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionTitle(title: s.myConfigsTitle, icon: Icons.folder_special_outlined),
                      Builder(
                        builder: (context) {
                          final customs = vpn.servers.where((e) => e.custom).toList();
                          if (customs.isEmpty) {
                            return Text(s.noCustomConfigs, style: const TextStyle(color: AppColors.textMutedDark, fontSize: 12.5));
                          }
                          return Column(
                            children: [
                              for (final c in customs)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Text(c.isVless ? '⚡' : '🛡️', style: const TextStyle(fontSize: 24)),
                                  title: Text(c.country, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  subtitle: Text(
                                    c.isVless ? '${s.vlessBadge} • ${c.host}:${c.port}' : '${c.host}:${c.port}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  trailing: Wrap(
                                    spacing: 4,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.edit_outlined, size: 19),
                                        onPressed: () => showConfigEditorDialog(context, existing: c),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: AppColors.coral, size: 20),
                                        onPressed: () => vpn.deleteCustomServer(c.id),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showLogsSheet(BuildContext context) {
    final s = Provider.of<SettingsController>(context, listen: false).s;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.92,
          builder: (context, scrollController) {
            return Consumer<VpnController>(
              builder: (context, v, _) {
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
                      child: Row(
                        children: [
                          Expanded(child: Text(s.connectionLogsTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                          TextButton(onPressed: () => v.clearLogs(), child: Text(s.clearLogs)),
                          IconButton(onPressed: () => Navigator.pop(sheetCtx), icon: const Icon(Icons.close_rounded)),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: v.logs.isEmpty
                          ? Center(child: Text(s.noLogs))
                          : ListView.builder(
                              controller: scrollController,
                              itemCount: v.logs.length,
                              itemBuilder: (context, i) {
                                final log = v.logs[i];
                                return Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(log.formattedTime, style: const TextStyle(fontSize: 11.5, color: AppColors.cyan, fontFeatures: [FontFeature.tabularFigures()], fontWeight: FontWeight.w600)),
                                      const SizedBox(width: 10),
                                      Expanded(child: Text(log.message, style: const TextStyle(fontSize: 12))),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ToolCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _ToolCard({required this.icon, required this.color, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: Theme.of(context).dividerColor)),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: color, size: 25),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis),
                    if (subtitle != null)
                      Text(subtitle!, style: const TextStyle(color: AppColors.mint, fontSize: 12, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
