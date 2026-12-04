import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Mirrors the hashing used by [database/06_seed.sql]:
/// `base64(sha256(salt || ':' || password))`.
class PasswordHasher {
  const PasswordHasher._();

  static const int _saltLength = 16;

  static String generateSalt([Random? random]) {
    final rng = random ?? Random.secure();
    final bytes = List<int>.generate(_saltLength, (_) => rng.nextInt(256));
    return base64Encode(bytes);
  }

  static String hash(String salt, String password) {
    final digest = sha256.convert(utf8.encode('$salt:$password'));
    return base64Encode(digest.bytes);
  }

  static bool verify({
    required String salt,
    required String password,
    required String expectedHash,
  }) {
    return hash(salt, password) == expectedHash;
  }
}
