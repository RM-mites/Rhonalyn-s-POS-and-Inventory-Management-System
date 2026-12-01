import '../api/api_client.dart';
import '../models/category.dart';
import '../models/product.dart';
import '../models/product_variant.dart';

class CatalogRepository {
  CatalogRepository({ApiClient? api}) : _api = api ?? ApiClient.shared;

  final ApiClient _api;

  Future<List<Category>> fetchCategories() async {
    final rows = await _api.getList('/categories');
    return rows.map(Category.fromMap).toList();
  }

  Future<Category> saveCategory({
    String? id,
    required String name,
    String? description,
  }) async {
    final body = <String, dynamic>{
      'name': name.trim(),
      'description': description?.trim(),
    };
    final json = id == null
        ? await _api.postJson('/categories', body: body)
        : await _api.putJson('/categories/$id', body: body);
    return Category.fromMap(json);
  }

  Future<void> deleteCategory(String id) => _api.delete('/categories/$id');

  Future<List<Product>> fetchProducts() async {
    final rows = await _api.getList('/products');
    return rows.map(Product.fromMap).toList();
  }

  Future<String> saveProduct({
    String? id,
    required String name,
    required String sku,
    String? categoryId,
    String? description,
    required double basePrice,
    required bool isMadeToOrder,
    required int lowStockThreshold,
    String? imageUrl,
    required bool isActive,
  }) async {
    final body = <String, dynamic>{
      'name': name.trim(),
      'sku': sku.trim(),
      'category_id': categoryId,
      'description': description,
      'base_price': basePrice,
      'is_made_to_order': isMadeToOrder,
      'low_stock_threshold': lowStockThreshold,
      'image_url': imageUrl,
      'is_active': isActive,
    };
    final json = id == null
        ? await _api.postJson('/products', body: body)
        : await _api.putJson('/products/$id', body: body);
    return json['id'] as String;
  }

  Future<void> deleteProduct(String id) => _api.delete('/products/$id');

  Future<void> saveVariant(String productId, VariantDraft draft) async {
    final body = draft.toMap(productId);
    if (draft.id == null) {
      await _api.postJson('/variants', body: body);
    } else {
      await _api.putJson('/variants/${draft.id}', body: body);
    }
  }

  Future<void> deleteVariant(String id) => _api.delete('/variants/$id');
}
