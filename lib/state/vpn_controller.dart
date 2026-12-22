import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/vpn_controller.dart';
import '../models/vpn_server.dart';

class VlessEntry {
  final String name;
  final String uri;
  final String host;
  final int port;
  final String uuid;

  const VlessEntry({
    required this.name,
    required this.uri,
    required this.host,
    required this.port,
    required this.uuid,
  });

  static VlessEntry? parse(String rawInput, {String? customName}) {
    final raw = rawInput.trim();
    if (!raw.startsWith('vless://')) return null;

    final parsed = Uri.tryParse(raw);
    if (parsed == null || parsed.userInfo.isEmpty || parsed.host.isEmpty) {
      return null;
    }

    final port = parsed.port == 0 ? 443 : parsed.port;
    final fragmentName = parsed.fragment.isNotEmpty
        ? Uri.decodeComponent(parsed.fragment)
        : '${parsed.host}:$port';

    final finalName = (customName != null && customName.trim().isNotEmpty)
        ? customName.trim()
        : fragmentName;

    return VlessEntry(
      name: finalName,
      uri: raw,
      host: parsed.host,
      port: port,
      uuid: parsed.userInfo,
    );
  }
}

Future<VlessEntry?> showVlessConfigDialog(
  BuildContext context, {
  VlessEntry? initial,
}) {
  return showDialog<VlessEntry>(
    context: context,
    builder: (_) => _VlessConfigDialog(initial: initial),
  );
}

class _VlessConfigDialog extends StatefulWidget {
  final VlessEntry? initial;
  const _VlessConfigDialog({this.initial});

  @override
  State<_VlessConfigDialog> createState() => _VlessConfigDialogState();
}

class _VlessConfigDialogState extends State<_VlessConfigDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _uriCtrl;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initial?.name ?? '');
    _uriCtrl = TextEditingController(text: widget.initial?.uri ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _uriCtrl.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = (data?.text ?? '').trim();
    if (!mounted) return;
    if (text.isEmpty) {
      setState(() {
        _errorText = 'Clipboard ទទេ។ សូម Copy តំណ vless:// ជាមុន។';
      });
      return;
    }
    setState(() {
      _uriCtrl.text = text;
      if (_nameCtrl.text.trim().isEmpty) {
        final preview = VlessEntry.parse(text);
        if (preview != null) _nameCtrl.text = preview.name;
      }
      _errorText = null;
    });
  }

  void _save() {
    final entry = VlessEntry.parse(_uriCtrl.text, customName: _nameCtrl.text);
    if (entry == null) {
      setState(() {
        _errorText =
            'តំណមិនត្រឹមត្រូវ។ ត្រូវចាប់ផ្តើមដោយ vless://uuid@host:port';
      });
      return;
    }
    Navigator.of(context).pop(entry);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('ដាក់ / កែសម្រួល VLESS Link'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'ឈ្មោះ Profile (ជម្រើស)',
                hintText: 'CAV 1-vless-ws',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _uriCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'VLESS URI',
                hintText: 'vless://uuid@host:port?type=ws&security=none...#Name',
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _pasteFromClipboard,
                icon: const Icon(Icons.content_paste_rounded, size: 18),
                label: const Text('Paste ពី Clipboard'),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 6),
              Text(
                _errorText!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('បោះបង់'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('រក្សាទុក'),
        ),
      ],
    );
  }
}

Future<void> startServerWithPlaceholderCheck(
  BuildContext context,
  VpnController controller,
  VpnServer server,
) async {
  controller.selectServer(server);
  await controller.connect(server: server);
}

Future<void> showConfigEditorDialog(
  BuildContext context, [
  VpnController? controller,
  VpnServer? server,
  VpnServer? existing,
]) async {
  final target = existing ?? server;
  final initial = (target != null && target.isVless)
      ? VlessEntry.parse(target.config, customName: target.country)
      : null;
  final entry = await showVlessConfigDialog(context, initial: initial);
  if (entry == null || !context.mounted || controller == null) return;

  final ok = target != null
      ? controller.updateServerConfig(target, entry.uri, newLabel: entry.name)
      : controller.importConfigText(entry.uri, label: entry.name);

  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        ok ? 'បានរក្សាទុក VLESS: ${entry.name}' : 'តំណ VLESS មិនត្រឹមត្រូវ។',
      ),
    ),
  );
}

Future<void> showSpeedTestDialog(
  BuildContext context, [
  VpnController? controller,
]) async {
  if (controller == null) return;
  await controller.runSpeedTest();
  if (!context.mounted) return;
  final last = controller.lastSpeedTest;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('លទ្ធផលតេស្តល្បឿន'),
      content: Text(
        last == null
            ? 'មិនមានទិន្នន័យតេស្ត។'
            : 'មធ្យម: ${last.averageMbps.toStringAsFixed(2)} Mbps\nកំពូល: ${last.peakMbps.toStringAsFixed(2)} Mbps',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('បិទ'),
        ),
      ],
    ),
  );
}

Future<void> showPublicIpDialog(
  BuildContext context, [
  VpnController? controller,
]) async {
  if (controller == null) return;
  await controller.checkPublicIp();
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Public IP'),
      content: Text(controller.publicIp ?? 'មិនអាចទាញ IP បាន។'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('បិទ'),
        ),
      ],
    ),
  );
}
