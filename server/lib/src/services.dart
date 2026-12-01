import 'package:postgres/postgres.dart';

import 'api_exception.dart';
import 'database.dart';
import 'identity.dart';
import 'sql_helpers.dart';

DateTime? _parseOptionalDate(Object? value) {
  final text = blankToNull(value);
  if (text == null) return null;
  final parsed = DateTime.tryParse(text);
  if (parsed == null) {
    throw ApiException.badRequest('Invalid due date.');
  }
  return parsed;
}

const String _productSelect = '''
select
  p.id,
  p.name,
  p.sku,
  p.category_id,
  case when c.id is null then null else jsonb_build_object(
    'id', c.id, 'name', c.name, 'description', c.description
  ) end as categories,
  p.description,
  p.base_price,
  p.is_made_to_order,
  p.low_stock_threshold,
  p.image_url,
  p.is_active,
  coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', v.id,
      'product_id', v.product_id,
      'sku', v.sku,
      'label', v.label,
      'size', v.size,
      'color', v.color,
      'material', v.material,
      'price', v.price,
      'stock_qty', v.stock_qty,
      'low_stock_threshold', v.low_stock_threshold,
      'track_stock', v.track_stock,
      'is_active', v.is_active
    ) order by v.label)
    from public.product_variants v where v.product_id = p.id
  ), '[]'::jsonb) as product_variants
from public.products p
left join public.categories c on c.id = p.category_id
''';

const String _saleSelect = '''
select
  s.id,
  s.receipt_no,
  s.customer_id,
  s.cashier_id,
  s.subtotal,
  s.discount,
  s.total,
  s.amount_paid,
  s.change_due,
  s.payment_method,
  s.status,
  s.notes,
  s.voided_at,
  s.voided_by,
  s.created_at,
  c.name as customer_name,
  pr.full_name as cashier_name
from public.sales s
left join public.customers c on c.id = s.customer_id
left join public.profiles pr on pr.id = s.cashier_id
''';

class CatalogService {
  CatalogService(this._db);

  final Database _db;

  Future<List<Map<String, dynamic>>> fetchCategories() {
    return _db.query(
      'select id, name, description from public.categories order by name',
    );
  }

  Future<Map<String, dynamic>> saveCategory(Map<String, dynamic> body) async {
    final name = blankToNull(body['name']);
    if (name == null) {
      throw ApiException.badRequest('Category name is required.');
    }
    final description = blankToNull(body['description']);
    final id = blankToNull(body['id']);

    if (id != null) {
      final categoryId = requireUuid(id, 'category id');
      final rows = await _db.query(
        '''
        update public.categories
        set name = @name:text, description = @description:text
        where id = @id:uuid
        returning id, name, description
        ''',
        <String, Object?>{
          'id': categoryId,
          'name': name,
          'description': description,
        },
      );
      if (rows.isEmpty) throw ApiException.notFound('Category not found.');
      return rows.first;
    }

    final rows = await _db.query(
      '''
      insert into public.categories (name, description)
      values (@name:text, @description:text)
      returning id, name, description
      ''',
      <String, Object?>{'name': name, 'description': description},
    );
    return rows.first;
  }

  Future<void> deleteCategory(String id) async {
    final affected = await _db.execute(
      'delete from public.categories where id = @id:uuid',
      <String, Object?>{'id': requireUuid(id, 'category id')},
    );
    if (affected == 0) throw ApiException.notFound('Category not found.');
  }

  Future<List<Map<String, dynamic>>> fetchProducts() {
    return _db.query('$_productSelect order by p.name');
  }

