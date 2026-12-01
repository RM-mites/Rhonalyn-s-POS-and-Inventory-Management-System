import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'src/api_exception.dart';
import 'src/auth_service.dart';
import 'src/database.dart';
import 'src/identity.dart';
import 'src/json_helpers.dart';
import 'src/middleware.dart';
import 'src/services.dart';
import 'src/sql_helpers.dart';

Handler createApiHandler({
  required Database database,
  required AuthService auth,
  String corsOrigin = '*',
}) {
  final catalog = CatalogService(database);
  final customers = CustomersService(database);
  final inventory = InventoryService(database);
  final sales = SalesService(database);
  final reports = ReportsService(database);
  final settings = SettingsService(database);

  Handler authorized(
    Future<Response> Function(Request request, SessionIdentity identity)
    handler,
  ) {
    return (Request request) async {
      final identity = await auth.requireAccess(
        request.headers['authorization'] ?? '',
      );
      return handler(request, identity);
    };
  }

  final router = Router()
    ..get('/health', (Request request) async {
      try {
        await database.ping();
        return jsonResponse(<String, dynamic>{
          'status': 'ok',
          'service': 'rhonalyns_pos_api',
          'database': 'ok',
        });
      } on Object {
        return jsonError(503, 'Database unavailable.');
      }
    })
    ..post('/auth/login', (Request request) async {
      final body = await readJsonMap(request);
      final result = await auth.login(
        body['email']?.toString() ?? '',
        body['password']?.toString() ?? '',
      );
      return jsonResponse(result.toJson());
    })
    ..post('/auth/refresh', (Request request) async {
      final body = await readJsonMap(request);
      final result = await auth.refresh(body['refreshToken']?.toString() ?? '');
      return jsonResponse(result.toJson());
    })
    ..post('/auth/logout', (Request request) async {
      final body = await readJsonMap(request);
      await auth.logout(body['refreshToken']?.toString() ?? '');
      return jsonResponse(<String, dynamic>{'ok': true});
    })
    ..get(
      '/auth/me',
      authorized((request, identity) async {
        return jsonResponse(await auth.getProfile(identity.profileId));
      }),
    )
    ..get(
      '/categories',
      authorized((request, identity) async {
        return jsonResponse(await catalog.fetchCategories());
      }),
    )
    ..post(
      '/categories',
      authorized((request, identity) async {
        identity.requireInventory();
        return jsonResponse(
          await catalog.saveCategory(await readJsonMap(request)),
        );
      }),
    )
    ..put(
      '/categories/<id>',
      authorized((request, identity) async {
        identity.requireInventory();
        final body = await readJsonMap(request);
        body['id'] = request.params['id'];
        return jsonResponse(await catalog.saveCategory(body));
      }),
    )
    ..delete(
      '/categories/<id>',
      authorized((request, identity) async {
        identity.requireInventory();
        await catalog.deleteCategory(request.params['id'] ?? '');
        return jsonResponse(<String, dynamic>{'ok': true});
      }),
    )
    ..get(
      '/products',
      authorized((request, identity) async {
        return jsonResponse(await catalog.fetchProducts());
      }),
    )
    ..post(
      '/products',
      authorized((request, identity) async {
        identity.requireInventory();
        return jsonResponse(
          await catalog.saveProduct(await readJsonMap(request)),
        );
      }),
    )
    ..put(
      '/products/<id>',
      authorized((request, identity) async {
        identity.requireInventory();
        final body = await readJsonMap(request);
        body['id'] = request.params['id'];
        return jsonResponse(await catalog.saveProduct(body));
      }),
    )
    ..delete(
      '/products/<id>',
      authorized((request, identity) async {
        identity.requireInventory();
        await catalog.deleteProduct(request.params['id'] ?? '');
        return jsonResponse(<String, dynamic>{'ok': true});
      }),
    )
    ..post(
      '/variants',
      authorized((request, identity) async {
        identity.requireInventory();
        await catalog.saveVariant(await readJsonMap(request));
        return jsonResponse(<String, dynamic>{'ok': true});
      }),
    )
    ..put(
      '/variants/<id>',
      authorized((request, identity) async {
        identity.requireInventory();
        final body = await readJsonMap(request);
        body['id'] = request.params['id'];
        await catalog.saveVariant(body);
        return jsonResponse(<String, dynamic>{'ok': true});
      }),
    )
    ..delete(
      '/variants/<id>',
      authorized((request, identity) async {
        identity.requireInventory();
        await catalog.deleteVariant(request.params['id'] ?? '');
        return jsonResponse(<String, dynamic>{'ok': true});
      }),
    )
    ..get(
      '/inventory',
      authorized((request, identity) async {
        return jsonResponse(await inventory.fetchInventoryItems());
      }),
    )
    ..get(
      '/stock-movements',
      authorized((request, identity) async {
        final query = request.url.queryParameters;
        final limit = int.tryParse(query['limit'] ?? '') ?? 100;
        return jsonResponse(
          await inventory.fetchMovements(
            variantId: query['variantId'],
            limit: limit < 1 || limit > 500 ? 100 : limit,
          ),
        );
      }),
    )
    ..post(
      '/inventory/adjust',
      authorized((request, identity) async {
        return jsonResponse(
          await inventory.adjustStock(identity, await readJsonMap(request)),
        );
      }),
    )
    ..get(
      '/customers',
      authorized((request, identity) async {
        return jsonResponse(await customers.fetchCustomers());
      }),
    )
    ..post(
      '/customers',
      authorized((request, identity) async {
        identity.requireCashier();
        return jsonResponse(
          await customers.saveCustomer(null, await readJsonMap(request)),
        );
      }),
    )
    ..put(
      '/customers/<id>',
      authorized((request, identity) async {
        identity.requireCashier();
        return jsonResponse(
          await customers.saveCustomer(
            request.params['id'],
            await readJsonMap(request),
          ),
        );
      }),
    )
    ..delete(
      '/customers/<id>',
      authorized((request, identity) async {
        identity.requireCashier();
        await customers.deleteCustomer(request.params['id'] ?? '');
        return jsonResponse(<String, dynamic>{'ok': true});
      }),
    )
    ..get(
      '/customers/<id>/payments',
      authorized((request, identity) async {
        return jsonResponse(
          await customers.fetchPayments(request.params['id'] ?? ''),
        );
      }),
    )
    ..post(
      '/customers/<id>/payments',
      authorized((request, identity) async {
        return jsonResponse(
          await customers.recordPayment(
            identity,
            request.params['id'] ?? '',
            await readJsonMap(request),
          ),
        );
      }),
    )
    ..post(
      '/sales',
      authorized((request, identity) async {
        final result = await sales.createSale(
          identity,
          await readJsonMap(request),
        );
        return jsonResponse(result, statusCode: 201);
      }),
    )
    ..get(
      '/sales',
      authorized((request, identity) async {
        final query = request.url.queryParameters;
        final limit = int.tryParse(query['limit'] ?? '') ?? 200;
        return jsonResponse(
          await sales.fetchSales(
            identity,
            limit: limit < 1 || limit > 1000 ? 200 : limit,
          ),
        );
      }),
    )
    ..get(
      '/sales/<id>',
      authorized((request, identity) async {
        return jsonResponse(
          await sales.fetchSaleDetail(identity, request.params['id'] ?? ''),
        );
      }),
    )
    ..post(
      '/sales/<id>/void',
      authorized((request, identity) async {
        final body = await readJsonMap(request);
        return jsonResponse(
          await sales.voidSale(
            identity,
            request.params['id'] ?? '',
            blankToNull(body['reason']),
          ),
        );
      }),
    )
    ..get(
      '/reports',
      authorized((request, identity) async {
        final query = request.url.queryParameters;
        final rangeDays = int.tryParse(query['rangeDays'] ?? '') ?? 30;
        return jsonResponse(
          await reports.fetchReports(
            identity,
            rangeDays: rangeDays < 1 || rangeDays > 365 ? 30 : rangeDays,
          ),
        );
      }),
    )
    ..get(
      '/settings',
      authorized((request, identity) async {
        return jsonResponse(await settings.fetchSettings());
      }),
    )
    ..put(
      '/settings',
      authorized((request, identity) async {
        identity.requireAdmin();
        return jsonResponse(
          await settings.saveSettings(await readJsonMap(request)),
        );
      }),
    )
    ..get(
      '/team',
      authorized((request, identity) async {
        identity.requireAdmin();
        return jsonResponse(await auth.fetchTeam());
      }),
    )
    ..post(
      '/team',
      authorized((request, identity) async {
        identity.requireAdmin();
        final body = await readJsonMap(request);
        return jsonResponse(
          await auth.createStaff(
            fullName: body['fullName']?.toString() ?? '',
            email: body['email']?.toString() ?? '',
            role: body['role']?.toString() ?? 'cashier',
            password: body['password']?.toString() ?? '',
          ),
        );
      }),
    )
    ..put(
      '/team/<id>',
      authorized((request, identity) async {
        identity.requireAdmin();
        final body = await readJsonMap(request);
        return jsonResponse(
          await auth.updateStaff(
            id: request.params['id'] ?? '',
            fullName: body['fullName']?.toString() ?? '',
            role: body['role']?.toString() ?? 'cashier',
            isActive: body['isActive'] == true,
          ),
        );
      }),
    )
    ..post(
      '/team/<id>/reset-password',
      authorized((request, identity) async {
        identity.requireAdmin();
        final body = await readJsonMap(request);
        await auth.resetPassword(
          request.params['id'] ?? '',
          body['password']?.toString() ?? '',
        );
        return jsonResponse(<String, dynamic>{'ok': true});
      }),
    )
    ..all('/<ignored|.*>', _notFound);

  return Pipeline()
      .addMiddleware(corsMiddleware(allowedOrigin: corsOrigin))
      .addMiddleware(logRequests())
      .addMiddleware(errorMiddleware())
      .addHandler(router.call);
}

Response _notFound(Request request) {
  throw ApiException.notFound('Not found');
}
