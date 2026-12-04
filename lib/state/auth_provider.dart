import 'package:flutter/foundation.dart';

import '../models/user.dart';
import '../repositories/auth_repository.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthRepository? repository})
    : _repository = repository ?? AuthRepository();

  final AuthRepository _repository;

  AppUser? _user;
  bool _busy = false;
  String? _error;

  AppUser? get user => _user;
  bool get isAuthenticated => _user != null;
  bool get busy => _busy;
  String? get error => _error;

  Future<bool> login(String username, String password) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      _user = await _repository.login(username, password);
      return true;
    } on AuthException catch (error) {
      _error = error.message;
      return false;
    } catch (error) {
      _error = 'Unable to sign in. $error';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> registerCustomer({
    required String fullName,
    required String username,
    required String password,
    String? email,
    String? phone,
    String? address,
    String? city,
  }) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.registerCustomer(
        fullName: fullName,
        username: username,
        password: password,
        email: email,
        phone: phone,
        address: address,
        city: city,
      );
      return true;
    } on AuthException catch (error) {
      _error = error.message;
      return false;
    } catch (error) {
      _error = 'Registration failed. $error';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  void logout() {
    _user = null;
    _error = null;
    notifyListeners();
  }
}
