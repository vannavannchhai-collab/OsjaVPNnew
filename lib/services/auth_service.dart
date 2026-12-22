import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class AuthUser {
  final String id;
  final String firstName;
  final String username;

  const AuthUser({
    required this.id,
    required this.firstName,
    required this.username,
  });

  String get displayName {
    if (firstName.isNotEmpty && username.isNotEmpty) return '$firstName (@$username)';
    if (firstName.isNotEmpty) return firstName;
    if (username.isNotEmpty) return '@$username';
    return 'Telegram User';
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: (json['id'] ?? '').toString(),
      firstName: (json['first_name'] ?? json['firstName'] ?? '') as String,
      username: (json['username'] ?? '') as String,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'first_name': firstName,
        'username': username,
      };
}

class AuthSession {
  final String token;
  final AuthUser user;

  const AuthSession({required this.token, required this.user});
}

class VerificationStart {
  final String nonce;
  final String pollKey;
  final String verifyUrl;
  final String groupUrl;

  const VerificationStart({
    required this.nonce,
    required this.pollKey,
    required this.verifyUrl,
    required this.groupUrl,
  });
}

enum AuthPollStatus { pending, notMember, ok, expired }

class PollResult {
  final AuthPollStatus status;
  final AuthSession? session;
  final AuthUser? user;

  const PollResult({required this.status, this.session, this.user});

  bool get isOk => status == AuthPollStatus.ok && session != null;
}

class AuthApiException implements Exception {
  final String code;
  final String message;
  const AuthApiException(this.code, this.message);

  @override
  String toString() => '$code: $message';
}

class AuthService {
  final http.Client _client;
  final Duration timeout;

  AuthService({http.Client? client, this.timeout = const Duration(seconds: 10)})
      : _client = client ?? http.Client();

  String _normalizeBase(String base) {
    var b = base.trim();
    while (b.endsWith('/')) {
      b = b.substring(0, b.length - 1);
    }
    return b;
  }

  Future<VerificationStart> startVerification(String baseUrl) async {
    final base = _normalizeBase(baseUrl);
    if (base.isEmpty) {
      throw const AuthApiException('NO_BACKEND', 'Backend URL is empty');
    }
    final resp = await _client
        .post(
          Uri.parse('$base/api/auth/start'),
          headers: {'Content-Type': 'application/json'},
          body: '{}',
        )
        .timeout(timeout);
    final data = _decode(resp);
    if (resp.statusCode != 200 || data['ok'] != true) {
      throw AuthApiException('START_FAILED', (data['error'] ?? 'Unable to start verification').toString());
    }
    return VerificationStart(
      nonce: data['nonce'] as String,
      pollKey: data['pollKey'] as String,
      verifyUrl: data['verifyUrl'] as String,
      groupUrl: (data['groupUrl'] as String?) ?? '',
    );
  }

  Future<PollResult> poll({
    required String baseUrl,
    required String nonce,
    required String pollKey,
    bool live = false,
  }) async {
    final base = _normalizeBase(baseUrl);
    final uri = Uri.parse(
      '$base/api/auth/poll?nonce=${Uri.encodeQueryComponent(nonce)}&key=${Uri.encodeQueryComponent(pollKey)}${live ? '&live=1' : ''}',
    );
    final resp = await _client.get(uri).timeout(timeout);
    return _parsePoll(resp);
  }

  Future<PollResult> checkNow({
    required String baseUrl,
    required String nonce,
    required String pollKey,
  }) async {
    final base = _normalizeBase(baseUrl);
    final resp = await _client
        .post(
          Uri.parse('$base/api/auth/check-now'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'nonce': nonce, 'key': pollKey}),
        )
        .timeout(timeout);
    return _parsePoll(resp);
  }

  Future<AuthSession?> verifyToken(String baseUrl, String token) async {
    final base = _normalizeBase(baseUrl);
    final resp = await _client
        .post(
          Uri.parse('$base/api/auth/verify'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'token': token}),
        )
        .timeout(timeout);

    if (resp.statusCode == 403 || resp.statusCode == 401) {
      return null;
    }
    final data = _decode(resp);
    if (resp.statusCode == 200 && data['ok'] == true && data['token'] != null) {
      return AuthSession(
        token: data['token'] as String,
        user: AuthUser.fromJson((data['user'] as Map?)?.cast<String, dynamic>() ?? {}),
      );
    }
    return null;
  }

  PollResult _parsePoll(http.Response resp) {
    final data = _decode(resp);
    if (resp.statusCode == 404 || data['status'] == 'expired') {
      return const PollResult(status: AuthPollStatus.expired);
    }
    if (resp.statusCode != 200 || data['ok'] != true) {
      throw AuthApiException('POLL_FAILED', (data['error'] ?? 'Poll failed').toString());
    }
    final statusStr = (data['status'] ?? 'pending') as String;
    final user = data['user'] != null
        ? AuthUser.fromJson((data['user'] as Map).cast<String, dynamic>())
        : null;

    switch (statusStr) {
      case 'ok':
        final sessionToken = data['token'] as String?;
        if (sessionToken != null) {
          return PollResult(
            status: AuthPollStatus.ok,
            session: AuthSession(token: sessionToken, user: user ?? const AuthUser(id: '', firstName: '', username: '')),
            user: user,
          );
        }
        return PollResult(status: AuthPollStatus.pending, user: user);
      case 'not_member':
        return PollResult(status: AuthPollStatus.notMember, user: user);
      default:
        return PollResult(status: AuthPollStatus.pending, user: user);
    }
  }

  Map<String, dynamic> _decode(http.Response resp) {
    try {
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
      return <String, dynamic>{};
    } catch (_) {
      throw AuthApiException('BAD_RESPONSE', 'Invalid response from backend (HTTP ${resp.statusCode})');
    }
  }

  void dispose() => _client.close();
}