  Future<Map<String, dynamic>> saveProduct(Map<String, dynamic> body) async {
    final name = blankToNull(body['name']);
    final sku = blankToNull(body['sku']);
    if (name == null || sku == null) {
      throw ApiException.badRequest('Product name and SKU are required.');
    }
    final params = <String, Object?>{
      'name': name,
      'sku': sku,
      'categoryId': blankToNull(body['category_id']),
      'description': blankToNull(body['description']),
      'basePrice': asDouble(body['base_price'], 'base price'),
      'isMadeToOrder': asBool(body['is_made_to_order']),
      'lowStockThreshold': asInt(
        body['low_stock_threshold'],
        'low stock threshold',
        fallback: 5,
      ),
      'imageUrl': blankToNull(body['image_url']),
      'isActive': asBool(body['is_active'], fallback: true),
    };
    final id = blankToNull(body['id']);

    if (id != null) {
      params['id'] = requireUuid(id, 'product id');
      final rows = await _db.query('''
        update public.products set
          name = @name:text,
          sku = @sku:text,
          category_id = @categoryId:uuid,
          description = @description:text,
          base_price = @basePrice:numeric,
          is_made_to_order = @isMadeToOrder:boolean,
          low_stock_threshold = @lowStockThreshold:int4,
          image_url = @imageUrl:text,
          is_active = @isActive:boolean
        where id = @id:uuid
        returning id
        ''', params);
      if (rows.isEmpty) throw ApiException.notFound('Product not found.');
      return rows.first;
    }

    final rows = await _db.query('''
      insert into public.products (
        name, sku, category_id, description, base_price, is_made_to_order,
        low_stock_threshold, image_url, is_active
      ) values (
        @name:text, @sku:text, @categoryId:uuid, @description:text, @basePrice:numeric,
        @isMadeToOrder:boolean, @lowStockThreshold:int4, @imageUrl:text, @isActive:boolean
      )
      returning id
      ''', params);
    return rows.first;
  }

  Future<void> deleteProduct(String id) async {
    final affected = await _db.execute(
      'delete from public.products where id = @id:uuid',
      <String, Object?>{'id': requireUuid(id, 'product id')},
    );
    if (affected == 0) throw ApiException.notFound('Product not found.');
  }

  Future<void> saveVariant(Map<String, dynamic> body) async {
    final productId = requireUuid(
      blankToNull(body['product_id']),
      'product id',
    );
    final sku = blankToNull(body['sku']);
    final label = blankToNull(body['label']);
    if (sku == null || label == null) {
      throw ApiException.badRequest('Variant SKU and label are required.');
    }
    final params = <String, Object?>{
      'productId': productId,
      'sku': sku,
      'label': label,
      'size': blankToNull(body['size']),
      'color': blankToNull(body['color']),
      'material': blankToNull(body['material']),
      'price': asDouble(body['price'], 'price'),
      'stockQty': asInt(body['stock_qty'], 'stock quantity'),
      'lowStockThreshold': body['low_stock_threshold'] == null
          ? null
          : asInt(body['low_stock_threshold'], 'low stock threshold'),
      'trackStock': asBool(body['track_stock'], fallback: true),
      'isActive': asBool(body['is_active'], fallback: true),
    };

    final id = blankToNull(body['id']);
    if (id != null) {
      params['id'] = requireUuid(id, 'variant id');
      final affected = await _db.execute('''
        update public.product_variants set
          product_id = @productId:uuid,
          sku = @sku:text,
          label = @label:text,
          size = @size:text,
          color = @color:text,
          material = @material:text,
          price = @price:numeric,
          stock_qty = @stockQty:int4,
          low_stock_threshold = @lowStockThreshold:int4,
          track_stock = @trackStock:boolean,
          is_active = @isActive:boolean
        where id = @id:uuid
        ''', params);
      if (affected == 0) throw ApiException.notFound('Variant not found.');
      return;
    }

    await _db.execute('''
      insert into public.product_variants (
        product_id, sku, label, size, color, material, price, stock_qty,
        low_stock_threshold, track_stock, is_active
      ) values (
        @productId:uuid, @sku:text, @label:text, @size:text, @color:text,
        @material:text, @price:numeric, @stockQty:int4, @lowStockThreshold:int4,
        @trackStock:boolean, @isActive:boolean
      )
      ''', params);
  }

  Future<void> deleteVariant(String id) async {
    final affected = await _db.execute(
      'delete from public.product_variants where id = @id:uuid',
      <String, Object?>{'id': requireUuid(id, 'variant id')},
    );
    if (affected == 0) throw ApiException.notFound('Variant not found.');
  }
}

