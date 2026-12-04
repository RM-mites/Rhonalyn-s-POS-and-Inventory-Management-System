import 'dart:convert';

import 'package:postgres/postgres.dart';

import '../core/db/database_service.dart';
import '../core/utils/formatters.dart';
import '../models/order.dart';

class OrderRepository {
  OrderRepository({DatabaseService? db}) : _db = db ?? DatabaseService.instance;

  final DatabaseService _db;

  static const String _orderSelect = '''
    SELECT o.order_id, o.order_no, o.customer_id, o.status::text AS status,
           o.order_date, o.notes, o.total_amount, o.review_notes, o.reviewed_at,
           u.full_name AS customer_name,
           c.full_name AS created_by_name,
           (SELECT count(*) FROM order_items oi WHERE oi.order_id = o.order_id) AS item_count
    FROM orders o
    JOIN customer_profiles cp ON cp.customer_id = o.customer_id
    JOIN users u ON u.user_id = cp.user_id
    LEFT JOIN users c ON c.user_id = o.created_by
  ''';

  Future<int?> customerIdForUser(int userId) async {
    final result = await _db.query(
      'SELECT customer_id FROM customer_profiles WHERE user_id = @userId',
      params: {'userId': userId},
    );
    if (result.isEmpty) return null;
    return Fmt.toInt(result.first[0]);
  }

  Future<List<Order>> listOrders({
    int? customerId,
    OrderStatus? status,
    int limit = 200,
  }) async {
    final conditions = <String>[];
    final params = <String, Object?>{'limit': limit};

    if (customerId != null) {
      conditions.add('o.customer_id = @customerId');
      params['customerId'] = customerId;
    }
    if (status != null) {
      conditions.add('o.status = @status::order_status');
      params['status'] = status.dbValue;
    }

    final where = conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';
    final result = await _db.query(
      '$_orderSelect $where ORDER BY o.order_date DESC LIMIT @limit::int',
      params: params,
    );
    return result.map((row) => Order.fromRow(row.toColumnMap())).toList();
  }

  Future<Order?> fetchOrder(int orderId) async {
    final result = await _db.query(
      '$_orderSelect WHERE o.order_id = @orderId',
      params: {'orderId': orderId},
    );
    if (result.isEmpty) return null;
    return Order.fromRow(result.first.toColumnMap());
  }

  Future<List<OrderItem>> listItems(int orderId) async {
    final result = await _db.query(
      'SELECT order_item_id, order_id, product_id, item_name, quantity, '
      'unit_price, estimated_price, specifications, special_instructions '
      'FROM order_items WHERE order_id = @orderId ORDER BY order_item_id',
      params: {'orderId': orderId},
    );
    return result
        .map((row) => OrderItem.fromRow(row.toColumnMap()))
        .toList();
  }

  Future<int> createOrder({
    required int customerId,
    int? createdBy,
    String? notes,
    required List<NewOrderItem> items,
  }) async {
    if (items.isEmpty) {
      throw Exception('An order needs at least one item.');
    }

    return _db.transaction((tx) async {
      final inserted = await tx.execute(
        Sql.named(
          'INSERT INTO orders (customer_id, created_by, status, notes) '
          'VALUES (@customerId, @createdBy, @status::order_status, @notes) '
          'RETURNING order_id',
        ),
        parameters: {
          'customerId': customerId,
          'createdBy': createdBy,
          'status': 'pending',
          'notes': _nullIfBlank(notes),
        },
      );
      final orderId = Fmt.toInt(inserted.first[0]);

      for (final item in items) {
        await tx.execute(
          Sql.named(
            'INSERT INTO order_items '
            '(order_id, product_id, item_name, quantity, unit_price, specifications, special_instructions) '
            'VALUES (@orderId, @productId, @name, @quantity, @price, @specs::jsonb, @instructions)',
          ),
          parameters: {
            'orderId': orderId,
            'productId': item.productId,
            'name': item.name.trim(),
            'quantity': item.quantity,
            'price': item.unitPrice,
            'specs': jsonEncode(item.specifications),
            'instructions': _nullIfBlank(item.specialInstructions),
          },
        );
      }

      return orderId;
    });
  }

  Future<void> saveItemPricing(
    int orderId,
    Map<int, double> estimatedPrices,
  ) async {
    await _db.transaction((tx) async {
      for (final entry in estimatedPrices.entries) {
        await tx.execute(
          Sql.named(
            'UPDATE order_items SET estimated_price = @price '
            'WHERE order_item_id = @itemId AND order_id = @orderId',
          ),
          parameters: {
            'price': entry.value,
            'itemId': entry.key,
            'orderId': orderId,
          },
        );
      }
    });
  }

  Future<void> updateStatus({
    required int orderId,
    required OrderStatus status,
    required int reviewerId,
    String? reviewNotes,
  }) async {
    await _db.execute(
      'UPDATE orders SET status = @status::order_status, reviewed_by = @reviewer, '
      'reviewed_at = now(), review_notes = @notes WHERE order_id = @orderId',
      params: {
        'status': status.dbValue,
        'reviewer': reviewerId,
        'notes': _nullIfBlank(reviewNotes),
        'orderId': orderId,
      },
    );
  }

  Future<int> completeSale({
    required int orderId,
    required int cashierId,
    String paymentMethod = 'cash',
    double amountTendered = 0,
    double discount = 0,
    double taxRate = 0,
  }) async {
    final result = await _db.query(
      'SELECT fn_complete_sale(@orderId, @cashierId, '
      '@method::payment_method, @tendered, @discount, @tax) AS sale_id',
      params: {
        'orderId': orderId,
        'cashierId': cashierId,
        'method': paymentMethod,
        'tendered': amountTendered,
        'discount': discount,
        'tax': taxRate,
      },
    );
    return Fmt.toInt(result.first[0]);
  }

  static String? _nullIfBlank(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}
