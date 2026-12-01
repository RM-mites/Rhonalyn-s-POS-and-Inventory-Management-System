import 'package:postgres/postgres.dart';

import 'config.dart';
import 'identity.dart';
import 'sql_helpers.dart';

class Database {
  Database(this._pool);

  factory Database.fromConfig(ServerConfig config) {
    return Database(
      Pool.withEndpoints(
        [config.dbEndpoint],
        settings: PoolSettings(
          sslMode: config.dbSslMode,
          applicationName: 'rhonalyns_pos_api',
        ),
      ),
    );
  }

  final Pool<dynamic> _pool;

  Future<List<Map<String, dynamic>>> query(
    String sql, [
    Map<String, Object?> parameters = const <String, Object?>{},
  ]) async {
    final result = await _pool.execute(Sql.named(sql), parameters: parameters);
    return result.map((row) => row.toColumnMap()).toList();
  }

  Future<Map<String, dynamic>?> queryOne(
    String sql, [
    Map<String, Object?> parameters = const <String, Object?>{},
  ]) async {
    final rows = await query(sql, parameters);
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> execute(
    String sql, [
    Map<String, Object?> parameters = const <String, Object?>{},
  ]) async {
    final result = await _pool.execute(
      Sql.named(sql),
      parameters: parameters,
      ignoreRows: true,
    );
    return result.affectedRows;
  }

  Future<T> runTx<T>(Future<T> Function(TxSession session) work) {
    return _pool.runTx(work);
  }

  Future<T> forIdentity<T>(
    SessionIdentity identity,
    Future<T> Function(TxSession session) work,
  ) {
    final role = quoteIdentifier(identity.dbRoleName);
    return _pool.runTx((session) async {
      await session.execute(Sql('SET LOCAL ROLE $role'));
      await session.execute(
        Sql.named("select set_config('app.user_id', @id:uuid::text, true)"),
        parameters: <String, Object?>{'id': identity.profileId},
      );
      return work(session);
    });
  }

  Future<int> executeInTx(
    Session session,
    String sql, [
    Map<String, Object?> parameters = const <String, Object?>{},
  ]) async {
    final result = await session.execute(
      Sql.named(sql),
      parameters: parameters,
      ignoreRows: true,
    );
    return result.affectedRows;
  }

  Future<List<Map<String, dynamic>>> queryInTx(
    Session session,
    String sql, [
    Map<String, Object?> parameters = const <String, Object?>{},
  ]) async {
    final result = await session.execute(
      Sql.named(sql),
      parameters: parameters,
    );
    return result.map((row) => row.toColumnMap()).toList();
  }

  Future<Map<String, dynamic>?> queryOneInTx(
    Session session,
    String sql, [
    Map<String, Object?> parameters = const <String, Object?>{},
  ]) async {
    final rows = await queryInTx(session, sql, parameters);
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> ping() async {
    await _pool.execute(Sql('select 1'));
  }
}
