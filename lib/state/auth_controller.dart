import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/auth_service.dart';
import '../services/sound_service.dart';
import '../services/storage_service.dart';

enum AuthStage { checking, unauthenticated, needsMembership, unlocked }

typedef ExternalUrlOpener = Future<bool> Function(Uri uri);

class AuthController extends ChangeNotifier {
  final AuthService authService;
  final StorageService storage;
  final SoundService sound;
  final String Function() getBaseUrl;
  final String Function() getGroupUrl;
  final ExternalUrlOpener _openExternal;

  AuthController({
    required this.authService,
    required this.storage,
    required this.sound,
    required this.getBaseUrl,
    required this.getGroupUrl,
    ExternalUrlOpener? openExternal,
  }) : _openExternal = openExternal ?? _defaultOpenExternal;

  static Future<bool> _defaultOpenExternal(Uri uri) {
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  AuthStage _stage = AuthStage.checking;
  AuthStage get stage => _stage;

  AuthUser? _user;
  AuthUser? get user => _user;

  String? _errorText;
  String? get errorText => _errorText;

  String? _infoHint;
  String? get infoHint => _infoHint;

  bool _lastAttemptNotMember = false;
  bool get lastAttemptNotMember => _lastAttemptNotMember;

  bool _busy = false;
  bool get busy => _busy;

  bool _botLaunched = false;
  bool get botLaunched => _botLaunched;

  String? _groupUrlFromBackend;
  String get effectiveGroupUrl =>
      (_groupUrlFromBackend != null && _groupUrlFromBackend!.trim().isNotEmpty)
          ? _groupUrlFromBackend!.trim()
          : getGroupUrl();

  VerificationStart? _start;
  Timer? _pollTimer;
  bool _pollInFlight = false;
  int _pollCounter = 0;
  DateTime _lastTokenVerify = DateTime.fromMillisecondsSinceEpoch(0);
  bool _unlockedOnceSoundPlayed = false;
  bool _disposed = false;

  bool get isConfigured => getBaseUrl().trim().isNotEmpty;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    _stage = AuthStage.checking;
    _errorText = null;
    _infoHint = null;
    _safeNotify();

    if (!isConfigured) {
      _stage = AuthStage.unauthenticated;
      _safeNotify();
      return;
    }

    final token = await storage.readToken();
    if (token != null && token.isNotEmpty) {
      try {
        final session = await authService.verifyToken(getBaseUrl(), token);
        _lastTokenVerify = DateTime.now();
        if (session != null) {
          try {
            await storage.writeToken(session.token);
          } catch (e) {
            debugPrint('Storage write failed: $e');
          }
          _user = session.user;
          _enterUnlocked(playSound: true);
          return;
        }
        // Server explicitly rejected token: remove and force verification.
        await storage.writeToken(null);
      } catch (_) {
        // Network error while checking cached session: do not wipe token permanently.
        // Keep gate locked, but offer retry or fresh bot verification.
        _stage = AuthStage.unauthenticated;
        _errorText = 'NETWORK';
        _safeNotify();
        unawaited(_prepareNonce(silent: true));
        return;
      }
    }

    _stage = AuthStage.unauthenticated;
    _safeNotify();
    unawaited(_prepareNonce(silent: true));
  }

