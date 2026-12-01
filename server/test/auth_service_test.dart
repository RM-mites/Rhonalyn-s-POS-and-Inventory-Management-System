import 'package:test/test.dart';

import 'package:rhonalyns_pos_api/src/api_exception.dart';
import 'package:rhonalyns_pos_api/src/auth_service.dart';
import 'package:rhonalyns_pos_api/src/config.dart';
import 'package:rhonalyns_pos_api/src/identity.dart';
import 'package:rhonalyns_pos_api/src/json_helpers.dart';
import 'package:rhonalyns_pos_api/src/sql_helpers.dart';

void main() {
  group('AuthService tokens', () {
    test('hashes tokens deterministically', () {
      expect(AuthService.hashToken('token'), AuthService.hashToken('token'));
      expect(
        AuthService.hashToken('token'),
        isNot(AuthService.hashToken('other')),
      );
    });

    test('generates long random tokens', () {
      final first = AuthService.generateToken();
      final second = AuthService.generateToken();
      expect(first.length, greaterThan(40));
      expect(first, isNot(second));
    });
  });

  group('SessionIdentity', () {
    const admin = SessionIdentity(
      profileId: 'a',
      email: 'admin@example.com',
      role: 'admin',
      dbRoleName: 'pos_user_admin',
    );
    const cashier = SessionIdentity(
      profileId: 'b',
      email: 'cashier@example.com',
      role: 'cashier',
      dbRoleName: 'pos_user_cashier',
    );
    const inventory = SessionIdentity(
      profileId: 'c',
      email: 'inventory@example.com',
      role: 'inventory_manager',
      dbRoleName: 'pos_user_inventory',
    );

    test('admin can perform all role checks', () {
      expect(admin.canSell, isTrue);
      expect(admin.canManageInventory, isTrue);
      expect(() => admin.requireAdmin(), returnsNormally);
      expect(() => admin.requireCashier(), returnsNormally);
      expect(() => admin.requireInventory(), returnsNormally);
    });

    test('cashier cannot manage inventory or admin actions', () {
      expect(cashier.canSell, isTrue);
      expect(cashier.canManageInventory, isFalse);
      expect(() => cashier.requireCashier(), returnsNormally);
      expect(() => cashier.requireAdmin(), throwsA(isA<ApiException>()));
      expect(() => cashier.requireInventory(), throwsA(isA<ApiException>()));
    });

    test('inventory manager cannot sell or perform admin actions', () {
      expect(inventory.canManageInventory, isTrue);
      expect(inventory.canSell, isFalse);
      expect(() => inventory.requireInventory(), returnsNormally);
      expect(() => inventory.requireCashier(), throwsA(isA<ApiException>()));
      expect(() => inventory.requireAdmin(), throwsA(isA<ApiException>()));
    });
  });

  group('SQL helpers', () {
    test('validates UUIDs', () {
      expect(
        requireUuid('8f2a5c30-8f4a-4d9f-9f0a-123456789abc', 'id'),
        '8f2a5c30-8f4a-4d9f-9f0a-123456789abc',
      );
      expect(
        () => requireUuid('not-a-uuid', 'id'),
        throwsA(isA<ApiException>()),
      );
    });

    test('quotes identifiers and literals safely', () {
      expect(quoteIdentifier('pos_user_a"b'), '"pos_user_a""b"');
      expect(quoteLiteral("O'Brien"), "'O''Brien'");
    });
  });

  group('ServerConfig', () {
    test('reads required environment values', () {
      final config = ServerConfig.fromEnv(<String, String>{
        'DB_PASSWORD': 'secret',
        'DB_SSL_MODE': 'require',
      });
      expect(config.dbPassword, 'secret');
      expect(config.dbSslMode.toString(), 'SslMode.require');
      expect(config.apiPort, 8080);
    });

    test('requires TLS paths to be set together', () {
      expect(
        () => ServerConfig.fromEnv(<String, String>{
          'DB_PASSWORD': 'secret',
          'TLS_CERT_FILE': 'cert.pem',
        }),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('JSON responses', () {
    test('encodes DateTime values as ISO strings', () async {
      final response = jsonResponse(<String, dynamic>{
        'at': DateTime.utc(2026, 1, 2, 3, 4, 5),
      });
      expect(
        await response.readAsString(),
        contains('2026-01-02T03:04:05.000Z'),
      );
    });
  });
}
