import '../api/api_client.dart';
import '../models/inventory_item.dart';
import '../models/stock_movement.dart';

class InventoryRepository {
  InventoryRepository({ApiClient? api}) : _api = api ?? ApiClient.shared;

  final ApiClient _api;

  Future<List<InventoryItem>> fetchInventoryItems() async {
    final rows = await _api.getList('/inventory');
    final items = rows.map(InventoryItem.fromVariantMap).toList()
      ..sort((a, b) {
        final byProduct = a.productName.compareTo(b.productName);
        return byProduct != 0
            ? byProduct
            : a.variantLabel.compareTo(b.variantLabel);
      });
    return items;
  }

  Future<List<StockMovement>> fetchMovements({
    String? variantId,
    int limit = 100,
  }) async {
    final query = <String, dynamic>{'limit': limit};
    if (variantId != null) query['variantId'] = variantId;
    final rows = await _api.getList('/stock-movements', query: query);
    return rows.map(StockMovement.fromMap).toList();
  }

  Future<void> adjustStock({
    required String variantId,
    required int quantityChange,
    String? notes,
    String movementType = 'adjustment',
  }) async {
    await _api.postJson(
      '/inventory/adjust',
      body: <String, dynamic>{
        'variantId': variantId,
        'quantityChange': quantityChange,
        'notes': notes,
        'movementType': movementType,
      },
    );
  }
}