class CustomersService {
  CustomersService(this._db);

  final Database _db;

  Future<List<Map<String, dynamic>>> fetchCustomers() {
    return _db.query('select * from public.customers order by name');
  }

  Future<Map<String, dynamic>> saveCustomer(
    String? id,
    Map<String, dynamic> body,
  ) async {
    final name = blankToNull(body['name']);
    if (name == null) {
      throw ApiException.badRequest('Customer name is required.');
    }
    final params = <String, Object?>{
      'name': name,
      'phone': blankToNull(body['phone']),
      'email': blankToNull(body['email']),
      'address': blankToNull(body['address']),
      'creditLimit': asDouble(body['credit_limit'], 'credit limit'),
      'notes': blankToNull(body['notes']),
      'isActive': asBool(body['is_active'], fallback: true),
    };

    if (id != null) {
      params['id'] = requireUuid(id, 'customer id');
      final rows = await _db.query('''
        update public.customers set
          name = @name:text,
          phone = @phone:text,
          email = @email:text,
          address = @address:text,
          credit_limit = @creditLimit:numeric,
          notes = @notes:text,
          is_active = @isActive:boolean
        where id = @id:uuid
        returning *
        ''', params);
      if (rows.isEmpty) throw ApiException.notFound('Customer not found.');
      return rows.first;
    }

    final rows = await _db.query('''
      insert into public.customers (
        name, phone, email, address, credit_limit, notes, is_active
      ) values (
        @name:text, @phone:text, @email:text, @address:text,
        @creditLimit:numeric, @notes:text, @isActive:boolean
      )
      returning *
      ''', params);
    return rows.first;
  }

  Future<void> deleteCustomer(String id) async {
    final affected = await _db.execute(
      'delete from public.customers where id = @id:uuid',
      <String, Object?>{'id': requireUuid(id, 'customer id')},
    );
    if (affected == 0) throw ApiException.notFound('Customer not found.');
  }

  Future<List<Map<String, dynamic>>> fetchPayments(String customerId) {
    return _db.query(
      'select * from public.credit_payments where customer_id = @id:uuid order by created_at desc',
      <String, Object?>{'id': requireUuid(customerId, 'customer id')},
    );
  }

  Future<Map<String, dynamic>> recordPayment(
    SessionIdentity identity,
    String customerId,
    Map<String, dynamic> body,
  ) {
    final id = requireUuid(customerId, 'customer id');
    final amount = asDouble(body['amount'], 'amount');
    if (amount <= 0) {
      throw ApiException.badRequest(
        'Payment amount must be greater than zero.',
      );
    }
    final method = blankToNull(body['method']) ?? 'cash';
    if (!const <String>{'cash', 'gcash', 'bank_transfer'}.contains(method)) {
      throw ApiException.badRequest('Invalid payment method.');
    }
    identity.requireCashier();

    return _db.forIdentity(identity, (session) async {
      final updated = await _db.queryInTx(
        session,
        '''
        update public.customers
        set balance = balance - @amount:numeric
        where id = @id:uuid and balance >= @amount:numeric
        returning balance
        ''',
        <String, Object?>{'id': id, 'amount': amount},
      );
      if (updated.isEmpty) {
        final customer = await _db.queryOneInTx(
          session,
          'select balance from public.customers where id = @id:uuid',
          <String, Object?>{'id': id},
        );
        if (customer == null) {
          throw ApiException.notFound('Customer not found.');
        }
        throw ApiException.badRequest(
          'Payment exceeds outstanding balance of ${customer['balance']}.',
        );
      }

      await _db.executeInTx(
        session,
        '''
        insert into public.credit_payments
          (customer_id, amount, method, received_by, notes)
        values (@id:uuid, @amount:numeric, @method:text, @receivedBy:uuid, @notes:text)
        ''',
        <String, Object?>{
          'id': id,
          'amount': amount,
          'method': method,
          'receivedBy': identity.profileId,
          'notes': blankToNull(body['notes']),
        },
      );
      return <String, dynamic>{
        'customerId': id,
        'balance': updated.first['balance'],
      };
    });
  }
}

