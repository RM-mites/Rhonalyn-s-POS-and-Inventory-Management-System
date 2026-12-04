import '../core/db/database_service.dart';
import '../core/utils/formatters.dart';
import '../models/inventory.dart';

class InventoryRepository {
  InventoryRepository({DatabaseService? db})
    : _db = db ?? DatabaseService.instance;

  final DatabaseService _db;

  // ---------------------------------------------------------------------------
  // Wood materials
  // ---------------------------------------------------------------------------
  Future<List<WoodMaterial>> listMaterials() async {
    final result = await _db.query(
      'SELECT * FROM wood_materials ORDER BY name',
    );
    return result
        .map((row) => WoodMaterial.fromRow(row.toColumnMap()))
        .toList();
  }

  Future<List<WoodMaterial>> listLowStock() async {
    final result = await _db.query(
      'SELECT * FROM vw_low_stock_materials LIMIT 10',
    );
    return result
        .map((row) => WoodMaterial.fromRow(row.toColumnMap()))
        .toList();
  }

  Future<void> createMaterial({
    required String name,
    String? materialType,
    required String unit,
    required double quantity,
    required double reorderLevel,
    required double unitCost,
    String? supplier,
    String? storageLocation,
    String? notes,
  }) async {
    await _db.execute(
      'INSERT INTO wood_materials '
      '(name, material_type, unit, quantity, reorder_level, unit_cost, supplier, storage_location, notes) '
      'VALUES (@name, @type, @unit, @quantity, @reorder, @cost, @supplier, @location, @notes)',
      params: {
        'name': name.trim(),
        'type': _nullIfBlank(materialType),
        'unit': unit.trim(),
        'quantity': quantity,
        'reorder': reorderLevel,
        'cost': unitCost,
        'supplier': _nullIfBlank(supplier),
        'location': _nullIfBlank(storageLocation),
        'notes': _nullIfBlank(notes),
      },
    );
  }

  Future<void> updateMaterial({
    required int id,
    required String name,
    String? materialType,
    required String unit,
    required double quantity,
    required double reorderLevel,
    required double unitCost,
    String? supplier,
    String? storageLocation,
    String? notes,
  }) async {
    await _db.execute(
      'UPDATE wood_materials SET '
      'name = @name, material_type = @type, unit = @unit, quantity = @quantity, '
      'reorder_level = @reorder, unit_cost = @cost, supplier = @supplier, '
      'storage_location = @location, notes = @notes '
      'WHERE material_id = @id',
      params: {
        'id': id,
        'name': name.trim(),
        'type': _nullIfBlank(materialType),
        'unit': unit.trim(),
        'quantity': quantity,
        'reorder': reorderLevel,
        'cost': unitCost,
        'supplier': _nullIfBlank(supplier),
        'location': _nullIfBlank(storageLocation),
        'notes': _nullIfBlank(notes),
      },
    );
  }

  Future<void> deleteMaterial(int id) async {
    await _db.execute(
      'DELETE FROM wood_materials WHERE material_id = @id',
      params: {'id': id},
    );
  }

  // ---------------------------------------------------------------------------
  // Ready-made products
  // ---------------------------------------------------------------------------
  Future<List<Product>> listProducts({bool activeOnly = false}) async {
    final result = await _db.query(
      activeOnly
          ? 'SELECT * FROM products WHERE is_active ORDER BY name'
          : 'SELECT * FROM products ORDER BY name',
    );
    return result.map((row) => Product.fromRow(row.toColumnMap())).toList();
  }

  Future<void> createProduct({
    required String name,
    String? description,
    String? category,
    required double price,
    required int stockQuantity,
    String? imageUrl,
    bool isActive = true,
  }) async {
    await _db.execute(
      'INSERT INTO products '
      '(name, description, category, price, stock_quantity, image_url, is_active) '
      'VALUES (@name, @description, @category, @price, @stock, @image, @active)',
      params: {
        'name': name.trim(),
        'description': _nullIfBlank(description),
        'category': _nullIfBlank(category),
        'price': price,
        'stock': stockQuantity,
        'image': _nullIfBlank(imageUrl),
        'active': isActive,
      },
    );
  }

