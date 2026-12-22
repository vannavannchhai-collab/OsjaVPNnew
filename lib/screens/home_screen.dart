import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/vpn_server.dart';
import '../state/auth_controller.dart';
import '../state/settings_controller.dart';
import '../state/vpn_controller.dart';
import '../widgets/common.dart';
import '../widgets/connect_dial.dart';
import '../widgets/dialogs.dart';

class HomeScreen extends StatelessWidget {
  final VoidCallback onOpenServers;
  final VoidCallback onOpenSettings;

  const HomeScreen({
    super.key,
    required this.onOpenServers,
    required this.onOpenSettings,
  });

  Future<void> _onDialTap(BuildContext context, VpnController vpn) async {
    if (vpn.state == VpnUiState.connected || vpn.state == VpnUiState.connecting) {
      await vpn.disconnect();
      return;
    }
    final server = vpn.selectedServer;
    if (server == null) return;
    if (server.placeholder) {
      // On Home dial tap, start Smart Connect automatically if placeholders are selected,
      // offering real profiles first; fallback to placeholder dialog otherwise.
      if (context.mounted) {
        await _showPlaceholderFlow(context, server);
      }
    } else {
      await vpn.connect(server: server);
    }
  }

  Future<void> _showPlaceholderFlow(BuildContext context, VpnServer server) async {
    await startServerWithPlaceholderCheck(context, server);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final vpn = context.watch<VpnController>();
    final auth = context.watch<AuthController>();
    final s = settings.s;
    final isDark = settings.darkMode;

    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final contentW = constraints.maxWidth - Responsive.hPadding(context) * 2;
          final wide = constraints.maxWidth >= 900;
          final isLandscapePhone = constraints.maxHeight < 520;
          final dialSize = wide
              ? 232.0
              : (isLandscapePhone ? 180.0 : math.min(contentW * 0.58, 222.0)).clamp(170.0, 230.0);

          final connectPanel = GlowCard(
            highlight: true,
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: isLandscapePhone ? 12 : 20),
            child: Column(
              children: [
                ConnectDial(
                  state: vpn.state,
                  size: dialSize,
                  onTap: () => _onDialTap(context, vpn),
                  semanticLabel: vpn.state == VpnUiState.connected ? s.disconnectedMsg : s.tapToConnect,
                ),
                const SizedBox(height: 10),
                Text(
                  switch (vpn.state) {
                    VpnUiState.connected => s.connectedTitle,
                    VpnUiState.connecting => s.connectingLabel,
                    VpnUiState.disconnecting => s.disconnectingLabel,
                    VpnUiState.disconnected => s.readyToConnect,
                  },
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: vpn.state == VpnUiState.connected ? AppColors.mint : (isDark ? Colors.white : const Color(0xFF0C1B2C)),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  vpn.state == VpnUiState.connected ? s.vpnProtected : s.tapToConnect,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: isDark ? AppColors.textMutedDark : AppColors.textMutedLight),
                ),
                if (vpn.state == VpnUiState.connected) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.mint.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
                      formatDuration(vpn.connectedSeconds),
                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.mint, fontFeatures: [FontFeature.tabularFigures()]),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: vpn.isPingingAll ? null : () => vpn.smartConnect(),
                      icon: const Icon(Icons.bolt_rounded, size: 18, color: AppColors.amber),
                      label: Text(s.smartConnect, style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
          );

          final rightColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ServerQuickCard(server: vpn.selectedServer, vpn: vpn, onTap: onOpenServers),
              const SizedBox(height: 12),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 92,
                children: [
                  _StatTile(
                    icon: Icons.south_rounded,
                    color: AppColors.cyan,
                    label: s.download,
                    value: formatRate(vpn.downBps),
                    sub: '${s.received}: ${formatBytes(vpn.rxBytes)}',
                  ),
                  _StatTile(
                    icon: Icons.north_rounded,
                    color: AppColors.mint,
                    label: s.upload,
                    value: formatRate(vpn.upBps),
                    sub: '${s.sent}: ${formatBytes(vpn.txBytes)}',
                  ),
                ],
              ),
            ],
          );

          final shortcuts = LayoutBuilder(
            builder: (context, gridConstraints) {
              final cols = gridConstraints.maxWidth >= 560 ? 4 : 2;
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: cols,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 96,
                children: [
                  _ShortcutTile(
                    icon: Icons.speed_rounded,
                    color: AppColors.cyan,
                    title: s.speedTest,
                    onTap: () => showSpeedTestDialog(context),
                  ),
                  _ShortcutTile(
                    icon: Icons.network_ping_rounded,
                    color: AppColors.mint,
                    title: s.pingAll,
                    subtitle: vpn.isPingingAll ? s.pingRunning : null,
                    onTap: () => vpn.pingAllServers(),
                  ),
                  _ShortcutTile(
                    icon: Icons.file_upload_outlined,
                    color: AppColors.amber,
                    title: s.importConfig,
                    onTap: () async {
                      final res = await vpn.pickAndImportFile();
                      if (!context.mounted) return;
                      final text = switch (res) {
                        'ok' => s.importSuccess,
                        'cancelled' => null,
                        _ => s.invalidConfig,
                      };
                      if (text != null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
                      }
                    },
                  ),
                  _ShortcutTile(
                    icon: Icons.public_rounded,
                    color: const Color(0xFFB388FF),
                    title: s.publicIp,
                    subtitle: vpn.publicIp,
                    onTap: () => showPublicIpDialog(context),
                  ),
                ],
              );
            },
          );

          return SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.only(
                top: 10,
                bottom: 24,
                left: Responsive.hPadding(context),
                right: Responsive.hPadding(context),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: Responsive.contentMaxWidth(context)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top header
                      Row(
                        children: [
                          Image.asset('assets/logo.png', width: 42, height: 42),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('OsjaVPN', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                                Text(s.tagline, style: TextStyle(fontSize: 11, color: isDark ? AppColors.textMutedDark : AppColors.textMutedLight), maxLines: 1, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                          if (auth.user != null && constraints.maxWidth >= 420)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Tooltip(
                                message: s.telegramGroupTitle,
                                child: Chip(
                                  avatar: const CircleAvatar(radius: 10, backgroundColor: AppColors.mint, child: Icon(Icons.check, size: 12, color: Color(0xFF041B14))),
                                  label: Text(
                                    auth.user!.firstName.isNotEmpty ? auth.user!.firstName : 'Member',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  labelStyle: const TextStyle(fontSize: 11.5),
                                  visualDensity: VisualDensity.compact,
                                  side: BorderSide.none,
                                  backgroundColor: AppColors.mint.withValues(alpha: 0.1),
                                ),
                              ),
                            ),
                          IconButton(
                            tooltip: settings.language == 'km' ? 'English' : 'ខ្មែរ',
                            onPressed: () => settings.setLanguage(settings.language == 'km' ? 'en' : 'km'),
                            icon: const Icon(Icons.language_rounded),
                          ),
                          IconButton(
                            tooltip: s.settingsTitle,
                            onPressed: onOpenSettings,
                            icon: const Icon(Icons.settings_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 11, child: connectPanel),
                            const SizedBox(width: 16),
                            Expanded(flex: 10, child: rightColumn),
                          ],
                        )
                      else ...[
                        connectPanel,
                        const SizedBox(height: 14),
                        rightColumn,
                      ],
                      const SizedBox(height: 14),
                      shortcuts,
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ServerQuickCard extends StatelessWidget {
  final VpnServer? server;
  final VpnController vpn;
  final VoidCallback onTap;

  const _ServerQuickCard({required this.server, required this.vpn, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = Provider.of<SettingsController>(context).s;
    final sv = server;
    if (sv == null) {
      return Card(child: ListTile(title: Text(s.selectServer), onTap: onTap));
    }
    final ping = vpn.pingResults[sv.id] ?? sv.baseLatency;
    final failed = vpn.pingFailed.contains(sv.id);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: GlowCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  FlagBadge(flag: sv.flag, size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.selectServer, style: const TextStyle(fontSize: 11, color: AppColors.textMutedDark)),
                        const SizedBox(height: 3),
                        Text(
                          sv.localizedCountry(s.km),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          sv.custom ? sv.city : '${sv.city} • ${sv.host}:${sv.port}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textMutedDark),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      PingBadge(pingMs: failed ? null : ping, isApprox: !vpn.pingResults.containsKey(sv.id)),
                      const SizedBox(height: 6),
                      Icon(Icons.chevron_right_rounded, color: Colors.white.withValues(alpha: 0.4), size: 22),
                    ],
                  ),
                ],
              ),
              if (sv.placeholder)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: AppColors.amber, size: 15),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          s.sampleBadge,
                          style: const TextStyle(fontSize: 11, color: AppColors.amber, fontWeight: FontWeight.w600),
                        ),
                      ),
                      InkWell(
                        onTap: () => showConfigEditorDialog(context, existing: sv),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Text(s.edit, style: const TextStyle(fontSize: 11.5, color: AppColors.cyan, fontWeight: FontWeight.w700)),
                        ),
                      ),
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

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String sub;

  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 5),
              Expanded(child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color), textScaler: const TextScaler.linear(1.0)),
          ),
          Text(sub, style: const TextStyle(fontSize: 9.5, color: AppColors.textMutedDark), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _ShortcutTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700), textScaler: const TextScaler.linear(1.0)),
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(subtitle!, style: const TextStyle(fontSize: 10, color: AppColors.textMutedDark), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}