class InventoryService {
  InventoryService(this._db);

  final Database _db;

  Future<List<Map<String, dynamic>>> fetchInventoryItems() {
    return _db.query('''
      select
        v.id,
        v.product_id,
        v.sku,
        v.label,
        v.stock_qty,
        v.low_stock_threshold,
        v.track_stock,
        v.is_active,
        jsonb_build_object(
          'id', p.id, 'name', p.name, 'low_stock_threshold', p.low_stock_threshold
        ) as products
      from public.product_variants v
      join public.products p on p.id = v.product_id
      order by p.name, v.label
      ''');
  }

  Future<List<Map<String, dynamic>>> fetchMovements({
    String? variantId,
    int limit = 100,
  }) {
    final params = <String, Object?>{'limit': limit};
    var where = '';
    if (variantId != null) {
      params['variantId'] = requireUuid(variantId, 'variant id');
      where = 'where m.variant_id = @variantId:uuid';
    }
    return _db.query('''
      select
        m.id,
        m.variant_id,
        m.movement_type,
        m.quantity_change,
        m.reference_id,
        m.notes,
        m.created_by,
        m.created_at,
        jsonb_build_object(
          'label', v.label,
          'sku', v.sku,
          'products', jsonb_build_object('name', p.name)
        ) as product_variants
      from public.stock_movements m
      join public.product_variants v on v.id = m.variant_id
      join public.products p on p.id = v.product_id
      $where
      order by m.created_at desc
      limit @limit:int4
      ''', params);
  }

  Future<Map<String, dynamic>> adjustStock(
    SessionIdentity identity,
    Map<String, dynamic> body,
  ) {
    identity.requireInventory();
    final variantId = requireUuid(blankToNull(body['variantId']), 'variant id');
    final change = asInt(body['quantityChange'], 'quantity change');
    if (change == 0) {
      throw ApiException.badRequest('Quantity change must be non-zero.');
    }
    final movementType = blankToNull(body['movementType']) ?? 'adjustment';
    if (movementType != 'adjustment' && movementType != 'restock') {
      throw ApiException.badRequest('Invalid movement type.');
    }

    return _db.forIdentity(identity, (session) async {
      final updated = await _db.queryInTx(
        session,
        '''
        update public.product_variants
        set stock_qty = stock_qty + @change:int4
        where id = @id:uuid and stock_qty + @change:int4 >= 0
        returning stock_qty
        ''',
        <String, Object?>{'id': variantId, 'change': change},
      );
      if (updated.isEmpty) {
        final variant = await _db.queryOneInTx(
          session,
          'select stock_qty from public.product_variants where id = @id:uuid',
          <String, Object?>{'id': variantId},
        );
        if (variant == null) throw ApiException.notFound('Variant not found.');
        throw ApiException.badRequest(
          'Stock cannot go below zero. Current stock: ${variant['stock_qty']}',
        );
      }

      await _db.executeInTx(
        session,
        '''
        insert into public.stock_movements
          (variant_id, movement_type, quantity_change, notes, created_by)
        values (@id:uuid, @type:text, @change:int4, @notes:text, @createdBy:uuid)
        ''',
        <String, Object?>{
          'id': variantId,
          'type': movementType,
          'change': change,
          'notes': blankToNull(body['notes']),
          'createdBy': identity.profileId,
        },
      );
      return <String, dynamic>{
        'variantId': variantId,
        'stockQty': updated.first['stock_qty'],
      };
    });
  }
}

class SalesService {
  SalesService(this._db);

  final Database _db;