  Future<void> updateProduct({
    required int id,
    required String name,
    String? description,
    String? category,
    required double price,
    required int stockQuantity,
    String? imageUrl,
    required bool isActive,
  }) async {
    await _db.execute(
      'UPDATE products SET name = @name, description = @description, '
      'category = @category, price = @price, stock_quantity = @stock, '
      'image_url = @image, is_active = @active WHERE product_id = @id',
      params: {
        'id': id,
        'name': name.trim(),
        'description': _nullIfBlank(description),
        'category': _nullIfBlank(category),
        'price': price,
        'stock': stockQuantity,
        'image': _nullIfBlank(imageUrl),
        'active': isActive,
      },
    );
  }

  Future<void> deleteProduct(int id) async {
    await _db.execute(
      'DELETE FROM products WHERE product_id = @id',
      params: {'id': id},
    );
  }

  // ---------------------------------------------------------------------------
  // Workshop tools and equipment (internal)
  // ---------------------------------------------------------------------------
  Future<List<ToolEquipment>> listTools() async {
    final result = await _db.query(
      'SELECT tool_id, name, category, quantity, '
      'tool_condition::text AS tool_condition, status, purchase_date, '
      'last_maintenance, notes FROM tools_equipment ORDER BY name',
    );
    return result
        .map((row) => ToolEquipment.fromRow(row.toColumnMap()))
        .toList();
  }

  Future<void> createTool({
    required String name,
    String? category,
    required int quantity,
    required ToolCondition condition,
    required ToolStatus status,
    DateTime? purchaseDate,
    DateTime? lastMaintenance,
    String? notes,
  }) async {
    await _db.execute(
      'INSERT INTO tools_equipment '
      '(name, category, quantity, tool_condition, status, purchase_date, last_maintenance, notes) '
      'VALUES (@name, @category, @quantity, @condition::tool_condition, @status, '
      '@purchase::date, @maintenance::date, @notes)',
      params: {
        'name': name.trim(),
        'category': _nullIfBlank(category),
        'quantity': quantity,
        'condition': condition.dbValue,
        'status': status.dbValue,
        'purchase': _dateParam(purchaseDate),
        'maintenance': _dateParam(lastMaintenance),
        'notes': _nullIfBlank(notes),
      },
    );
  }

  Future<void> updateTool({
    required int id,
    required String name,
    String? category,
    required int quantity,
    required ToolCondition condition,
    required ToolStatus status,
    DateTime? purchaseDate,
    DateTime? lastMaintenance,
    String? notes,
  }) async {
    await _db.execute(
      'UPDATE tools_equipment SET name = @name, category = @category, '
      'quantity = @quantity, tool_condition = @condition::tool_condition, '
      'status = @status, purchase_date = @purchase::date, '
      'last_maintenance = @maintenance::date, notes = @notes '
      'WHERE tool_id = @id',
      params: {
        'id': id,
        'name': name.trim(),
        'category': _nullIfBlank(category),
        'quantity': quantity,
        'condition': condition.dbValue,
        'status': status.dbValue,
        'purchase': _dateParam(purchaseDate),
        'maintenance': _dateParam(lastMaintenance),
        'notes': _nullIfBlank(notes),
      },
    );
  }

  Future<void> deleteTool(int id) async {
    await _db.execute(
      'DELETE FROM tools_equipment WHERE tool_id = @id',
      params: {'id': id},
    );
  }

  // ---------------------------------------------------------------------------
  // Counts
  // ---------------------------------------------------------------------------
  Future<Map<String, int>> counts() async {
    final result = await _db.query('''
      SELECT
        (SELECT count(*) FROM wood_materials) AS materials,
        (SELECT count(*) FROM products WHERE is_active) AS products,
        (SELECT count(*) FROM tools_equipment) AS tools,
        (SELECT count(*) FROM wood_materials
          WHERE quantity <= reorder_level) AS low_stock
    ''');
    return result.first
        .toColumnMap()
        .map((key, val) => MapEntry(key, Fmt.toInt(val)));
  }

  static String? _nullIfBlank(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  static String? _dateParam(DateTime? value) =>
      value == null ? null : Fmt.dateInput(value);
}
