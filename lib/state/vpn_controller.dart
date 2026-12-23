import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_config.dart';
import '../models/vpn_server.dart';
import '../models/vless_link.dart';
import '../services/server_repository.dart';
import '../services/sound_service.dart';
import '../services/storage_service.dart';
import '../services/vless_engine.dart';
import '../services/vpn_bridge.dart';

enum VpnUiState { disconnected, connecting, connected, disconnecting }

class LogEntry {
  final DateTime time;
  final String message;
  LogEntry(this.time, this.message);

  String get formattedTime {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
  }
}

class VpnController extends ChangeNotifier {
  final VpnBridge bridge;
  final ServerRepository repository;
  final SoundService sound;
  final String Function() getServersUrl;

  /// Xray (VLESS) engine — Android + iOS; kept lazy so tests never touch it.
  final VlessEngine vlessEngine;

  VpnController({
    VpnBridge? bridge,
    ServerRepository? repository,
    SoundService? sound,
    String Function()? getServersUrl,
    VlessEngine? vlessEngine,
  })  : bridge = bridge ?? VpnBridge(),
        repository = repository ?? ServerRepository(),
        sound = sound ?? SoundService(enabled: false, disablePlatformAudio: true),
        getServersUrl = getServersUrl ?? (() => ''),
        vlessEngine = vlessEngine ?? VlessEngine(iosAppBundleId: AppConfig.iosAppBundleId);

  /// Protocol of the tunnel that is currently up (or was last up).
  String _activeProtocol = VpnProtocol.wireguard;

  final List<VpnServer> _servers = [];
  List<VpnServer> get servers => List.unmodifiable(_servers);

  VpnServer? _selectedServer;
  VpnServer? get selectedServer => _selectedServer;

  VpnUiState _state = VpnUiState.disconnected;
  VpnUiState get state => _state;

  int _rxBytes = 0;
  int _txBytes = 0;
  double _downBps = 0;
  double _upBps = 0;
  int _connectedSeconds = 0;
  int get rxBytes => _rxBytes;
  int get txBytes => _txBytes;
  double get downBps => _downBps;
  double get upBps => _upBps;
  int get connectedSeconds => _connectedSeconds;

  final Map<String, int> _pingResults = {};
  final Set<String> _pingFailed = {};
  final Set<String> _pingingIds = {};
  Map<String, int> get pingResults => Map.unmodifiable(_pingResults);
  Set<String> get pingFailed => Set.unmodifiable(_pingFailed);
  bool get isPinging => _pingingIds.isNotEmpty;

  bool _isPingingAll = false;
  bool get isPingingAll => _isPingingAll;

  bool _isSpeedTesting = false;
  bool get isSpeedTesting => _isSpeedTesting;
  double _speedMbps = 0;
  double _peakMbps = 0;
  double get currentSpeedMbps => _speedMbps;
  double get peakSpeedMbps => _peakMbps;
  SpeedTestResult? _lastSpeedTest;
  SpeedTestResult? get lastSpeedTest => _lastSpeedTest;
  bool _cancelSpeedTest = false;

  String? _publicIp;
  bool _isCheckingIp = false;
  String? get publicIp => _publicIp;
  bool get isCheckingIp => _isCheckingIp;

  final List<LogEntry> _logs = [];
  List<LogEntry> get logs => List.unmodifiable(_logs);

  String? _notice;
  String? consumeNotice() {
    final value = _notice;
    _notice = null;
    return value;
  }

  final Map<String, String> _overrides = {};
  final List<VpnServer> _customServers = [];
  List<VpnServer> _remoteServers = [];
  Timer? _timer;
  int _pollFailures = 0;
  String? _connectedServerId;
  bool _disposed = false;
  bool _busyConnect = false;

  bool get isBusyConnect => _busyConnect;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void addLog(String message) {
    _logs.insert(0, LogEntry(DateTime.now(), message));
    if (_logs.length > 150) _logs.removeRange(150, _logs.length);
    _notify();
  }

