import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/auth_controller.dart';
import '../state/settings_controller.dart';
import '../state/vpn_controller.dart';
import 'gate_screen.dart';
import 'home_screen.dart';
import 'servers_screen.dart';
import 'settings_screen.dart';
import 'tools_screen.dart';

class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Provider.of<AuthController>(context, listen: false).onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final stage = context.watch<AuthController>().stage;
    return switch (stage) {
      AuthStage.checking => const SplashGateView(),
      AuthStage.unlocked => const MainShell(),
      AuthStage.unauthenticated || AuthStage.needsMembership => const GateScreen(),
    };
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  VpnController? _vpn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final vpn = Provider.of<VpnController>(context, listen: false);
    if (_vpn != vpn) {
      _vpn?.removeListener(_onVpnChanged);
      _vpn = vpn;
      _vpn?.addListener(_onVpnChanged);
    }
  }

  void _onVpnChanged() {
    final vpn = _vpn;
    if (vpn == null || !mounted) return;
    final notice = vpn.consumeNotice();
    if (notice == null || notice.isEmpty) return;
    final s = Provider.of<SettingsController>(context, listen: false).s;

    String text;
    Color bg = const Color(0xFF0F3D33);
    switch (notice) {
      case 'connected':
        text = s.connectedMsg;
        bg = const Color(0xFF0B6B53);
        break;
      case 'disconnected':
        text = s.disconnectedMsg;
        break;
      case 'invalid_config':
        text = s.invalidConfig;
        bg = const Color(0xFF7A2438);
        break;
      case 'vless_platform_unsupported':
        text = s.vlessPlatformUnsupported;
        bg = const Color(0xFF7A2438);
        break;
      case 'vless_permission_denied':
        text = s.vlessPermissionDenied;
        bg = const Color(0xFF7A2438);
        break;
      case 'connect_timeout':
        text = s.km ? 'ផុតពេលកំណត់ក្នុងការភ្ជាប់ VPN។' : 'Connection timed out.';
        bg = const Color(0xFF7A2438);
        break;
      case 'connect_incomplete':
        text = s.km ? 'មិនអាចចាប់ផ្ដើម Tunnel បានទេ។ សូមពិនិត្យ Config និង Endpoint របស់ម៉ាស៊ីនបម្រើ។' : 'Could not establish tunnel. Check server config and endpoint.';
        bg = const Color(0xFF7A2438);
        break;
      case 'servers_refreshed':
        text = s.saveSuccess;
        bg = const Color(0xFF0B6B53);
        break;
      case 'servers_refresh_failed':
      case 'speed_test_error':
        text = s.serverError;
        bg = const Color(0xFF7A2438);
        break;
      default:
        text = notice;
        bg = const Color(0xFF7A2438);
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
          backgroundColor: bg,
          duration: const Duration(seconds: 4),
        ),
      );
  }

  void _selectTab(int value) => setState(() => _index = value);

  @override
  void dispose() {
    _vpn?.removeListener(_onVpnChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Provider.of<SettingsController>(context).s;
    final destinations = [
      (icon: Icons.shield_outlined, selectedIcon: Icons.shield_rounded, label: s.homeTab),
      (icon: Icons.dns_outlined, selectedIcon: Icons.dns_rounded, label: s.serversTab),
      (icon: Icons.widgets_outlined, selectedIcon: Icons.widgets_rounded, label: s.toolsTab),
      (icon: Icons.tune_rounded, selectedIcon: Icons.tune_rounded, label: s.settingsTab),
    ];

    final pages = [
      HomeScreen(onOpenServers: () => _selectTab(1), onOpenSettings: () => _selectTab(3)),
      ServersScreen(onServerChosen: () => _selectTab(0)),
      const ToolsScreen(),
      const SettingsScreen(),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final body = IndexedStack(index: _index, children: pages);

        if (wide) {
          return Scaffold(
            body: SafeArea(
              child: Row(
                children: [
                  NavigationRail(
                    selectedIndex: _index,
                    labelType: NavigationRailLabelType.all,
                    leading: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Image.asset('assets/logo.png', width: 42, height: 42),
                    ),
                    destinations: [
                      for (final d in destinations)
                        NavigationRailDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: Text(d.label)),
                    ],
                    onDestinationSelected: _selectTab,
                  ),
                  const VerticalDivider(width: 1, thickness: 1),
                  Expanded(child: body),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _selectTab,
            destinations: [
              for (final d in destinations)
                NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: d.label),
            ],
          ),
        );
      },
    );
  }
}
