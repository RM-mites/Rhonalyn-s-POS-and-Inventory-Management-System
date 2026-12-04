import 'dart:convert';

import '../core/utils/formatters.dart';

enum OrderStatus {
  pending,
  underReview,
  approved,
  inProduction,
  ready,
  completed,
  cancelled;

  static OrderStatus fromDb(String? value) => switch (value) {
    'under_review' => OrderStatus.underReview,
    'approved' => OrderStatus.approved,
    'in_production' => OrderStatus.inProduction,
    'ready' => OrderStatus.ready,
    'completed' => OrderStatus.completed,
    'cancelled' => OrderStatus.cancelled,
    _ => OrderStatus.pending,
  };

  String get dbValue => switch (this) {
    OrderStatus.pending => 'pending',
    OrderStatus.underReview => 'under_review',
    OrderStatus.approved => 'approved',
    OrderStatus.inProduction => 'in_production',
    OrderStatus.ready => 'ready',
    OrderStatus.completed => 'completed',
    OrderStatus.cancelled => 'cancelled',
  };

  String get label => switch (this) {
    OrderStatus.pending => 'Pending',
    OrderStatus.underReview => 'Under review',
    OrderStatus.approved => 'Approved',
    OrderStatus.inProduction => 'In production',
    OrderStatus.ready => 'Ready',
    OrderStatus.completed => 'Completed',
    OrderStatus.cancelled => 'Cancelled',
  };

  bool get isOpen =>
      this != OrderStatus.completed && this != OrderStatus.cancelled;
}

class Order {
  const Order({
    required this.id,
    required this.orderNo,
    required this.customerId,
    required this.customerName,
    required this.status,
    required this.orderDate,
    required this.totalAmount,
    required this.itemCount,
    this.createdByName,
    this.notes,
    this.reviewNotes,
    this.reviewedAt,
  });

  final int id;
  final String orderNo;
  final int customerId;
  final String customerName;
  final String? createdByName;
  final OrderStatus status;
  final DateTime orderDate;
  final String? notes;
  final double totalAmount;
  final String? reviewNotes;
  final DateTime? reviewedAt;
  final int itemCount;

  factory Order.fromRow(Map<String, dynamic> row) {
    return Order(
      id: Fmt.toInt(row['order_id']),
      orderNo: row['order_no']?.toString() ?? '',
      customerId: Fmt.toInt(row['customer_id']),
      customerName: row['customer_name']?.toString() ?? '—',
      createdByName: row['created_by_name']?.toString(),
      status: OrderStatus.fromDb(row['status']?.toString()),
      orderDate: Fmt.parseDate(row['order_date']) ?? DateTime.now(),
      notes: row['notes']?.toString(),
      totalAmount: Fmt.toDouble(row['total_amount']),
      reviewNotes: row['review_notes']?.toString(),
      reviewedAt: Fmt.parseDate(row['reviewed_at']),
      itemCount: Fmt.toInt(row['item_count']),
    );
  }
}

class OrderItem {
  const OrderItem({
    required this.id,
    required this.orderId,
    required this.itemName,
    required this.quantity,
    required this.unitPrice,
    required this.specifications,
    this.productId,
    this.estimatedPrice,
    this.specialInstructions,
  });

  final int id;
  final int orderId;
  final int? productId;
  final String itemName;
  final int quantity;
  final double unitPrice;
  final double? estimatedPrice;
  final Map<String, dynamic> specifications;
  final String? specialInstructions;

  double get effectivePrice => estimatedPrice ?? unitPrice;
  double get lineTotal => effectivePrice * quantity;

  factory OrderItem.fromRow(Map<String, dynamic> row) {
    return OrderItem(
      id: Fmt.toInt(row['order_item_id']),
      orderId: Fmt.toInt(row['order_id']),
      productId: row['product_id'] == null ? null : Fmt.toInt(row['product_id']),
      itemName: row['item_name']?.toString() ?? '',
      quantity: Fmt.toInt(row['quantity']),
      unitPrice: Fmt.toDouble(row['unit_price']),
      estimatedPrice: row['estimated_price'] == null
          ? null
          : Fmt.toDouble(row['estimated_price']),
      specifications: _parseSpecifications(row['specifications']),
      specialInstructions: row['special_instructions']?.toString(),
    );
  }

  static Map<String, dynamic> _parseSpecifications(dynamic value) {
    if (value == null) return const {};
    if (value is Map) {
      return value.map((key, val) => MapEntry(key.toString(), val));
    }
    if (value is String && value.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(value);
        if (decoded is Map) {
          return decoded.map((key, val) => MapEntry(key.toString(), val));
        }
      } catch (_) {
        return const {};
      }
    }
    return const {};
  }
}

class NewOrderItem {
  const NewOrderItem({
    required this.name,
    required this.quantity,
    this.productId,
    this.unitPrice = 0,
    this.specifications = const {},
    this.specialInstructions,
  });

  final String name;
  final int quantity;
  final int? productId;
  final double unitPrice;
  final Map<String, String> specifications;
  final String? specialInstructions;
}
