import 'dart:io';

import 'package:postgres/postgres.dart';

class ServerConfig {
  const ServerConfig({
    required this.apiHost,
    required this.apiPort,
    required this.corsOrigin,
    required this.dbHost,
    required this.dbPort,
    required this.dbName,
    required this.dbUser,
    required this.dbPassword,
    required this.dbSslMode,
    required this.tlsCertPath,
    required this.tlsKeyPath,
  });

  factory ServerConfig.fromEnv([Map<String, String>? environment]) {
    final env = environment ?? Platform.environment;
    final missing = <String>[];

    String read(String name, {String? fallback}) {
      final value = env[name]?.trim();
      if (value != null && value.isNotEmpty) return value;
      if (fallback != null && fallback.isNotEmpty) return fallback;
      missing.add(name);
      return '';
    }

    final apiHost = read('API_HOST', fallback: '0.0.0.0');
    final apiPort = _readPort(env, 'API_PORT', fallback: 8080);
    final corsOrigin = read('CORS_ORIGIN', fallback: '*');
    final dbHost = read('DB_HOST', fallback: 'localhost');
    final dbPort = _readPort(env, 'DB_PORT', fallback: 5432);
    final dbName = read('DB_NAME', fallback: 'rhonalyns_pos');
    final dbUser = read('DB_USER', fallback: 'pos_api');
    final dbPassword = read('DB_PASSWORD');
    final dbSslMode = _parseSslMode(
      read('DB_SSL_MODE', fallback: 'verifyFull'),
    );
    final tlsCertPath = env['TLS_CERT_FILE']?.trim();
    final tlsKeyPath = env['TLS_KEY_FILE']?.trim();
    if ((tlsCertPath == null || tlsCertPath.isEmpty) !=
        (tlsKeyPath == null || tlsKeyPath.isEmpty)) {
      throw StateError('TLS_CERT_FILE and TLS_KEY_FILE must be set together.');
    }

    if (missing.isNotEmpty) {
      throw StateError(
        'Missing required environment variables: ${missing.join(', ')}',
      );
    }

    return ServerConfig(
      apiHost: apiHost,
      apiPort: apiPort,
      corsOrigin: corsOrigin,
      dbHost: dbHost,
      dbPort: dbPort,
      dbName: dbName,
      dbUser: dbUser,
      dbPassword: dbPassword,
      dbSslMode: dbSslMode,
      tlsCertPath: tlsCertPath?.isEmpty == true ? null : tlsCertPath,
      tlsKeyPath: tlsKeyPath?.isEmpty == true ? null : tlsKeyPath,
    );
  }

  final String apiHost;
  final int apiPort;
  final String corsOrigin;
  final String dbHost;
  final int dbPort;
  final String dbName;
  final String dbUser;
  final String dbPassword;
  final SslMode dbSslMode;
  final String? tlsCertPath;
  final String? tlsKeyPath;

  Endpoint get dbEndpoint => Endpoint(
    host: dbHost,
    port: dbPort,
    database: dbName,
    username: dbUser,
    password: dbPassword,
  );

  ConnectionSettings get dbSettings => ConnectionSettings(sslMode: dbSslMode);

  @override
  String toString() {
    return 'ServerConfig('
        'apiHost: $apiHost, '
        'apiPort: $apiPort, '
        'corsOrigin: $corsOrigin, '
        'dbHost: $dbHost, '
        'dbPort: $dbPort, '
        'dbName: $dbName, '
        'dbUser: $dbUser, '
        'dbSslMode: $dbSslMode)';
  }

  static int _readPort(
    Map<String, String> env,
    String name, {
    required int fallback,
  }) {
    final raw = env[name]?.trim();
    if (raw == null || raw.isEmpty) return fallback;
    final value = int.tryParse(raw);
    if (value == null || value < 1 || value > 65535) {
      throw StateError('Invalid $name: $raw');
    }
    return value;
  }

  static SslMode _parseSslMode(String raw) {
    final normalized = raw
        .toLowerCase()
        .replaceAll('-', '')
        .replaceAll('_', '');
    switch (normalized) {
      case 'disable':
        return SslMode.disable;
      case 'require':
        return SslMode.require;
      case 'verifyfull':
      case 'verifyca':
        return SslMode.verifyFull;
      default:
        throw StateError('Invalid DB_SSL_MODE: $raw');
    }
  }
}
