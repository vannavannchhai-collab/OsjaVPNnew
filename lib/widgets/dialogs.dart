import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/vpn_server.dart';
import '../models/vless_link.dart';
import '../state/settings_controller.dart';
import '../state/vpn_controller.dart';

/// Counts how many lines of [text] look like vless:// links.
int _countVlessLines(String text) {
  var n = 0;
  for (final line in text.split(RegExp(r'[\r\n]+'))) {
    if (VlessLink.looksLikeVless(line.trim())) n++;
  }
  return n;
}

/// Counts how many lines of [text] are fully valid vless:// links.
int _countValidVlessLines(String text) {
  var n = 0;
  for (final line in text.split(RegExp(r'[\r\n]+'))) {
    if (VlessLink.tryParse(line.trim()) != null) n++;
  }
  return n;
}

/// Opens the "paste VLESS link" import dialog — the primary way to add
/// servers now that the built-in sample machines are gone.
///
/// Accepts one or more `vless://` share links (one per line) or a WireGuard
/// wg-quick config; the type is detected automatically while typing.
Future<void> showPasteLinkDialog(BuildContext context) async {
  final s = Provider.of<SettingsController>(context, listen: false).s;
  final vpn = Provider.of<VpnController>(context, listen: false);
  final linkCtrl = TextEditingController();
  final labelCtrl = TextEditingController();

  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final text = linkCtrl.text.trim();
          final vlessLikeCount = _countVlessLines(text);
          final validVlessCount = _countValidVlessLines(text);
          final isVlessInput = vlessLikeCount > 0;
          final isWg = !isVlessInput && VpnServer.isValidWgQuick(text);
          // Invalid vless lines are skipped on import, so one good link is enough.
          final canSave = validVlessCount > 0 || isWg;

          return AlertDialog(
            title: Text(s.pasteVlessTitle),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: labelCtrl,
                      decoration: InputDecoration(labelText: s.configNameLabel),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: linkCtrl,
                      maxLines: 8,
                      minLines: 5,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                      decoration: InputDecoration(
                        hintText: s.pasteVlessHint,
                        alignLabelWithHint: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    if (validVlessCount > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          s.vlessDetected(validVlessCount),
                          style: const TextStyle(color: AppColors.mint, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    if (text.isNotEmpty && !canSave)
                      Text(
                        isVlessInput ? s.vlessInvalid : s.invalidConfig,
                        style: const TextStyle(color: AppColors.coral, fontSize: 12),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s.cancel)),
              FilledButton(
                onPressed: canSave
                    ? () {
                        final messenger = ScaffoldMessenger.of(dialogContext);
                        if (validVlessCount > 0) {
                          final n = vpn.importVlessLinks(linkCtrl.text, label: labelCtrl.text.trim());
                          if (n > 0) {
                            Navigator.pop(dialogContext);
                            messenger.showSnackBar(SnackBar(content: Text(s.vlessImportedMsg(n))));
                          }
                        } else {
                          final ok = vpn.importConfigText(linkCtrl.text, label: labelCtrl.text.trim());
                          if (ok) {
                            Navigator.pop(dialogContext);
                            messenger.showSnackBar(SnackBar(content: Text(s.importSuccess)));
                          }
                        }
                      }
                    : null,
                child: Text(s.save),
              ),
            ],
          );
        },
      );
    },
  );
  linkCtrl.dispose();
  labelCtrl.dispose();
}

/// Opens the WireGuard config editor dialog for either importing a new profile
/// or overriding an existing server config. VLESS profiles validate their
/// share link instead of a wg-quick body.
Future<bool> showConfigEditorDialog(
  BuildContext context, {
  VpnServer? existing,
  String? initialLabel,
}) async {
  final s = Provider.of<SettingsController>(context, listen: false).s;
  final vpn = Provider.of<VpnController>(context, listen: false);
  final editingVless = existing?.isVless ?? false;
  final configCtrl = TextEditingController(text: existing?.config ?? '');
  final labelCtrl = TextEditingController(text: initialLabel ?? existing?.country ?? '');

  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final currentValid = editingVless
              ? VpnServer.isValidVless(configCtrl.text)
              : VpnServer.isValidWgQuick(configCtrl.text);
          return AlertDialog(
            title: Text(editingVless ? s.configEditorTitleVless : s.configEditorTitle),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: labelCtrl,
                      decoration: InputDecoration(labelText: s.configNameLabel),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: configCtrl,
                      maxLines: 12,
                      minLines: 8,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                      decoration: InputDecoration(
                        hintText: editingVless ? s.configTextHintVless : s.configTextHint,
                        alignLabelWithHint: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (!currentValid && configCtrl.text.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          editingVless ? s.vlessInvalid : s.invalidConfig,
                          style: const TextStyle(color: AppColors.coral, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(s.cancel)),
              FilledButton(
                onPressed: () {
                  bool ok;
                  if (existing == null) {
                    ok = vpn.importConfigText(configCtrl.text, label: labelCtrl.text.trim());
                  } else {
                    ok = vpn.updateServerConfig(existing, configCtrl.text, newLabel: labelCtrl.text.trim());
                  }
                  if (ok) {
                    Navigator.pop(dialogContext, true);
                  } else {
                    setState(() {});
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(content: Text(editingVless ? s.vlessInvalid : s.invalidConfig)),
                    );
                  }
                },
                child: Text(s.save),
              ),
            ],
          );
        },
      );
    },
  );
  configCtrl.dispose();
  labelCtrl.dispose();
  return result ?? false;
}