  void clearLogs() {
    _logs.clear();
    _notify();
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final customRaw = prefs.getString(StorageService.keyCustomServers);
    if (customRaw != null) {
      try {
        final list = jsonDecode(customRaw) as List;
        _customServers
          ..clear()
          ..addAll(list.whereType<Map>().map((m) => VpnServer.fromJson(m.cast<String, dynamic>())));
      } catch (_) {}
    }
    final overridesRaw = prefs.getString(StorageService.keyServerOverrides);
    if (overridesRaw != null) {
      try {
        final map = jsonDecode(overridesRaw) as Map<String, dynamic>;
        _overrides
          ..clear()
          ..addAll(map.map((k, v) => MapEntry(k, v as String)));
      } catch (_) {}
    }
    final remoteCache = prefs.getString('pref_remote_servers_cache');
    if (remoteCache != null && _remoteServers.isEmpty) {
      try {
        _remoteServers = repository.parseServerList(jsonDecode(remoteCache));
      } catch (_) {}
    }

    await _rebuildServers(preserveSelectionId: prefs.getString(StorageService.keySelectedServer));
    _state = VpnUiState.disconnected;
    addLog('App initialized. Loaded ${_servers.length} server profiles.');
    await _syncInitialStatus();

    final serverUrl = getServersUrl().trim();
    if (serverUrl.isNotEmpty) {
      unawaited(refreshOnlineServers(notifyOnSuccess: false));
    }
  }

  Future<void> _syncInitialStatus() async {
    final native = await bridge.getStatus();
    if (native.state == 'connected') {
      _state = VpnUiState.connected;
      _rxBytes = native.rxBytes;
      _txBytes = native.txBytes;
      if (native.name.isNotEmpty) {
        final match = _servers.where((s) => s.id == _connectedServerId || s.countryCode == native.name);
        if (match.isNotEmpty) _selectedServer = match.first;
      }
      _startTimer();
      addLog('Restored active VPN session from system service.');
    }
    _notify();
  }

  Future<void> _rebuildServers({String? preserveSelectionId}) async {
    final bundled = await repository.loadBundled();
    final byId = <String, VpnServer>{};

    void addServer(VpnServer s) {
      final overridden = _overrides[s.id];
      byId[s.id] = overridden != null
          ? s.copyWith(
              config: overridden,
              protocol: VpnServer.detectProtocol(overridden),
              placeholder: false,
            )
          : s;
    }

    for (final s in bundled) {
      addServer(s);
    }
    for (final s in _remoteServers) {
      addServer(s);
    }
    for (final s in _customServers) {
      byId[s.id] = s;
    }

    _servers
      ..clear()
      ..addAll(byId.values);

    if (preserveSelectionId != null) {
      final found = _servers.where((s) => s.id == preserveSelectionId);
      if (found.isNotEmpty) {
        _selectedServer = found.first;
      }
    }
    if (_selectedServer == null || !_servers.any((s) => s.id == _selectedServer!.id)) {
      if (_customServers.isNotEmpty) {
        _selectedServer = _servers.firstWhere((s) => s.id == _customServers.first.id, orElse: () => _servers.first);
      } else if (_servers.isNotEmpty) {
        _selectedServer = _servers.first;
      }
    }
    if (_selectedServer != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(StorageService.keySelectedServer, _selectedServer!.id);
    }
    _notify();
  }

  void selectServer(VpnServer server) {
    _selectedServer = server;
    SharedPreferences.getInstance().then(
      (p) => p.setString(StorageService.keySelectedServer, server.id),
    );
    _notify();
  }

  int effectiveLatency(VpnServer s) {
    final measured = _pingResults[s.id];
    if (measured != null && !_pingFailed.contains(s.id)) return measured;
    return s.baseLatency;
  }

  Future<int?> pingServer(VpnServer server) async {
    if (_pingingIds.contains(server.id)) return _pingResults[server.id];
    _pingingIds.add(server.id);
    _notify();
    final host = server.host;
    final port = server.port;
    final ms = await bridge.measurePing(host, port);
    if (ms != null) {
      _pingResults[server.id] = ms;
      _pingFailed.remove(server.id);
    } else {
      _pingFailed.add(server.id);
    }
    _pingingIds.remove(server.id);
    _notify();
    return ms;
  }

  Future<void> pingAllServers({bool onlyFiltered = false, List<VpnServer>? targets}) async {
    if (_isPingingAll) return;
    _isPingingAll = true;
    _notify();
    final list = targets ?? _servers;
    // Run in small concurrent batches of 6 to avoid network congestion.
    for (var i = 0; i < list.length; i += 6) {
      final batch = list.skip(i).take(6).toList();
      await Future.wait(batch.map((s) => pingServer(s)));
    }
    _isPingingAll = false;
    addLog('Ping sweep completed for ${list.length} servers.');
    _notify();
  }

