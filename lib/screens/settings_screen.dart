import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../services/sound_service.dart';
import '../state/settings_controller.dart';
import '../state/vpn_controller.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _serverUrlCtrl;
  late final TextEditingController _apiUrlCtrl;
  late final TextEditingController _groupUrlCtrl;

  @override
  void initState() {
    super.initState();
    final settings = Provider.of<SettingsController>(context, listen: false);
    _serverUrlCtrl = TextEditingController(text: settings.serversUrl);
    _apiUrlCtrl = TextEditingController(text: settings.apiBaseUrl);
    _groupUrlCtrl = TextEditingController(text: settings.groupUrl == 'https://t.me/' ? '' : settings.groupUrl);
  }

  @override
  void dispose() {
    _serverUrlCtrl.dispose();
    _apiUrlCtrl.dispose();
    _groupUrlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final vpn = context.watch<VpnController>();
    final s = settings.s;

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(Responsive.hPadding(context), 12, Responsive.hPadding(context), 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.settingsTitle, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),

                GlowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionTitle(title: s.appearance, icon: Icons.palette_outlined),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.darkMode, style: const TextStyle(fontSize: 14)),
                        value: settings.darkMode,
                        onChanged: settings.setDarkMode,
                      ),
                      const SizedBox(height: 6),
                      Text(s.language, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        children: [
                          ChoiceChip(label: Text(s.khmer), selected: settings.language == 'km', onSelected: (_) => settings.setLanguage('km')),
                          ChoiceChip(label: Text(s.english), selected: settings.language == 'en', onSelected: (_) => settings.setLanguage('en')),
                        ],
                      ),
                      const Divider(height: 26),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.soundEffects, style: const TextStyle(fontSize: 14)),
                        subtitle: Text(s.soundEffectsDesc, style: const TextStyle(fontSize: 12, color: AppColors.textMutedDark)),
                        value: settings.soundEnabled,
                        onChanged: settings.setSoundEnabled,
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            final sound = Provider.of<SoundService>(context, listen: false);
                            final prev = sound.enabled;
                            sound.enabled = true;
                            sound.playLogin();
                            sound.enabled = prev || settings.soundEnabled;
                          },
                          icon: const Icon(Icons.volume_up_rounded, size: 18),
                          label: Text(s.testSoundBtn, style: const TextStyle(fontSize: 12.5)),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                GlowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionTitle(title: s.smartSettings, icon: Icons.bolt_outlined),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.autoConnectBest, style: const TextStyle(fontSize: 14)),
                        subtitle: Text(s.autoConnectBestDesc, style: const TextStyle(fontSize: 12, color: AppColors.textMutedDark)),
                        value: settings.autoBest,
                        onChanged: settings.setAutoBest,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                GlowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionTitle(title: s.networkSection, icon: Icons.dns_outlined),
                      Text(s.serverListUrl, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(s.serverListUrlDesc, style: const TextStyle(fontSize: 11.5, color: AppColors.textMutedDark)),
                      const SizedBox(height: 8),
                      TextField(controller: _serverUrlCtrl, decoration: const InputDecoration(hintText: 'https://raw.githubusercontent.com/.../servers.json')),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () async {
                              await settings.updateConnectionSettings(serversUrl: _serverUrlCtrl.text.trim());
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.settingsSaved)));
                              }
                            },
                            child: Text(s.save),
                          ),
                          FilledButton.tonal(
                            onPressed: () async {
                              await settings.updateConnectionSettings(serversUrl: _serverUrlCtrl.text.trim());
                              await vpn.refreshOnlineServers();
                            },
                            child: Text(s.refreshServersBtn, style: const TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      const Divider(height: 28),
                      TextField(controller: _apiUrlCtrl, decoration: InputDecoration(labelText: s.backendUrlLabel)),
                      const SizedBox(height: 10),
                      TextField(controller: _groupUrlCtrl, decoration: InputDecoration(labelText: s.groupUrlLabel)),
                      const SizedBox(height: 10),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: OutlinedButton(
                          onPressed: () async {
                            await settings.updateConnectionSettings(
                              apiBaseUrl: _apiUrlCtrl.text.trim(),
                              groupUrl: _groupUrlCtrl.text.trim(),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.settingsSaved)));
                            }
                          },
                          child: Text(s.save),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                GlowCard(
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Image.asset('assets/logo.png', width: 40, height: 40),
                        title: const Text('OsjaVPN', style: TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: const Text('Version 1.0.0 • WireGuard (wireguard-go)', style: TextStyle(fontSize: 11.5, color: AppColors.textMutedDark)),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.description_outlined),
                        title: Text(s.openSourceLicenses, style: const TextStyle(fontSize: 14)),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          showLicensePage(
                            context: context,
                            applicationName: 'OsjaVPN',
                            applicationVersion: '1.0.0',
                            applicationIcon: Padding(padding: const EdgeInsets.all(12), child: Image.asset('assets/logo.png', width: 72, height: 72)),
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
}
