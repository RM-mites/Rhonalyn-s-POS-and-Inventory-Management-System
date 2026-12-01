import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../data/models/profile.dart';
import '../api/api_client.dart';
import '../api/auth_tokens.dart';

enum AuthEvent { signedIn, signedOut }

class AuthRepository {
  AuthRepository({ApiClient? api, FlutterSecureStorage? storage})
    : _api = api ?? ApiClient.shared,
      _storage = storage ?? const FlutterSecureStorage() {
    _api.refreshTokens = _refreshTokens;
    _api.onUnauthorized = _handleUnauthorized;
  }

  static const String _refreshTokenKey = 'refresh_token';

  final ApiClient _api;
  final FlutterSecureStorage _storage;
  final StreamController<AuthEvent> _events =
      StreamController<AuthEvent>.broadcast();

  Profile? _profile;
  String? _refreshToken;

  Stream<AuthEvent> get authStateChanges => _events.stream;
  Profile? get currentProfile => _profile;
  String? get currentUserId => _profile?.id;

  Future<Profile?> restoreSession() async {
    final stored = await _readRefreshToken();
    if (stored == null || stored.isEmpty) {
      await _clearLocal();
      _events.add(AuthEvent.signedOut);
      return null;
    }

    try {
      final json = await _api.postJson(
        '/auth/refresh',
        body: <String, dynamic>{'refreshToken': stored},
        authenticated: false,
      );
      await _applyAuth(json);
      return _profile;
    } on Object {
      await _clearLocal();
      _events.add(AuthEvent.signedOut);
      return null;
    }
  }

  Future<Profile> signIn(String email, String password) async {
    final json = await _api.postJson(
      '/auth/login',
      body: <String, dynamic>{'email': email, 'password': password},
      authenticated: false,
    );
    await _applyAuth(json);
    return _profile!;
  }

  Future<void> signOut() async {
    final token = _refreshToken ?? await _readRefreshToken();
    try {
      if (token != null && token.isNotEmpty) {
        await _api.postJson(
          '/auth/logout',
          body: <String, dynamic>{'refreshToken': token},
          authenticated: false,
        );
      }
    } finally {
      await _clearLocal();
      _events.add(AuthEvent.signedOut);
    }
  }

  Future<Profile?> fetchProfile() async {
    final json = await _api.getJson('/auth/me');
    final map = json['profile'] is Map
        ? Map<String, dynamic>.from(json['profile'] as Map)
        : json;
    _profile = Profile.fromMap(map);
    return _profile;
  }

  Future<void> dispose() async {
    await _events.close();
  }

  Future<AuthTokens?> _refreshTokens() async {
    final token = _refreshToken ?? await _readRefreshToken();
    if (token == null || token.isEmpty) return null;
    final json = await _api.postJson(
      '/auth/refresh',
      body: <String, dynamic>{'refreshToken': token},
      authenticated: false,
    );
    await _applyAuth(json, emit: false);
    return AuthTokens.fromJson(Map<String, dynamic>.from(json));
  }

  Future<void> _handleUnauthorized() async {
    await _clearLocal();
    _events.add(AuthEvent.signedOut);
  }

  Future<void> _applyAuth(Map<String, dynamic> json, {bool emit = true}) async {
    final tokens = AuthTokens.fromJson(Map<String, dynamic>.from(json));
    await _storage.write(key: _refreshTokenKey, value: tokens.refreshToken);
    _refreshToken = tokens.refreshToken;
    _api.accessToken = tokens.accessToken;
    final profileMap = json['profile'];
    if (profileMap is Map) {
      _profile = Profile.fromMap(Map<String, dynamic>.from(profileMap));
    }
    if (emit) _events.add(AuthEvent.signedIn);
  }

  Future<String?> _readRefreshToken() async {
    _refreshToken ??= await _storage.read(key: _refreshTokenKey);
    return _refreshToken;
  }

  Future<void> _clearLocal() async {
    _profile = null;
    _refreshToken = null;
    _api.accessToken = null;
    await _storage.delete(key: _refreshTokenKey);
  }
}
