import 'package:postgres/postgres.dart';

import '../core/db/database_service.dart';
import '../core/security/password_hasher.dart';
import '../core/utils/formatters.dart';
import '../models/user.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthRepository {
  AuthRepository({DatabaseService? db}) : _db = db ?? DatabaseService.instance;

  final DatabaseService _db;

  static const String _userColumns =
      'user_id, username, password_hash, password_salt, full_name, email, '
      'phone, role::text AS role, job_title::text AS job_title, is_active';

  Future<AppUser> login(String username, String password) async {
    try {
      final result = await _db.query(
        'SELECT $_userColumns FROM users '
        'WHERE lower(username) = lower(@username)',
        params: {'username': username.trim()},
      );

      if (result.isEmpty) {
        throw const AuthException('Invalid username or password.');
      }

      final row = result.first.toColumnMap();
      if (row['is_active'] != true) {
        throw const AuthException(
          'This account is inactive. Please contact the administrator.',
        );
      }

      final valid = PasswordHasher.verify(
        salt: row['password_salt'].toString(),
        password: password,
        expectedHash: row['password_hash'].toString(),
      );
      if (!valid) {
        throw const AuthException('Invalid username or password.');
      }

      return AppUser.fromRow(row);
    } on AuthException {
      rethrow;
    } on PgException catch (error) {
      throw AuthException(
        'Unable to connect to the database. ${error.message}',
      );
    } catch (error) {
      throw AuthException('Unable to sign in. $error');
    }
  }

  Future<void> registerCustomer({
    required String fullName,
    required String username,
    required String password,
    String? email,
    String? phone,
    String? address,
    String? city,
  }) async {
    final cleanUsername = username.trim();
    final salt = PasswordHasher.generateSalt();
    final passwordHash = PasswordHasher.hash(salt, password);

    try {
      await _db.transaction((tx) async {
        final existing = await tx.execute(
          Sql.named(
            'SELECT 1 FROM users WHERE lower(username) = lower(@username)',
          ),
          parameters: {'username': cleanUsername},
        );
        if (existing.isNotEmpty) {
          throw const AuthException('That username is already taken.');
        }

        final inserted = await tx.execute(
          Sql.named(
            'INSERT INTO users '
            '(username, password_hash, password_salt, full_name, email, phone, role, job_title) '
            'VALUES (@username, @hash, @salt, @fullName, @email, @phone, @role::user_role, NULL) '
            'RETURNING user_id',
          ),
          parameters: {
            'username': cleanUsername,
            'hash': passwordHash,
            'salt': salt,
            'fullName': fullName.trim(),
            'email': _nullIfBlank(email),
            'phone': _nullIfBlank(phone),
            'role': 'customer',
          },
        );

        final userId = Fmt.toInt(inserted.first[0]);
        await tx.execute(
          Sql.named(
            'INSERT INTO customer_profiles (user_id, address, city) '
            'VALUES (@userId, @address, @city)',
          ),
          parameters: {
            'userId': userId,
            'address': _nullIfBlank(address),
            'city': _nullIfBlank(city),
          },
        );
      });
    } on AuthException {
      rethrow;
    } on PgException catch (error) {
      throw AuthException(_friendly(error));
    } catch (error) {
      throw AuthException('Registration failed. $error');
    }
  }

  Future<void> createStaff({
    required String fullName,
    required String username,
    required String password,
    required UserRole role,
    JobTitle? jobTitle,
    String? email,
    String? phone,
  }) async {
    if (role == UserRole.customer) {
      throw const AuthException(
        'Customer accounts must use the registration screen.',
      );
    }
    if (role == UserRole.employee && jobTitle == null) {
      throw const AuthException('Select a job title for the employee.');
    }

    final salt = PasswordHasher.generateSalt();
    final passwordHash = PasswordHasher.hash(salt, password);

    try {
      await _db.execute(
        'INSERT INTO users '
        '(username, password_hash, password_salt, full_name, email, phone, role, job_title) '
        'VALUES (@username, @hash, @salt, @fullName, @email, @phone, '
        '@role::user_role, @jobTitle::job_title)',
        params: {
          'username': username.trim(),
          'hash': passwordHash,
          'salt': salt,
          'fullName': fullName.trim(),
          'email': _nullIfBlank(email),
          'phone': _nullIfBlank(phone),
          'role': role == UserRole.admin ? 'admin' : 'employee',
          'jobTitle': role == UserRole.employee ? jobTitle!.dbValue : null,
        },
      );
    } on PgException catch (error) {
      throw AuthException(_friendly(error));
    } catch (error) {
      throw AuthException('Could not create the account. $error');
    }
  }

  Future<List<AppUser>> listUsers() async {
    final result = await _db.query(
      'SELECT $_userColumns FROM users '
      "ORDER BY CASE role WHEN 'admin' THEN 0 WHEN 'employee' THEN 1 ELSE 2 END, "
      'full_name',
    );
    return result
        .map((row) => AppUser.fromRow(row.toColumnMap()))
        .toList();
  }

  Future<void> setUserActive(int userId, bool active) async {
    await _db.execute(
      'UPDATE users SET is_active = @active WHERE user_id = @userId',
      params: {'active': active, 'userId': userId},
    );
  }

  static String? _nullIfBlank(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  static String _friendly(PgException error) {
    final message = error.message;
    if (message.contains('duplicate key') && message.contains('username')) {
      return 'That username is already taken.';
    }
    if (message.contains('duplicate key') && message.contains('email')) {
      return 'That email is already registered.';
    }
    return message;
  }
}
