import '../api/api_client.dart';
import '../models/cart_item.dart';
import '../models/sale_record.dart';

class SalesRepository {
  SalesRepository({ApiClient? api}) : _api = api ?? ApiClient.shared;

  final ApiClient _api;

  Future<SaleRecord> createSale({
    required List<CartItem> items,
    String? customerId,
    required String paymentMethod,
    required double discount,
    double? amountPaid,
    String? notes,
  }) async {
    final json = await _api.postJson(
      '/sales',
      body: <String, dynamic>{
        'customer_id': customerId,
        'payment_method': paymentMethod,
        'discount': discount,
        'amount_paid': amountPaid,
        'notes': notes,
        'items': items.map((item) => item.toSaleItem()).toList(),
      },
    );
    return SaleRecord.fromMap(json);
  }

  Future<List<SaleRecord>> fetchSales({int limit = 200}) async {
    final rows = await _api.getList(
      '/sales',
      query: <String, dynamic>{'limit': limit},
    );
    return rows.map(SaleRecord.fromMap).toList();
  }

  Future<SaleDetail> fetchSaleDetail(String saleId) async {
    final json = await _api.getJson('/sales/$saleId');
    final items = (json['items'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => SaleLineDetail.fromMap(Map<String, dynamic>.from(e)))
        .toList();
    final jobs = (json['jobs'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => MadeToOrderJobDetail.fromMap(Map<String, dynamic>.from(e)))
        .toList();
    final saleMap = json['sale'];
    if (saleMap is! Map) {
      throw const FormatException('Sale detail response is missing the sale.');
    }
    return SaleDetail(
      sale: SaleRecord.fromMap(Map<String, dynamic>.from(saleMap)),
      items: items,
      jobs: jobs,
    );
  }

  Future<void> voidSale({required String saleId, String? reason}) async {
    await _api.postJson(
      '/sales/$saleId/void',
      body: <String, dynamic>{'reason': reason},
    );
  }
}
