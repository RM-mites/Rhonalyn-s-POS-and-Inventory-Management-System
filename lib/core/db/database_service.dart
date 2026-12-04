import 'package:postgres/postgres.dart';

import '../config/db_config.dart';

/// Single access point for the local PostgreSQL database.
///
/// Uses a small connection pool so multiple screens can query concurrently.
class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  Pool<dynamic>? _pool;

  Pool<dynamic> get _db => _pool ??= Pool<dynamic>.withEndpoints(
    [
      Endpoint(
        host: DbConfig.host,
        port: DbConfig.port,
        database: DbConfig.database,
        username: DbConfig.username,
        password: DbConfig.password,
      ),
    ],
    settings: const PoolSettings(
      maxConnectionCount: 4,
      sslMode: SslMode.disable,
      connectTimeout: Duration(seconds: 10),
      queryTimeout: Duration(seconds: 30),
      applicationName: 'rhonalyns_system',
      idleCheckAfter: Duration(seconds: 30),
    ),
  );

  Future<Result> query(
    String sql, {
    Map<String, Object?> params = const {},
  }) {
    return _db.execute(Sql.named(sql), parameters: params);
  }

  Future<Result> execute(
    String sql, {
    Map<String, Object?> params = const {},
  }) {
    return _db.execute(Sql.named(sql), parameters: params);
  }

  Future<T> transaction<T>(Future<T> Function(TxSession session) action) {
    return _db.runTx(action);
  }

  Future<void> testConnection() async {
    await _db.execute('SELECT 1');
  }

  Future<void> dispose() async {
    final pool = _pool;
    _pool = null;
    await pool?.close();
  }
}