  Future<Map<String, dynamic>> createSale(
    SessionIdentity identity,
    Map<String, dynamic> body,
  ) {
    identity.requireCashier();
    final rawItems = body['items'];
    if (rawItems is! List || rawItems.isEmpty) {
      throw ApiException.badRequest('A sale must contain at least one item.');
    }
    final items = rawItems
        .map((e) => asMap(e))
        .whereType<Map<String, dynamic>>()
        .toList();
    if (items.isEmpty) {
      throw ApiException.badRequest('A sale must contain at least one item.');
    }

    final method = blankToNull(body['payment_method']) ?? 'cash';
    if (!const <String>{
      'cash',
      'gcash',
      'bank_transfer',
      'credit',
    }.contains(method)) {
      throw ApiException.badRequest('Invalid payment method.');
    }
    final customerId = blankToNull(body['customer_id']);
    if (method == 'credit' && customerId == null) {
      throw ApiException.badRequest('Credit sales require a customer.');
    }
    final parsedCustomerId = customerId == null
        ? null
        : requireUuid(customerId, 'customer id');
    final discount = asDouble(body['discount'], 'discount');
    if (discount < 0) {
      throw ApiException.badRequest('Discount cannot be negative.');
    }

    var subtotal = 0.0;
    final parsedItems = <_SaleItem>[];
    for (final item in items) {
      final qty = asInt(item['quantity'], 'quantity');
      final price = asDouble(item['unit_price'], 'unit price');
      if (qty <= 0) {
        throw ApiException.badRequest(
          'Item quantity must be greater than zero.',
        );
      }
      if (price < 0) {
        throw ApiException.badRequest('Item price cannot be negative.');
      }
      subtotal += qty * price;
      parsedItems.add(
        _SaleItem(
          productId: blankToNull(item['product_id']),
          variantId: blankToNull(item['variant_id']),
          description: blankToNull(item['description']) ?? 'Item',
          quantity: qty,
          unitPrice: price,
          isCustom: asBool(item['is_custom']),
          trackStock: asBool(item['track_stock'], fallback: true),
          customSpecs: asMap(item['custom_specs']),
          notes: blankToNull(item['notes']),
          madeToOrder: asMap(item['made_to_order']),
        ),
      );
    }

    final total = (subtotal - discount) > 0 ? subtotal - discount : 0.0;
    final paid = method == 'credit'
        ? 0.0
        : (body['amount_paid'] == null
              ? total
              : asDouble(body['amount_paid'], 'amount paid'));
    if (method != 'credit' && paid < total) {
      throw ApiException.badRequest('Amount paid is less than the total.');
    }
    final change = method == 'credit' ? 0.0 : paid - total;

    return _db.forIdentity(identity, (session) async {
      final receiptRow = await _db.queryOneInTx(
        session,
        "select 'RCPT-' || to_char(now(), 'YYYYMMDD') || '-' || lpad(nextval('public.sale_receipt_seq')::text, 4, '0') as receipt_no",
      );

      final saleRows = await _db.queryInTx(
        session,
        '''
        insert into public.sales (
          receipt_no, customer_id, cashier_id, subtotal, discount, total,
          amount_paid, change_due, payment_method, notes
        ) values (
          @receiptNo:text, @customerId:uuid, @cashierId:uuid, @subtotal:numeric,
          @discount:numeric, @total:numeric, @paid:numeric, @change:numeric,
          @method:text, @notes:text
        )
        returning *
        ''',
        <String, Object?>{
          'receiptNo': receiptRow!['receipt_no'],
          'customerId': parsedCustomerId,
          'cashierId': identity.profileId,
          'subtotal': subtotal,
          'discount': discount,
          'total': total,
          'paid': paid,
          'change': change,
          'method': method,
          'notes': blankToNull(body['notes']),
        },
      );
      final saleId = saleRows.first['id'] as String;

      for (final item in parsedItems) {
        final itemRows = await _db.queryInTx(
          session,
          '''
          insert into public.sale_items (
            sale_id, product_id, variant_id, description, quantity, unit_price,
            line_total, is_custom, custom_specs, notes, tracked_stock
          ) values (
            @saleId:uuid, @productId:uuid, @variantId:uuid, @description:text,
            @quantity:int4, @unitPrice:numeric, @lineTotal:numeric, @isCustom:boolean,
            @customSpecs:jsonb, @notes:text, @trackStock:boolean
          )
          returning id
          ''',
          <String, Object?>{
            'saleId': saleId,
            'productId': item.productId,
            'variantId': item.variantId,
            'description': item.description,
            'quantity': item.quantity,
            'unitPrice': item.unitPrice,
            'lineTotal': item.quantity * item.unitPrice,
            'isCustom': item.isCustom,
            'customSpecs': item.customSpecs,
            'notes': item.notes,
            'trackStock': item.trackStock,
          },
        );
        final saleItemId = itemRows.first['id'] as String;

        if (item.trackStock && item.variantId != null) {
          final variantId = requireUuid(item.variantId, 'variant id');
          final variant = await _db.queryOneInTx(
            session,
            'select label, stock_qty from public.product_variants where id = @id:uuid',
            <String, Object?>{'id': variantId},
          );
          if (variant == null) {
            throw ApiException.badRequest('Variant not found.');
          }
          final updated = await _db.executeInTx(
            session,
            '''
            update public.product_variants
            set stock_qty = stock_qty - @quantity:int4
            where id = @id:uuid and stock_qty >= @quantity:int4
            ''',
            <String, Object?>{'id': variantId, 'quantity': item.quantity},
          );
          if (updated == 0) {
            throw ApiException.badRequest(
              'Insufficient stock for ${variant['label']}. Available: ${variant['stock_qty']}, requested: ${item.quantity}',
            );
          }
          await _db.executeInTx(
            session,
            '''
            insert into public.stock_movements
              (variant_id, movement_type, quantity_change, reference_id, notes, created_by)
            values (@id:uuid, 'sale', -@quantity:int4, @saleId:uuid, @notes:text, @createdBy:uuid)
            ''',
            <String, Object?>{
              'id': variantId,
              'quantity': item.quantity,
              'saleId': saleId,
              'notes': 'Sale ${receiptRow['receipt_no']}',
              'createdBy': identity.profileId,
            },
          );
        }

        final mto = item.madeToOrder;
        if (mto != null) {
          final targetPrice = mto['target_price'] == null
              ? item.quantity * item.unitPrice
              : asDouble(mto['target_price'], 'target price');
          final deposit = asDouble(mto['deposit_amount'], 'deposit amount');
          await _db.executeInTx(
            session,
            '''
            insert into public.made_to_order_jobs (
              sale_id, sale_item_id, customer_id, specs, target_price,
              deposit_amount, balance_due, due_date, delivery_address, delivery_notes
            ) values (
              @saleId:uuid, @saleItemId:uuid, @customerId:uuid, @specs:jsonb,
              @targetPrice:numeric, @deposit:numeric, @balance:numeric,
              @dueDate:date, @address:text, @deliveryNotes:text
            )
            ''',
            <String, Object?>{
              'saleId': saleId,
              'saleItemId': saleItemId,
              'customerId': parsedCustomerId,
              'specs': asMap(mto['specs']) ?? item.customSpecs,
              'targetPrice': targetPrice,
              'deposit': deposit,
              'balance': (targetPrice - deposit) > 0
                  ? targetPrice - deposit
                  : 0.0,
              'dueDate': _parseOptionalDate(mto['due_date']),
              'address': blankToNull(mto['delivery_address']),
              'deliveryNotes': blankToNull(mto['delivery_notes']),
            },
          );
        }
      }

      if (method == 'credit' && parsedCustomerId != null) {
        final updated = await _db.executeInTx(
          session,
          '''
          update public.customers
          set balance = balance + @total:numeric
          where id = @id:uuid
            and (credit_limit = 0 or balance + @total:numeric <= credit_limit)
          ''',
          <String, Object?>{'id': parsedCustomerId, 'total': total},
        );
        if (updated == 0) {
          throw ApiException.badRequest('Credit limit exceeded.');
        }
      }

      return _fetchSaleInTx(session, saleId, identity);
    });
  }