  Future<void> _prepareNonce({bool silent = false}) async {
    if (!isConfigured) return;
    if (!silent) {
      _busy = true;
      _safeNotify();
    }
    try {
      final start = await authService.startVerification(getBaseUrl());
      if (_disposed) return;
      _start = start;
      _groupUrlFromBackend = start.groupUrl;
      if (_stage != AuthStage.unlocked) {
        _stage = AuthStage.unauthenticated;
      }
      _errorText = null;
      _startPolling();
    } catch (_) {
      if (!silent) _errorText = 'NETWORK';
    } finally {
      if (!silent) _busy = false;
      _safeNotify();
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollCounter = 0;
    _pollTimer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
      _pollTick(live: _pollCounter % 4 == 3);
      _pollCounter++;
    });
  }

  Future<void> _pollTick({bool live = false}) async {
    final start = _start;
    if (start == null || _pollInFlight || _stage == AuthStage.unlocked) return;
    _pollInFlight = true;
    try {
      final result = await authService.poll(
        baseUrl: getBaseUrl(),
        nonce: start.nonce,
        pollKey: start.pollKey,
        live: live,
      );
      await _handlePollResult(result);
    } catch (_) {
      // Silent on transient poll errors; next tick retries.
    } finally {
      _pollInFlight = false;
    }
  }

  Future<void> _handlePollResult(PollResult result) async {
    switch (result.status) {
      case AuthPollStatus.ok:
        if (result.session != null) {
          try {
            await storage.writeToken(result.session!.token);
          } catch (e) {
            debugPrint('Storage write failed: $e');
          }
          _user = result.session!.user;
          _lastTokenVerify = DateTime.now();
          _enterUnlocked(playSound: true);
        }
        break;
      case AuthPollStatus.notMember:
        _lastAttemptNotMember = true;
        if (_stage != AuthStage.unlocked) {
          // Surface needsMembership state so the screen explains joining the group.
          _stage = AuthStage.needsMembership;
        }
        _infoHint = null;
        _safeNotify();
        break;
      case AuthPollStatus.pending:
        if (result.user != null) {
          _infoHint = 'bot_started_no_group';
        }
        _safeNotify();
        break;
      case AuthPollStatus.expired:
        _pollTimer?.cancel();
        _start = null;
        _botLaunched = false;
        _infoHint = 'nonce_expired';
        _safeNotify();
        break;
    }
  }

  void _enterUnlocked({required bool playSound}) {
    _stage = AuthStage.unlocked;
    _errorText = null;
    _infoHint = null;
    _lastAttemptNotMember = false;
    _pollTimer?.cancel();
    _pollTimer = null;
    if (playSound && !_unlockedOnceSoundPlayed) {
      _unlockedOnceSoundPlayed = true;
      unawaited(sound.playLogin());
    }
    _safeNotify();
  }

  Future<void> openGroup() async {
    final uri = Uri.tryParse(effectiveGroupUrl);
    if (uri == null) return;
    try {
      final ok = await _openExternal(uri);
      if (!ok) _errorText = 'LINK';
    } catch (_) {
      _errorText = 'LINK';
    }
    _safeNotify();
  }

  Future<void> openBot() async {
    _infoHint = null;
    if (_start == null) {
      await _prepareNonce(silent: false);
    }
    final start = _start;
    if (start == null) {
      if (!isConfigured) _errorText = 'NO_BACKEND';
      _safeNotify();
      return;
    }
    _busy = true;
    _safeNotify();
    try {
      final ok = await _openExternal(Uri.parse(start.verifyUrl));
      if (ok) {
        _botLaunched = true;
        _errorText = null;
        _startPolling();
      } else {
        _errorText = 'LINK';
      }
    } catch (_) {
      _errorText = 'LINK';
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<void> checkNow() async {
    if (_busy) return;
    if (!isConfigured) {
      _errorText = 'NO_BACKEND';
      _safeNotify();
      return;
    }
    _busy = true;
    _errorText = null;
    _safeNotify();

    try {
      if (_start == null) {
        await _prepareNonce(silent: true);
      }
      final start = _start;
      if (start == null) {
        _errorText = 'NETWORK';
      } else {
        final result = await authService.checkNow(
          baseUrl: getBaseUrl(),
          nonce: start.nonce,
          pollKey: start.pollKey,
        );
        await _handlePollResult(result);
        if (result.status == AuthPollStatus.pending) {
          final shortNonce = start.nonce.length >= 6
              ? start.nonce.substring(0, 6)
              : start.nonce;
          _errorText = 'STATUS: pending (nonce: $shortNonce...)';
        }
        if (result.status == AuthPollStatus.expired) {
          // Nonce expired: obtain a fresh one immediately for the next bot tap.
          await _prepareNonce(silent: true);
        }
      }
    } catch (e) {
      _errorText = e.toString();
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<void> retryInitialCheck() async {
    await init();
  }

  /// Re-checks on app resume:
  /// - If unlocked, re-validates membership (throttled) so leaving the group locks access again.
  /// - If waiting on Telegram, polls immediately so returning from Telegram unlocks fast.
  Future<void> onAppResumed() async {
    if (_stage == AuthStage.unlocked) {
      if (DateTime.now().difference(_lastTokenVerify).inSeconds < 60) return;
      final token = await storage.readToken();
      if (token == null) return;
      try {
        final session = await authService.verifyToken(getBaseUrl(), token);
        _lastTokenVerify = DateTime.now();
        if (session == null) {
          await storage.writeToken(null);
          _pollTimer?.cancel();
          _start = null;
          _botLaunched = false;
          _user = null;
          _stage = AuthStage.unauthenticated;
          _lastAttemptNotMember = true;
          _safeNotify();
          unawaited(_prepareNonce(silent: true));
        } else {
          try {
            await storage.writeToken(session.token);
          } catch (e) {
            debugPrint('Storage write failed: $e');
          }
        }
      } catch (_) {
        // Keep unlocked during temporary connectivity loss.
      }
      return;
    }

    if (_stage == AuthStage.checking) return;
    if (_start != null) {
      await _pollTick(live: true);
    } else if (isConfigured) {
      await _prepareNonce(silent: true);
    }
  }

  Future<void> logout() async {
    _pollTimer?.cancel();
    _pollTimer = null;
    _start = null;
    _botLaunched = false;
    _user = null;
    _errorText = null;
    _infoHint = null;
    _lastAttemptNotMember = false;
    _unlockedOnceSoundPlayed = false;
    await storage.writeToken(null);
    _stage = AuthStage.unauthenticated;
    _safeNotify();
    unawaited(_prepareNonce(silent: true));
  }

  /// Debug-only preview bypass for UI testing without a backend.
  void enterDebugPreview() {
    if (!kDebugMode) return;
    _user = const AuthUser(id: '0', firstName: 'Preview', username: 'debug');
    _enterUnlocked(playSound: true);
  }

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    super.dispose();
  }
}