  Future<VpnServer?> pickSmartServer({List<VpnServer>? candidates}) async {
    final pool = (candidates ?? _servers).where((s) => !s.placeholder).toList();
    final usable = pool.isNotEmpty ? pool : (candidates ?? _servers);
    if (usable.isEmpty) return null;
    await pingAllServers(targets: usable.take(12).toList());
    final ranked = List<VpnServer>.from(usable)
      ..sort((a, b) => effectiveLatency(a).compareTo(effectiveLatency(b)));
    return ranked.first;
  }

  Future<void> connect({VpnServer? server}) async {
    final target = server ?? _selectedServer;
    if (target == null || _busyConnect || _state == VpnUiState.connected || _state == VpnUiState.connecting) {
      return;
    }
    if (target.isVless) {
      await _connectVless(target);
      return;
    }
    _activeProtocol = VpnProtocol.wireguard;
    if (!VpnServer.isValidWgQuick(target.config)) {
      _notice = 'invalid_config';
      _notify();
      return;
    }
    _selectedServer = target;
    _busyConnect = true;
    _state = VpnUiState.connecting;
    _pollFailures = 0;
    _notify();
    addLog('Connecting to ${target.country} (${target.host}:${target.port}) via WireGuard...');

    try {
      var native = await bridge.connect(config: target.config, name: target.id);
      var attempts = 0;
      while (native.state == 'connecting' && attempts < 20) {
        await Future<void>.delayed(const Duration(seconds: 1));
        native = await bridge.getStatus();
        attempts++;
      }

      if (native.state == 'connected') {
        _setConnectedState(native);
        unawaited(sound.playConnect());
        addLog('Tunnel UP with ${target.country} (${target.host}).');
        _notice = 'connected';
      } else {
        _state = VpnUiState.disconnected;
        addLog('VPN start returned state: ${native.state}.');
        _notice = 'connect_incomplete';
      }
    } on TimeoutException {
      _state = VpnUiState.disconnected;
      addLog('Connection timed out.');
      _notice = 'connect_timeout';
    } catch (e) {
      _state = VpnUiState.disconnected;
      final message = e.toString().replaceAll('PlatformException(', '').replaceAll(')', '');
      addLog('Connection failed: $message');
      _notice = message;
    } finally {
      _busyConnect = false;
      _notify();
    }
  }