  Future<List<Map<String, dynamic>>> fetchSales(
    SessionIdentity identity, {
    int limit = 200,
  }) {
    return _db.query(
      '''
      $_saleSelect
      where (@isAdmin:boolean or s.cashier_id = @profileId:uuid)
      order by s.created_at desc
      limit @limit:int4
      ''',
      <String, Object?>{
        'isAdmin': identity.isAdmin,
        'profileId': identity.profileId,
        'limit': limit,
      },
    );
  }

  Future<Map<String, dynamic>> fetchSaleDetail(
    SessionIdentity identity,
    String saleId,
  ) {
    final id = requireUuid(saleId, 'sale id');
    return _db.forIdentity(identity, (session) async {
      final sale = await _fetchSaleInTx(session, id, identity);
      final items = await _db.queryInTx(
        session,
        'select * from public.v_sale_item_details where sale_id = @id:uuid order by description',
        <String, Object?>{'id': id},
      );
      final jobs = await _db.queryInTx(
        session,
        '''select id, target_price, deposit_amount, balance_due, due_date,
                  delivery_address, delivery_notes, specs
           from public.made_to_order_jobs where sale_id = @id:uuid''',
        <String, Object?>{'id': id},
      );
      return <String, dynamic>{'sale': sale, 'items': items, 'jobs': jobs};
    });
  }

