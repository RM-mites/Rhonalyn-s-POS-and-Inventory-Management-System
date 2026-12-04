import '../core/utils/formatters.dart';

enum ToolCondition {
  good,
  needsRepair,
  damaged,
  retired;

  static ToolCondition fromDb(String? value) => switch (value) {
    'needs_repair' => ToolCondition.needsRepair,
    'damaged' => ToolCondition.damaged,
    'retired' => ToolCondition.retired,
    _ => ToolCondition.good,
  };

  String get dbValue => switch (this) {
    ToolCondition.good => 'good',
    ToolCondition.needsRepair => 'needs_repair',
    ToolCondition.damaged => 'damaged',
    ToolCondition.retired => 'retired',
  };

  String get label => switch (this) {
    ToolCondition.good => 'Good',
    ToolCondition.needsRepair => 'Needs repair',
    ToolCondition.damaged => 'Damaged',
    ToolCondition.retired => 'Retired',
  };
}

enum ToolStatus {
  available,
  inUse,
  maintenance,
  retired;

  static ToolStatus fromDb(String? value) => switch (value) {
    'in_use' => ToolStatus.inUse,
    'maintenance' => ToolStatus.maintenance,
    'retired' => ToolStatus.retired,
    _ => ToolStatus.available,
  };

  String get dbValue => switch (this) {
    ToolStatus.available => 'available',
    ToolStatus.inUse => 'in_use',
    ToolStatus.maintenance => 'maintenance',
    ToolStatus.retired => 'retired',
  };

  String get label => switch (this) {
    ToolStatus.available => 'Available',
    ToolStatus.inUse => 'In use',
    ToolStatus.maintenance => 'Maintenance',
    ToolStatus.retired => 'Retired',
  };
}

class WoodMaterial {
  const WoodMaterial({
    required this.id,
    required this.name,
    required this.unit,
    required this.quantity,
    required this.reorderLevel,
    required this.unitCost,
    this.materialType,
    this.supplier,
    this.storageLocation,
    this.notes,
  });

  final int id;
  final String name;
  final String? materialType;
  final String unit;
  final double quantity;
  final double reorderLevel;
  final double unitCost;
  final String? supplier;
  final String? storageLocation;
  final String? notes;

  bool get isLowStock => quantity <= reorderLevel;

  factory WoodMaterial.fromRow(Map<String, dynamic> row) {
    return WoodMaterial(
      id: Fmt.toInt(row['material_id']),
      name: row['name']?.toString() ?? '',
      materialType: row['material_type']?.toString(),
      unit: row['unit']?.toString() ?? 'pc',
      quantity: Fmt.toDouble(row['quantity']),
      reorderLevel: Fmt.toDouble(row['reorder_level']),
      unitCost: Fmt.toDouble(row['unit_cost']),
      supplier: row['supplier']?.toString(),
      storageLocation: row['storage_location']?.toString(),
      notes: row['notes']?.toString(),
    );
  }
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.price,
    required this.stockQuantity,
    required this.isActive,
    this.description,
    this.category,
    this.imageUrl,
  });

  final int id;
  final String name;
  final String? description;
  final String? category;
  final double price;
  final int stockQuantity;
  final String? imageUrl;
  final bool isActive;

  bool get inStock => stockQuantity > 0;

  factory Product.fromRow(Map<String, dynamic> row) {
    return Product(
      id: Fmt.toInt(row['product_id']),
      name: row['name']?.toString() ?? '',
      description: row['description']?.toString(),
      category: row['category']?.toString(),
      price: Fmt.toDouble(row['price']),
      stockQuantity: Fmt.toInt(row['stock_quantity']),
      imageUrl: row['image_url']?.toString(),
      isActive: row['is_active'] == true,
    );
  }
}

class ToolEquipment {
  const ToolEquipment({
    required this.id,
    required this.name,
    required this.quantity,
    required this.condition,
    required this.status,
    this.category,
    this.purchaseDate,
    this.lastMaintenance,
    this.notes,
  });

  final int id;
  final String name;
  final String? category;
  final int quantity;
  final ToolCondition condition;
  final ToolStatus status;
  final DateTime? purchaseDate;
  final DateTime? lastMaintenance;
  final String? notes;

  factory ToolEquipment.fromRow(Map<String, dynamic> row) {
    return ToolEquipment(
      id: Fmt.toInt(row['tool_id']),
      name: row['name']?.toString() ?? '',
      category: row['category']?.toString(),
      quantity: Fmt.toInt(row['quantity']),
      condition: ToolCondition.fromDb(row['tool_condition']?.toString()),
      status: ToolStatus.fromDb(row['status']?.toString()),
      purchaseDate: Fmt.parseDate(row['purchase_date']),
      lastMaintenance: Fmt.parseDate(row['last_maintenance']),
      notes: row['notes']?.toString(),
    );
  }
}