  /// Connects through the embedded Xray core (VLESS). Works on Android
  /// (VpnService + tun2socks) and iOS (XrayTunnel packet tunnel extension).
  Future<void> _connectVless(VpnServer target) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      _notice = 'vless_platform_unsupported';
      addLog('VLESS is only supported on Android and iOS.');
      _notify();
      return;
    }
    final link = VlessLink.tryParse(target.config);
    if (link == null) {
      _notice = 'invalid_config';
      _notify();
      return;
    }
    _selectedServer = target;
    _busyConnect = true;
    _state = VpnUiState.connecting;
    _pollFailures = 0;
    _notify();
    addLog('Connecting to ${target.country} (${link.host}:${link.port}) via VLESS (Xray)...');

    try {
      await vlessEngine.ensureInitialized();
      final granted = await vlessEngine.requestPermission();
      if (!granted) {
        _state = VpnUiState.disconnected;
        addLog('VLESS connect: VPN permission denied.');
        _notice = 'vless_permission_denied';
        return;
      }
      _activeProtocol = VpnProtocol.vless;
      await vlessEngine.connect(vlessLink: target.config, remark: target.country);

      var attempts = 0;
      while (vlessEngine.lastState != 'connected' && attempts < 15) {
        await Future<void>.delayed(const Duration(seconds: 1));
        attempts++;
      }

      if (vlessEngine.lastState == 'connected') {
        _setConnectedState(
          VpnNativeStatus(
            state: 'connected',
            name: target.id,
            rxBytes: 0,
            txBytes: 0,
            lastHandshake: 0,
          ),
        );
        unawaited(sound.playConnect());
        addLog('VLESS tunnel UP with ${target.country} (${link.host}).');
        _notice = 'connected';
      } else {
        _state = VpnUiState.disconnected;
        addLog('VLESS start returned state: ${vlessEngine.lastState}.');
        _notice = 'connect_incomplete';
      }
    } on TimeoutException {
      _state = VpnUiState.disconnected;
      addLog('Connection timed out.');
      _notice = 'connect_timeout';
    } catch (e) {
      _state = VpnUiState.disconnected;
      final message = e.toString().replaceAll('PlatformException(', '').replaceAll(')', '');
      addLog('VLESS connection failed: $message');
      _notice = message;
    } finally {
      _busyConnect = false;
      _notify();
    }
  }

  void _setConnectedState(VpnNativeStatus native) {
    _state = VpnUiState.connected;
    _rxBytes = native.rxBytes;
    _txBytes = native.txBytes;
    _connectedServerId = _selectedServer?.id;
    _connectedSeconds = 0;
    _downBps = 0;
    _upBps = 0;
    _startTimer();
  }

  Future<void> disconnect() async {
    if (_state == VpnUiState.disconnected || _state == VpnUiState.disconnecting) return;
    _timer?.cancel();
    _state = VpnUiState.disconnecting;
    _notify();
    try {
      if (_activeProtocol == VpnProtocol.vless) {
        await vlessEngine.disconnect();
      } else {
        await bridge.disconnect();
      }
    } catch (_) {
      // Ensure UI returns to disconnected even if bridge reported error.
    }
    _state = VpnUiState.disconnected;
    _downBps = 0;
    _upBps = 0;
    _rxBytes = 0;
    _txBytes = 0;
    _connectedSeconds = 0;
    _connectedServerId = null;
    _activeProtocol = VpnProtocol.wireguard;
    unawaited(sound.playDisconnect());
    addLog('VPN disconnected by user.');
    _notice = 'disconnected';
    _notify();
  }

  Future<void> toggle() async {
    if (_state == VpnUiState.connected || _state == VpnUiState.connecting) {
      await disconnect();
    } else {
      await connect();
    }
  }

  Future<void> smartConnect() async {
    final best = await pickSmartServer();
    if (best == null) return;
    _selectedServer = best;
    _notify();
    await connect(server: best);
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
      _connectedSeconds++;
      try {
        final usingVless = _activeProtocol == VpnProtocol.vless;
        final native = usingVless ? vlessEngine.currentStatus : await bridge.getTraffic();
        if (_state != VpnUiState.connected) return;
        if (usingVless && native.state == 'disconnected') {
          // The Xray service dropped on its own (system kill or crash).
          _timer?.cancel();
          _state = VpnUiState.disconnected;
          _downBps = 0;
          _upBps = 0;
          addLog('VPN tunnel stopped by system.');
          _notice = 'disconnected';
          _notify();
          return;
        }
        if (native.state == 'disconnected' && native.rxBytes == 0 && native.txBytes == 0 && native.name.isEmpty) {
          // On Android native state is authoritative; ignore if we know iOS session is just querying traffic.
          final direct = await bridge.getStatus();
          if (direct.state == 'disconnected' && _pollFailures > 2) {
            _timer?.cancel();
            _state = VpnUiState.disconnected;
            _downBps = 0;
            _upBps = 0;
            addLog('VPN tunnel stopped by system.');
            _notify();
            return;
          }
          _pollFailures++;
        } else {
          _pollFailures = 0;
        }

        final deltaRx = native.rxBytes - _rxBytes;
        final deltaTx = native.txBytes - _txBytes;
        if (deltaRx >= 0 && deltaTx >= 0 && native.rxBytes + native.txBytes >= _rxBytes + _txBytes) {
          _downBps = _downBps * 0.35 + deltaRx * 0.65;
          _upBps = _upBps * 0.35 + deltaTx * 0.65;
          _rxBytes = native.rxBytes;
          _txBytes = native.txBytes;
        } else {
          _rxBytes = native.rxBytes;
          _txBytes = native.txBytes;
          _downBps = 0;
          _upBps = 0;
        }
        _notify();
      } catch (_) {
        _pollFailures++;
      }
    });
  }

  Future<void> runSpeedTest() async {
    if (_isSpeedTesting) return;
    _isSpeedTesting = true;
    _speedMbps = 0;
    _peakMbps = 0;
    _cancelSpeedTest = false;
    addLog('Started download speed test.');
    _notify();
    try {
      final result = await bridge.runSpeedTest(
        onProgress: (current, peak) {
          if (_disposed) return;
          _speedMbps = current;
          _peakMbps = peak > _peakMbps ? peak : _peakMbps;
          _notify();
        },
        shouldCancel: () => _cancelSpeedTest,
      );
      _lastSpeedTest = result;
      _speedMbps = result.averageMbps;
      _peakMbps = result.peakMbps;
      addLog('Speed test finished: ${result.averageMbps.toStringAsFixed(2)} Mbps (peak ${result.peakMbps.toStringAsFixed(2)}).');
    } catch (e) {
      addLog('Speed test error: $e');
      _notice = 'speed_test_error';
    } finally {
      _isSpeedTesting = false;
      _cancelSpeedTest = false;
      _notify();
    }
  }

  void cancelSpeedTest() {
    _cancelSpeedTest = true;
    _isSpeedTesting = false;
    _notify();
  }

  Future<void> checkPublicIp() async {
    if (_isCheckingIp) return;
    _isCheckingIp = true;
    _notify();
    _publicIp = await bridge.fetchPublicIp();
    _isCheckingIp = false;
    addLog('Public IP checked: ${_publicIp ?? 'unavailable'}');
    _notify();
  }

  bool importConfigText(String text, {String? label}) {
    final clean = text.trim();
    if (VpnServer.isVlessText(clean)) {
      return importVlessLinks(clean, label: label) > 0;
    }
    if (!VpnServer.isValidWgQuick(clean)) return false;

    // If an existing custom profile has identical keys+endpoint, replace it.
    final key = VpnServer.extractPrivateKey(clean);
    final host = VpnServer.parseEndpoint(clean).$1;
    final existingIndex = _customServers.indexWhere(
      (s) => VpnServer.extractPrivateKey(s.config) == key && s.host == host,
    );

    final VpnServer server;
    if (existingIndex >= 0) {
      final prev = _customServers[existingIndex];
      server = prev.copyWith(
        config: clean,
        country: (label != null && label.trim().isNotEmpty) ? label.trim() : prev.country,
        placeholder: false,
      );
    } else {
      server = VpnServer.fromWgConfig(clean, label: label, placeholder: false, custom: true);
    }

    if (existingIndex >= 0) {
      _customServers[existingIndex] = server;
    } else {
      _customServers.insert(0, server);
    }
    _selectedServer = server;
    _persistProfiles();
    _rebuildServers(preserveSelectionId: server.id);
    addLog('Imported custom WireGuard profile: ${server.country}.');
    return true;
  }

  /// UI-friendly import result: 'ok', 'cancelled', or 'invalid'.
  Future<String> pickAndImportFile() async {
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Select WireGuard .conf',
        type: FileType.custom,
        allowedExtensions: ['conf', 'txt'],
      );
      if (file == null) return 'cancelled';
      final bytes = await file.readAsBytes();
      final text = utf8.decode(bytes, allowMalformed: true);
      final baseName = file.name.replaceAll(RegExp(r'\.(conf|txt)$', caseSensitive: false), '');
      final ok = importConfigText(text, label: baseName.isEmpty ? null : baseName);
      return ok ? 'ok' : 'invalid';
    } catch (e) {
      addLog('File import failed: $e');
      return 'invalid';
    }
  }

  /// Adds every valid `vless://` link found in [text] (one per line).
  ///
  /// An existing profile with the same uuid@host:port is replaced instead of
  /// duplicated. Returns how many links were added (0 when none parse).
  int importVlessLinks(String text, {String? label}) {
    final links = <VlessLink>[];
    for (final rawLine in text.split(RegExp(r'[\r\n]+'))) {
      final line = rawLine.trim();
      if (line.isEmpty || !VlessLink.looksLikeVless(line)) continue;
      final link = VlessLink.tryParse(line);
      if (link != null) links.add(link);
    }
    if (links.isEmpty) return 0;

    VpnServer? firstAdded;
    for (final link in links) {
      final existingIndex = _customServers.indexWhere((s) => _matchesVlessEndpoint(s, link));
      final server = VpnServer.fromVlessLink(
        link,
        label: links.length == 1 ? label : null,
        overrideId: existingIndex >= 0 ? _customServers[existingIndex].id : null,
      );
      if (existingIndex >= 0) {
        final prev = _customServers[existingIndex];
        final renamed = (label != null && label.trim().isNotEmpty && links.length == 1)
            ? server
            : server.copyWith(country: prev.country, countryKm: prev.countryKm);
        _customServers[existingIndex] = renamed;
        firstAdded ??= renamed;
      } else {
        _customServers.insert(0, server);
        firstAdded ??= server;
      }
    }
    _selectedServer = firstAdded;
    _persistProfiles();
    _rebuildServers(preserveSelectionId: firstAdded?.id);
    addLog('Imported ${links.length} VLESS link(s): ${links.map((l) => l.displayName).join(', ')}.');
    return links.length;
  }

  bool _matchesVlessEndpoint(VpnServer server, VlessLink link) {
    if (!server.isVless) return false;
    final existing = VlessLink.tryParse(server.config);
    return existing != null &&
        existing.uuid == link.uuid &&
        existing.host == link.host &&
        existing.port == link.port;
  }

  bool updateServerConfig(VpnServer server, String configText, {String? newLabel}) {
    final clean = configText.trim();
    final protocol = VpnServer.detectProtocol(clean);
    final valid = protocol == VpnProtocol.vless ? VpnServer.isValidVless(clean) : VpnServer.isValidWgQuick(clean);
    if (!valid) return false;

    if (server.custom) {
      final idx = _customServers.indexWhere((s) => s.id == server.id);
      if (idx >= 0) {
        var updated = server.copyWith(
          config: clean,
          protocol: protocol,
          placeholder: false,
          country: (newLabel != null && newLabel.trim().isNotEmpty) ? newLabel.trim() : server.country,
        );
        if (protocol == VpnProtocol.vless) {
          final link = VlessLink.tryParse(clean);
          if (link != null) {
            updated = updated.copyWith(
              city: '${link.host}:${link.port}',
              flag: link.flag,
              countryCode: link.regionCode,
            );
          }
        }
        _customServers[idx] = updated;
        if (_selectedServer?.id == server.id) _selectedServer = updated;
      }
    } else {
      _overrides[server.id] = clean;
      final idx = _servers.indexWhere((s) => s.id == server.id);
      if (idx >= 0) {
        final updated = _servers[idx].copyWith(
          config: clean,
          protocol: protocol,
          placeholder: false,
          country: (newLabel != null && newLabel.trim().isNotEmpty) ? newLabel.trim() : _servers[idx].country,
        );
        _servers[idx] = updated;
        if (_selectedServer?.id == server.id) _selectedServer = updated;
      }
    }
    _persistProfiles();
    addLog('Updated config for ${server.country}.');
    _notify();
    return true;
  }

  Future<void> deleteCustomServer(String id) async {
    _customServers.removeWhere((s) => s.id == id);
    await _persistProfiles();
    await _rebuildServers();
    if (_selectedServer?.id == id && _servers.isNotEmpty) {
      _selectedServer = _servers.first;
    }
    addLog('Deleted custom profile $id.');
    _notify();
  }

  Future<void> _persistProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(StorageService.keyCustomServers, jsonEncode(_customServers.map((s) => s.toJson()).toList()));
    await prefs.setString(StorageService.keyServerOverrides, jsonEncode(_overrides));
  }

  Future<bool> refreshOnlineServers({String? overrideUrl, bool notifyOnSuccess = true}) async {
    final url = (overrideUrl ?? getServersUrl()).trim();
    if (url.isEmpty) return false;
    try {
      final fetched = await repository.loadRemote(url);
      if (fetched.isEmpty) return false;
      _remoteServers = fetched;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('pref_remote_servers_cache', jsonEncode(fetched.map((s) => s.toJson()).toList()));
      await _rebuildServers(preserveSelectionId: _selectedServer?.id);
      addLog('Loaded ${fetched.length} servers from remote URL.');
      if (notifyOnSuccess) _notice = 'servers_refreshed';
      _notify();
      return true;
    } catch (e) {
      addLog('Remote server fetch failed: $e');
      if (notifyOnSuccess) _notice = 'servers_refresh_failed';
      _notify();
      return false;
    }
  }

  void clearNoticeOnly() {
    _notice = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