  Future<Map<String, dynamic>> voidSale(
    SessionIdentity identity,
    String saleId,
    String? reason,
  ) {
    identity.requireAdmin();
    final id = requireUuid(saleId, 'sale id');

    return _db.forIdentity(identity, (session) async {
      final sale = await _db.queryOneInTx(
        session,
        'select * from public.sales where id = @id:uuid',
        <String, Object?>{'id': id},
      );
      if (sale == null) throw ApiException.notFound('Sale not found.');
      if (sale['status'] == 'voided') {
        throw ApiException.badRequest('Sale is already voided.');
      }

      final items = await _db.queryInTx(
        session,
        'select * from public.sale_items where sale_id = @id:uuid',
        <String, Object?>{'id': id},
      );
      for (final item in items) {
        if (item['tracked_stock'] != true || item['variant_id'] == null) {
          continue;
        }
        await _db.executeInTx(
          session,
          'update public.product_variants set stock_qty = stock_qty + @qty:int4 where id = @id:uuid',
          <String, Object?>{'id': item['variant_id'], 'qty': item['quantity']},
        );
        await _db.executeInTx(
          session,
          '''
          insert into public.stock_movements
            (variant_id, movement_type, quantity_change, reference_id, notes, created_by)
          values (@id:uuid, 'void', @qty:int4, @saleId:uuid, @notes:text, @createdBy:uuid)
          ''',
          <String, Object?>{
            'id': item['variant_id'],
            'qty': item['quantity'],
            'saleId': id,
            'notes': blankToNull(reason) ?? 'Voided ${sale['receipt_no']}',
            'createdBy': identity.profileId,
          },
        );
      }

      if (sale['payment_method'] == 'credit' && sale['customer_id'] != null) {
        await _db.executeInTx(
          session,
          'update public.customers set balance = greatest(balance - @total:numeric, 0) where id = @id:uuid',
          <String, Object?>{'id': sale['customer_id'], 'total': sale['total']},
        );
      }
      await _db.executeInTx(
        session,
        'delete from public.made_to_order_jobs where sale_id = @id:uuid',
        <String, Object?>{'id': id},
      );

      final notes = <String>[
        if (sale['notes'] != null) sale['notes'] as String,
        if (blankToNull(reason) != null) blankToNull(reason)!,
      ].join('\n');
      final affected = await _db.executeInTx(
        session,
        '''
        update public.sales
        set status = 'voided', voided_at = now(), voided_by = @voidedBy:uuid,
            notes = @notes:text
        where id = @id:uuid and status = 'completed'
        ''',
        <String, Object?>{
          'id': id,
          'voidedBy': identity.profileId,
          'notes': notes.isEmpty ? null : notes,
        },
      );
      if (affected == 0) {
        throw ApiException.badRequest('Sale is already voided.');
      }
      return _fetchSaleInTx(session, id, identity);
    });
  }