/// Shows real download speed test dialog with live Mbps values.
Future<void> showSpeedTestDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return Consumer<VpnController>(
        builder: (context, v, _) {
          final s = Provider.of<SettingsController>(context).s;
          final shownMbps = v.isSpeedTesting ? v.currentSpeedMbps : (v.lastSpeedTest?.averageMbps ?? v.currentSpeedMbps);
          return AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.speed_rounded, color: AppColors.mint),
                const SizedBox(width: 8),
                Expanded(child: Text(s.speedTestTitle)),
              ],
            ),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 8),
                  Text(
                    shownMbps.toStringAsFixed(1),
                    style: TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    textScaler: const TextScaler.linear(1.0),
                  ),
                  const Text('Mbps', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 14),
                  if (v.isSpeedTesting)
                    LinearProgressIndicator(
                      value: (v.currentSpeedMbps / (v.peakSpeedMbps * 1.25 + 1)).clamp(0.05, 1.0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    '${s.peakSpeed}: ${v.peakSpeedMbps.toStringAsFixed(1)} Mbps',
                    style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(s.speedTestDesc, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
            actions: [
              if (v.isSpeedTesting)
                OutlinedButton(
                  onPressed: () => v.cancelSpeedTest(),
                  child: Text(s.stopSpeedTest),
                )
              else
                TextButton(
                  onPressed: () {
                    v.cancelSpeedTest();
                    Navigator.pop(dialogContext);
                  },
                  child: Text(s.close),
                ),
              if (!v.isSpeedTesting)
                FilledButton.icon(
                  onPressed: () => v.runSpeedTest(),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(s.startSpeedTest),
                ),
            ],
          );
        },
      );
    },
  );
}

Future<void> showPublicIpDialog(BuildContext context) async {
  final vpn = Provider.of<VpnController>(context, listen: false);
  final s = Provider.of<SettingsController>(context, listen: false).s;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return Consumer<VpnController>(
        builder: (context, v, _) {
          return AlertDialog(
            title: Text(s.publicIp),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (v.isCheckingIp)
                    const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())
                  else
                    SelectableText(
                      v.publicIp ?? '—',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.cyan),
                    ),
                  const SizedBox(height: 12),
                  Text(s.publicIpDesc, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5)),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => v.checkPublicIp(),
                child: Text(s.checkPublicIpBtn),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(s.close),
              ),
            ],
          );
        },
      );
    },
  );
  if (!vpn.isCheckingIp) unawaited(vpn.checkPublicIp());
}

/// Handles connecting a server, showing a helpful prompt if it is still a sample placeholder.
Future<void> startServerWithPlaceholderCheck(BuildContext context, VpnServer server) async {
  final vpn = Provider.of<VpnController>(context, listen: false);
  final s = Provider.of<SettingsController>(context, listen: false).s;

  if (server.placeholder) {
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: AppColors.amber),
              const SizedBox(width: 8),
              Expanded(child: Text(s.placeholderWarningTitle)),
            ],
          ),
          content: Text(s.placeholderWarningBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'cancel'),
              child: Text(s.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'try'),
              child: Text(s.tryAnyway),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'edit'),
              child: Text(s.enterRealConfig),
            ),
          ],
        );
      },
    );
    if (!context.mounted) return;

    if (action == 'edit') {
      final saved = await showConfigEditorDialog(context, existing: server);
      if (!saved) return;
      if (!context.mounted) return;
      final matches = vpn.servers.where((e) => e.id == server.id);
      final updated = matches.isNotEmpty ? matches.first : server.copyWith(placeholder: false);
      vpn.selectServer(updated);
      await vpn.connect(server: updated);
    } else if (action == 'try') {
      vpn.selectServer(server);
      await vpn.connect(server: server);
    }
    return;
  }

  vpn.selectServer(server);
  await vpn.connect(server: server);
}
