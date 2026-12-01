import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:postgres/postgres.dart';

import 'api_exception.dart';
import 'config.dart';
import 'database.dart';
import 'identity.dart';
import 'sql_helpers.dart';

class AuthTokens {
  const AuthTokens({required this.accessToken, required this.refreshToken});

  final String accessToken;
  final String refreshToken;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'accessToken': accessToken,
    'refreshToken': refreshToken,
  };
}

class AuthResult {
  const AuthResult({required this.tokens, required this.profile});

  final AuthTokens tokens;
  final Map<String, dynamic> profile;

  Map<String, dynamic> toJson() => <String, dynamic>{
    ...tokens.toJson(),
    'profile': profile,
  };
}

class AuthService {
  AuthService(this._db, this._config);

  final Database _db;
  final ServerConfig _config;

  static const Duration accessTtl = Duration(hours: 1);
  static const Duration refreshTtl = Duration(days: 30);

  static String hashToken(String token) {
    return sha256.convert(utf8.encode(token)).toString();
  }

  static String generateToken() {
    final bytes = List<int>.generate(32, (_) => Random.secure().nextInt(256));
    return base64Url.encode(bytes);
  }

  Future<AuthResult> login(String email, String password) async {
    final normalizedEmail = normalizeEmail(email);
    if (password.isEmpty) {
      throw ApiException.unauthorized('Invalid email or password.');
    }

    final row = await _db.queryOne(
      'select * from public.profiles where email = @email:text',
      <String, Object?>{'email': normalizedEmail},
    );
    if (row == null || row['is_active'] != true) {
      throw ApiException.unauthorized('Invalid email or password.');
    }

    final roleName = row['db_role_name'] as String?;
    if (roleName == null || roleName.isEmpty) {
      throw ApiException.unauthorized('Invalid email or password.');
    }

    await _verifyNativePassword(roleName, password);

    final tokens = await _createSession(row['id'] as String);
    return AuthResult(tokens: tokens, profile: profileToJson(row));
  }

  Future<AuthResult> refresh(String refreshToken) async {
    final access = generateToken();
    final refresh = generateToken();
    final now = DateTime.now().toUtc();
    final row = await _db.queryOne(
      '''
      with rotated as (
        update public.auth_sessions s
        set access_token_hash = @accessHash:text,
            refresh_token_hash = @refreshHash:text,
            access_expires_at = @accessExpiry:timestamptz,
            refresh_expires_at = @refreshExpiry:timestamptz
        from public.profiles p
        where s.refresh_token_hash = @hash:text
          and p.id = s.profile_id
          and p.is_active
          and s.revoked_at is null
          and s.refresh_expires_at > now()
        returning s.profile_id
      )
      select p.* from rotated r
      join public.profiles p on p.id = r.profile_id
      ''',
      <String, Object?>{
        'hash': hashToken(refreshToken),
        'accessHash': hashToken(access),
        'refreshHash': hashToken(refresh),
        'accessExpiry': now.add(accessTtl),
        'refreshExpiry': now.add(refreshTtl),
      },
    );
    if (row == null) {
      throw ApiException.unauthorized('Session expired. Please sign in again.');
    }
    return AuthResult(
      tokens: AuthTokens(accessToken: access, refreshToken: refresh),
      profile: profileToJson(row),
    );
  }

  Future<void> logout(String refreshToken) async {
    await _db.execute(
      '''
      update public.auth_sessions
      set revoked_at = now()
      where refresh_token_hash = @hash:text and revoked_at is null
      ''',
      <String, Object?>{'hash': hashToken(refreshToken)},
    );
  }

