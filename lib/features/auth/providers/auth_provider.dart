import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/models/profile.dart';
import '../../../data/repositories/auth_repository.dart';

enum AuthStatus { loading, signedOut, signedIn, error }

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? repository})
    : _repository = repository ?? AuthRepository() {
    _init();
  }

  final AuthRepository _repository;
  StreamSubscription<AuthEvent>? _authSub;

  AuthStatus _status = AuthStatus.loading;
  Profile? _profile;
  String? _errorMessage;
  bool _isWorking = false;

  AuthStatus get status => _status;
  Profile? get profile => _profile;
  String? get errorMessage => _errorMessage;
  bool get isWorking => _isWorking;
  bool get isSignedIn => _status == AuthStatus.signedIn && _profile != null;

  Future<void> _init() async {
    _authSub = _repository.authStateChanges.listen((event) {
      if (event == AuthEvent.signedOut) {
        _profile = null;
        _errorMessage = null;
        _status = AuthStatus.signedOut;
        notifyListeners();
      }
    });
    await _restore();
  }

  Future<void> _restore() async {
    _status = AuthStatus.loading;
    notifyListeners();
    try {
      final profile = await _repository.restoreSession();
      await _applyProfile(profile);
    } on Object catch (error) {
      _setError(_friendlyMessage(error));
    }
  }

  Future<void> _applyProfile(Profile? profile) async {
    if (profile == null) {
      _profile = null;
      _errorMessage = null;
      _status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    if (!profile.isActive) {
      await _repository.signOut();
      _profile = null;
      _status = AuthStatus.error;
      _errorMessage = 'This account is inactive. Contact an administrator.';
      notifyListeners();
      return;
    }
    _profile = profile;
    _errorMessage = null;
    _status = AuthStatus.signedIn;
    notifyListeners();
  }

  Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    _isWorking = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final profile = await _repository.signIn(email.trim(), password);
      await _applyProfile(profile);
      if (_status == AuthStatus.error) return _errorMessage;
      return null;
    } on Object catch (error) {
      final message = _friendlyMessage(error);
      _errorMessage = message;
      _status = AuthStatus.signedOut;
      notifyListeners();
      return message;
    } finally {
      _isWorking = false;
      notifyListeners();
    }
  }

  Future<void> refreshProfile() async {
    try {
      await _applyProfile(await _repository.fetchProfile());
    } on Object catch (error) {
      _setError(_friendlyMessage(error));
    }
  }

  Future<void> signOut() async {
    _isWorking = true;
    notifyListeners();
    try {
      await _repository.signOut();
    } finally {
      _profile = null;
      _status = AuthStatus.signedOut;
      _errorMessage = null;
      _isWorking = false;
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    if (_status == AuthStatus.error && _profile == null) {
      _status = AuthStatus.signedOut;
    }
    notifyListeners();
  }

  void _setError(String message) {
    _errorMessage = message;
    _status = AuthStatus.error;
    notifyListeners();
  }

  String _friendlyMessage(Object error) {
    final text = error.toString();
    final lower = text.toLowerCase();
    if (lower.contains('invalid email or password')) {
      return 'Incorrect email or password.';
    }
    if (lower.contains('session expired')) {
      return 'Your session expired. Please sign in again.';
    }
    if (lower.contains('failed host lookup') ||
        lower.contains('socketexception') ||
        lower.contains('clientexception')) {
      return 'Could not reach the API. Check your internet connection and .env settings.';
    }
    return 'Something went wrong. $text';
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
