import 'package:postgres/postgres.dart';

import '../core/db/database_service.dart';
import '../core/utils/formatters.dart';

class DashboardRepository {
  DashboardRepository({DatabaseService? db})
    : _db = db ?? DatabaseService.instance;

  final DatabaseService _db;

  Future<Map<String, int>> staffCounts() async {
    final result = await _db.query('''
      SELECT
        (SELECT count(*) FROM users WHERE role = 'customer') AS customers,
        (SELECT count(*) FROM users WHERE role = 'employee') AS employees,
        (SELECT count(*) FROM products WHERE is_active) AS products,
        (SELECT count(*) FROM wood_materials) AS materials,
        (SELECT count(*) FROM wood_materials
          WHERE quantity <= reorder_level) AS low_stock,
        (SELECT count(*) FROM tools_equipment) AS tools,
        (SELECT count(*) FROM orders
          WHERE status IN ('pending', 'under_review')) AS pending_orders,
        (SELECT count(*) FROM orders
          WHERE status = 'in_production') AS in_production,
        (SELECT count(*) FROM orders WHERE status = 'ready') AS ready,
        (SELECT count(*) FROM orders WHERE status = 'approved') AS approved
    ''');
    return _toMap(result);
  }

  Future<Map<String, int>> customerCounts(int customerId) async {
    final result = await _db.query(
      '''
      SELECT
        count(*) AS my_orders,
        count(*) FILTER (WHERE status = 'completed') AS completed,
        count(*) FILTER (WHERE status IN ('pending', 'under_review')) AS pending_orders,
        count(*) FILTER (WHERE status = 'in_production') AS in_production
      FROM orders
      WHERE customer_id = @customerId
      ''',
      params: {'customerId': customerId},
    );
    return _toMap(result);
  }

  Map<String, int> _toMap(Result result) {
    return result.first
        .toColumnMap()
        .map((key, value) => MapEntry(key, Fmt.toInt(value)));
  }
}