  Future<SessionIdentity> requireAccess(String authorizationHeader) async {
    final token = _bearerToken(authorizationHeader);
    final hash = hashToken(token);
    final row = await _db.queryOne(
      '''
      select p.id, p.email, p.role, p.db_role_name, p.is_active
      from public.auth_sessions s
      join public.profiles p on p.id = s.profile_id
      where s.access_token_hash = @hash:text
        and s.revoked_at is null
        and s.access_expires_at > now()
      ''',
      <String, Object?>{'hash': hash},
    );
    if (row == null || row['is_active'] != true) {
      throw ApiException.unauthorized('Authentication required.');
    }
    return identityFromRow(row);
  }

  Future<Map<String, dynamic>> getProfile(String profileId) async {
    final row = await _db.queryOne(
      'select * from public.profiles where id = @id:uuid',
      <String, Object?>{'id': requireUuid(profileId, 'profile id')},
    );
    if (row == null) throw ApiException.notFound('Profile not found.');
    return profileToJson(row);
  }

  Future<List<Map<String, dynamic>>> fetchTeam() async {
    final rows = await _db.query('''
      select id, full_name, email, role, is_active, created_at, updated_at
      from public.profiles
      order by full_name
      ''');
    return rows.map(profileToJson).toList();
  }

  Future<Map<String, dynamic>> createStaff({
    required String fullName,
    required String email,
    required String role,
    required String password,
  }) async {
    final normalizedEmail = normalizeEmail(email);
    final validRole = _validateRole(role);
    _validatePassword(password);
    final id = _generateUuid();
    final dbRole = 'pos_user_$id';
    final group = _groupForRole(validRole);

    final existing = await _db.queryOne(
      'select 1 from public.profiles where email = @email:text',
      <String, Object?>{'email': normalizedEmail},
    );
    if (existing != null) {
      throw ApiException.conflict(
        'A staff account with that email already exists.',
      );
    }

    final quotedRole = quoteIdentifier(dbRole);
    await _db.execute(
      'create role $quotedRole with login password ${quoteLiteral(password)}',
    );

    try {
      await _db.execute('grant $group to $quotedRole');
      await _db.execute(
        '''
        insert into public.profiles (id, full_name, email, role, is_active, db_role_name)
        values (@id:uuid, @fullName:text, @email:text, @role:text, true, @dbRole:text)
        ''',
        <String, Object?>{
          'id': id,
          'fullName': fullName.trim(),
          'email': normalizedEmail,
          'role': validRole,
          'dbRole': dbRole,
        },
      );
      await _db.execute('grant $quotedRole to pos_api with admin option');
    } on Object {
      await _db.execute('drop role if exists $quotedRole');
      rethrow;
    }

    final row = await _db.queryOne(
      'select * from public.profiles where id = @id:uuid',
      <String, Object?>{'id': id},
    );
    return profileToJson(row!);
  }

  Future<Map<String, dynamic>> updateStaff({
    required String id,
    required String fullName,
    required String role,
    required bool isActive,
  }) async {
    final profileId = requireUuid(id, 'staff id');
    final validRole = _validateRole(role);
    final row = await _db.queryOne(
      'select * from public.profiles where id = @id:uuid',
      <String, Object?>{'id': profileId},
    );
    if (row == null) throw ApiException.notFound('Staff member not found.');

    await _db.runTx((session) async {
      await _db.executeInTx(
        session,
        '''
        update public.profiles
        set full_name = @fullName:text, role = @role:text, is_active = @isActive:boolean
        where id = @id:uuid
        ''',
        <String, Object?>{
          'id': profileId,
          'fullName': fullName.trim(),
          'role': validRole,
          'isActive': isActive,
        },
      );

      if (row['role'] != validRole) {
        final dbRole = quoteIdentifier(row['db_role_name'] as String);
        await _db.executeInTx(
          session,
          'revoke pos_admin, pos_cashier, pos_inventory from $dbRole',
        );
        await _db.executeInTx(
          session,
          'grant ${_groupForRole(validRole)} to $dbRole',
        );
      }
    });

    final updated = await _db.queryOne(
      'select * from public.profiles where id = @id:uuid',
      <String, Object?>{'id': profileId},
    );
    return profileToJson(updated!);
  }