  Future<Map<String, dynamic>> _fetchSaleInTx(
    Session session,
    String saleId,
    SessionIdentity identity,
  ) async {
    final row = await _db.queryOneInTx(
      session,
      '''
      $_saleSelect
      where s.id = @id:uuid and (@isAdmin:boolean or s.cashier_id = @profileId:uuid)
      ''',
      <String, Object?>{
        'id': saleId,
        'isAdmin': identity.isAdmin,
        'profileId': identity.profileId,
      },
    );
    if (row == null) throw ApiException.notFound('Sale not found.');
    return row;
  }
}

class _SaleItem {
  const _SaleItem({
    required this.productId,
    required this.variantId,
    required this.description,
    required this.quantity,
    required this.unitPrice,
    required this.isCustom,
    required this.trackStock,
    required this.customSpecs,
    required this.notes,
    required this.madeToOrder,
  });

  final String? productId;
  final String? variantId;
  final String description;
  final int quantity;
  final double unitPrice;
  final bool isCustom;
  final bool trackStock;
  final Map<String, dynamic>? customSpecs;
  final String? notes;
  final Map<String, dynamic>? madeToOrder;
}

class ReportsService {
  ReportsService(this._db);

  final Database _db;

  Future<Map<String, dynamic>> fetchReports(
    SessionIdentity identity, {
    required int rangeDays,
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final from = today.subtract(
      Duration(days: rangeDays > 0 ? rangeDays - 1 : 0),
    );
    final params = <String, Object?>{
      'from': from.toUtc(),
      'isAdmin': identity.isAdmin,
      'profileId': identity.profileId,
    };

    final sales = await _db.query('''
      select s.id, s.created_at, s.total, s.payment_method, s.status
      from public.sales s
      where s.status = 'completed'
        and s.created_at >= @from:timestamptz
        and (@isAdmin:boolean or s.cashier_id = @profileId:uuid)
      order by s.created_at
      ''', params);
    final items = await _db.query('''
      select v.sale_id, v.created_at, v.product_name, v.description,
             v.quantity, v.line_total, v.is_custom
      from public.v_sale_item_details v
      where v.status = 'completed'
        and v.created_at >= @from:timestamptz
        and (@isAdmin:boolean or exists (
          select 1 from public.sales s
          where s.id = v.sale_id and s.cashier_id = @profileId:uuid
        ))
      order by v.created_at
      ''', params);
    final lowStock = await _db.query(
      'select product_name, label, sku, stock_qty, threshold from public.v_low_stock order by stock_qty',
    );

    return <String, dynamic>{
      'sales': sales,
      'items': items,
      'lowStock': lowStock,
    };
  }
}

class SettingsService {
  SettingsService(this._db);

  final Database _db;

  Future<Map<String, dynamic>> fetchSettings() async {
    final row = await _db.queryOne(
      'select store_name, address, contact, receipt_footer, default_low_stock_threshold from public.store_settings where id = 1',
    );
    return row ??
        <String, dynamic>{
          'store_name': "Rhonalyn's Furniture",
          'address': null,
          'contact': null,
          'receipt_footer': 'Thank you for your purchase!',
          'default_low_stock_threshold': 5,
        };
  }

  Future<Map<String, dynamic>> saveSettings(Map<String, dynamic> body) async {
    final name = blankToNull(body['store_name']) ?? "Rhonalyn's Furniture";
    final rows = await _db.query(
      '''
      update public.store_settings set
        store_name = @name:text,
        address = @address:text,
        contact = @contact:text,
        receipt_footer = @footer:text,
        default_low_stock_threshold = @threshold:int4
      where id = 1
      returning store_name, address, contact, receipt_footer, default_low_stock_threshold
      ''',
      <String, Object?>{
        'name': name,
        'address': blankToNull(body['address']),
        'contact': blankToNull(body['contact']),
        'footer': blankToNull(body['receipt_footer']),
        'threshold': asInt(
          body['default_low_stock_threshold'],
          'default low stock threshold',
          fallback: 5,
        ),
      },
    );
    return rows.first;
  }
}
