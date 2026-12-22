import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/auth_controller.dart';
import '../state/settings_controller.dart';
import '../widgets/common.dart';

class SplashGateView extends StatelessWidget {
  const SplashGateView({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Provider.of<SettingsController>(context).s;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/logo.png', width: 108, height: 108),
              const SizedBox(height: 20),
              Text('OsjaVPN', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
              const SizedBox(height: 6),
              Text(s.tagline, style: const TextStyle(color: AppColors.textMutedDark, fontSize: 13)),
              const SizedBox(height: 28),
              const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.6, color: AppColors.mint)),
              const SizedBox(height: 14),
              Text(s.checking, style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}

class GateScreen extends StatefulWidget {
  const GateScreen({super.key});

  @override
  State<GateScreen> createState() => _GateScreenState();
}

class _GateScreenState extends State<GateScreen> {
  late final TextEditingController _apiCtrl;
  late final TextEditingController _groupCtrl;

  @override
  void initState() {
    super.initState();
    final settings = Provider.of<SettingsController>(context, listen: false);
    _apiCtrl = TextEditingController(text: settings.apiBaseUrl);
    _groupCtrl = TextEditingController(text: settings.groupUrl == 'https://t.me/' ? '' : settings.groupUrl);
  }

  @override
  void dispose() {
    _apiCtrl.dispose();
    _groupCtrl.dispose();
    super.dispose();
  }

  Future<void> _applyUrls(AuthController auth) async {
    final settings = Provider.of<SettingsController>(context, listen: false);
    await settings.updateConnectionSettings(
      apiBaseUrl: _apiCtrl.text.trim(),
      groupUrl: _groupCtrl.text.trim(),
    );
    await auth.init();
  }

  String? _mapError(String? code, bool km) {
    if (code == null) return null;
    switch (code) {
      case 'NETWORK':
        return km ? 'មិនអាចភ្ជាប់ទៅ Server ផ្ទៀងផ្ទាត់បានទេ។ សូមពិនិត្យអ៊ីនធឺណិត ឬ URL របស់ Worker ហើយព្យាយាមម្ដងទៀត។' : 'Cannot reach the verification server. Check your internet or Worker URL and try again.';
      case 'NO_BACKEND':
        return km ? 'សូមដាក់អាសយដ្ឋាន Worker (Backend URL) ជាមុនសិន។' : 'Please enter the Worker (Backend) URL first.';
      case 'LINK':
        return km ? 'មិនអាចបើក Telegram ឬតំណភ្ជាប់បានទេ។ សូមពិនិត្យថាបានដំឡើង Telegram។' : 'Could not open Telegram or the link. Please check that Telegram is installed.';
      default:
        return code;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final auth = context.watch<AuthController>();
    final s = settings.s;
    final isDark = settings.darkMode;

    final needsGroupBanner = auth.stage == AuthStage.needsMembership || auth.lastAttemptNotMember;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: Responsive.hPadding(context), vertical: 18),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: (constraints.maxHeight - 36).clamp(0, double.infinity)),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: SegmentedButton<String>(
                            showSelectedIcon: false,
                            style: const ButtonStyle(visualDensity: VisualDensity.compact),
                            segments: [
                              ButtonSegment(value: 'km', label: Text(s.khmer, style: const TextStyle(fontSize: 12))),
                              ButtonSegment(value: 'en', label: Text(s.english, style: const TextStyle(fontSize: 12))),
                            ],
                            selected: {settings.language},
                            onSelectionChanged: (v) => settings.setLanguage(v.first),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.mint.withValues(alpha: 0.08),
                            ),
                            child: Image.asset('assets/logo.png', width: 88, height: 88),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          s.gateTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, height: 1.35),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          s.gateSubtitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13.5, color: isDark ? AppColors.textMutedDark : AppColors.textMutedLight, height: 1.5),
                        ),
                        const SizedBox(height: 20),

                        if (!auth.isConfigured)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: GlowCard(
                              borderColor: AppColors.amber.withValues(alpha: 0.6),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.key_rounded, color: AppColors.amber, size: 20),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(s.gateNotConfiguredTitle, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.amber, fontSize: 14)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(s.gateNotConfiguredBody, style: const TextStyle(fontSize: 12.5, height: 1.45)),
                                  const SizedBox(height: 12),
                                  TextField(controller: _apiCtrl, decoration: InputDecoration(labelText: s.backendUrlLabel, hintText: 'https://osjavpn-gate.xxx.workers.dev')),
                                  const SizedBox(height: 10),
                                  TextField(controller: _groupCtrl, decoration: InputDecoration(labelText: s.groupUrlLabel, hintText: 'https://t.me/your_group')),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton(
                                      onPressed: auth.busy ? null : () => _applyUrls(auth),
                                      child: Text(s.applyAndRetryBtn),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        if (needsGroupBanner)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: GlowCard(
                              borderColor: AppColors.coral.withValues(alpha: 0.65),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.group_off_rounded, color: AppColors.coral),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(s.needsMembershipTitle, style: const TextStyle(color: AppColors.coral, fontWeight: FontWeight.w700, fontSize: 14)),
                                        const SizedBox(height: 5),
                                        Text(s.needsMembershipBody, style: const TextStyle(fontSize: 12.5, height: 1.45)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        if (auth.botLaunched && !needsGroupBanner)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: GlowCard(
                              borderColor: AppColors.cyan.withValues(alpha: 0.5),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.sync_rounded, color: AppColors.cyan),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(s.botOpenedHint, style: const TextStyle(fontSize: 12.5, height: 1.45)),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        _StepCard(
                          number: '1',
                          title: s.step1Title,
                          desc: s.step1Desc,
                          child: SizedBox(
                            width: double.infinity,
                            child: FilledButton.tonalIcon(
                              onPressed: () => auth.openGroup(),
                              icon: const Icon(Icons.telegram, color: AppColors.cyan),
                              label: Text(s.joinGroupBtn),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _StepCard(
                          number: '2',
                          title: s.step2Title,
                          desc: s.step2Desc,
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              FilledButton.icon(
                                onPressed: auth.busy ? null : () => auth.openBot(),
                                icon: auth.busy
                                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF041B14)))
                                    : const Icon(Icons.verified_user_rounded),
                                label: Text(s.openBotBtn),
                              ),
                              OutlinedButton.icon(
                                onPressed: auth.busy ? null : () => auth.checkNow(),
                                icon: const Icon(Icons.refresh_rounded, size: 19),
                                label: Text(s.checkNowBtn),
                              ),
                            ],
                          ),
                        ),

                        if (auth.errorText != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.coral.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(_mapError(auth.errorText, s.km) ?? '', style: const TextStyle(color: AppColors.coral, fontSize: 12.5)),
                            ),
                          ),

                        if (auth.infoHint != null && !needsGroupBanner)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              auth.infoHint == 'bot_started_no_group'
                                  ? s.needsMembershipBody
                                  : (s.km ? 'សូមចុច "បើក Bot ផ្ទៀងផ្ទាត់" ម្ដងទៀតដើម្បីទាញយកលេខកូដថ្មី។' : 'Please tap "Open Verification Bot" again to get a fresh code.'),
                              style: const TextStyle(color: AppColors.amber, fontSize: 12.5),
                            ),
                          ),

                        if (auth.isConfigured)
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              childrenPadding: const EdgeInsets.only(bottom: 12),
                              leading: const Icon(Icons.settings_suggest_outlined, size: 20),
                              title: Text(s.advancedConfig, style: const TextStyle(fontSize: 13)),
                              children: [
                                TextField(controller: _apiCtrl, decoration: InputDecoration(labelText: s.backendUrlLabel)),
                                const SizedBox(height: 10),
                                TextField(controller: _groupCtrl, decoration: InputDecoration(labelText: s.groupUrlLabel)),
                                const SizedBox(height: 12),
                                OutlinedButton(
                                  onPressed: () => _applyUrls(auth),
                                  child: Text(s.save),
                                ),
                              ],
                            ),
                          ),

                        if (kDebugMode && !auth.isConfigured)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: OutlinedButton.icon(
                              onPressed: () => auth.enterDebugPreview(),
                              icon: const Icon(Icons.bug_report_outlined, size: 18),
                              label: Text(s.debugPreviewBtn, style: const TextStyle(fontSize: 12)),
                            ),
                          ),

                        const SizedBox(height: 16),
                        Text(
                          s.gatePrivacyNote,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11.5, color: isDark ? AppColors.textMutedDark : AppColors.textMutedLight),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  final String number;
  final String title;
  final String desc;
  final Widget child;

  const _StepCard({
    required this.number,
    required this.title,
    required this.desc,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return GlowCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(color: AppColors.mint, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(number, style: const TextStyle(color: Color(0xFF041B14), fontWeight: FontWeight.w800, fontSize: 14)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 5),
                    Text(desc, style: const TextStyle(fontSize: 12.5, height: 1.45, color: AppColors.textMutedDark)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