  Future<void> resetPassword(String id, String password) async {
    _validatePassword(password);
    final row = await _db.queryOne(
      'select db_role_name from public.profiles where id = @id:uuid',
      <String, Object?>{'id': requireUuid(id, 'staff id')},
    );
    if (row == null) throw ApiException.notFound('Staff member not found.');
    final dbRole = quoteIdentifier(row['db_role_name'] as String);
    await _db.execute(
      'alter role $dbRole with password ${quoteLiteral(password)}',
    );
    await _db.execute(
      'update public.auth_sessions set revoked_at = now() where profile_id = @id:uuid and revoked_at is null',
      <String, Object?>{'id': requireUuid(id, 'staff id')},
    );
  }

  Future<void> _verifyNativePassword(String roleName, String password) async {
    final endpoint = Endpoint(
      host: _config.dbHost,
      port: _config.dbPort,
      database: _config.dbName,
      username: roleName,
      password: password,
    );
    Connection? connection;
    try {
      connection = await Connection.open(
        endpoint,
        settings: ConnectionSettings(sslMode: _config.dbSslMode),
      );
      await connection.execute(Sql('select 1'));
    } on Object {
      throw ApiException.unauthorized('Invalid email or password.');
    } finally {
      await connection?.close();
    }
  }

  Future<AuthTokens> _createSession(String profileId) async {
    final access = generateToken();
    final refresh = generateToken();
    final now = DateTime.now().toUtc();
    await _db.execute(
      '''
      insert into public.auth_sessions
        (profile_id, access_token_hash, refresh_token_hash, access_expires_at, refresh_expires_at)
      values (@profileId:uuid, @accessHash:text, @refreshHash:text, @accessExpiry:timestamptz, @refreshExpiry:timestamptz)
      ''',
      <String, Object?>{
        'profileId': profileId,
        'accessHash': hashToken(access),
        'refreshHash': hashToken(refresh),
        'accessExpiry': now.add(accessTtl),
        'refreshExpiry': now.add(refreshTtl),
      },
    );
    return AuthTokens(accessToken: access, refreshToken: refresh);
  }

  String _bearerToken(String header) {
    final match = RegExp(r'^Bearer\s+(.+)$').firstMatch(header.trim());
    if (match == null) {
      throw ApiException.unauthorized('Authentication required.');
    }
    return match.group(1)!.trim();
  }

  static Map<String, dynamic> profileToJson(Map<String, dynamic> row) {
    return <String, dynamic>{
      'id': row['id'],
      'full_name': row['full_name'],
      'email': row['email'],
      'role': row['role'],
      'is_active': row['is_active'],
      'created_at': row['created_at'],
      'updated_at': row['updated_at'],
    };
  }

  static SessionIdentity identityFromRow(Map<String, dynamic> row) {
    return SessionIdentity(
      profileId: row['id'] as String,
      email: row['email'] as String? ?? '',
      role: row['role'] as String,
      dbRoleName: row['db_role_name'] as String,
    );
  }

  static String _validateRole(String value) {
    final role = value.trim();
    if (role != 'admin' && role != 'cashier' && role != 'inventory_manager') {
      throw ApiException.badRequest('Invalid role.');
    }
    return role;
  }

  static String _groupForRole(String role) {
    switch (role) {
      case 'admin':
        return 'pos_admin';
      case 'inventory_manager':
        return 'pos_inventory';
      default:
        return 'pos_cashier';
    }
  }

  static String _generateUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return [
      hex.substring(0, 8),
      hex.substring(8, 12),
      hex.substring(12, 16),
      hex.substring(16, 20),
      hex.substring(20, 32),
    ].join('-');
  }

  static void _validatePassword(String password) {
    if (password.length < 8) {
      throw ApiException.badRequest('Password must be at least 8 characters.');
    }
  }
}
