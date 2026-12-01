import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:rhonalyns_pos_inventory/data/api/api_client.dart';
import 'package:rhonalyns_pos_inventory/data/api/api_exception.dart';
import 'package:rhonalyns_pos_inventory/data/api/auth_tokens.dart';

void main() {
  test('ApiClient sends bearer token and decodes JSON', () async {
    late http.Request request;
    final fake = MockClient((incoming) async {
      request = incoming;
      return http.Response(
        jsonEncode(<String, dynamic>{'id': 'p1', 'name': 'Test'}),
        200,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final api = ApiClient(client: fake, baseUrl: 'http://localhost:8080')
      ..accessToken = 'token-123';

    final json = await api.getJson(
      '/auth/me',
      query: <String, dynamic>{'x': 1},
    );

    expect(json['id'], 'p1');
    expect(request.headers['Authorization'], 'Bearer token-123');
    expect(request.url.queryParameters['x'], '1');
  });

  test('ApiClient throws a readable API exception', () async {
    final fake = MockClient((request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'error': <String, dynamic>{'message': 'Invalid email or password.'},
        }),
        401,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final api = ApiClient(client: fake, baseUrl: 'http://localhost:8080');

    expect(
      () => api.postJson(
        '/auth/login',
        body: <String, dynamic>{'email': 'a', 'password': 'b'},
        authenticated: false,
      ),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Invalid email or password.',
        ),
      ),
    );
  });

  test('ApiClient performs a single refresh for concurrent 401s', () async {
    var refreshCalls = 0;
    var getCalls = 0;
    final fake = MockClient((request) async {
      if (request.url.path == '/auth/refresh') {
        refreshCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return http.Response(
          jsonEncode(<String, dynamic>{
            'accessToken': 'new-access',
            'refreshToken': 'new-refresh',
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      getCalls++;
      if (getCalls <= 2) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'error': <String, dynamic>{'message': 'Unauthorized'},
          }),
          401,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode(<String, dynamic>{'ok': true}),
        200,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final api = ApiClient(client: fake, baseUrl: 'http://localhost:8080')
      ..accessToken = 'old-access';
    api.refreshTokens = () async {
      final json = await api.postJson(
        '/auth/refresh',
        body: <String, dynamic>{'refreshToken': 'old-refresh'},
        authenticated: false,
      );
      return AuthTokens.fromJson(json);
    };

    final results = await Future.wait([
      api.getJson('/products'),
      api.getJson('/categories'),
    ]);

    expect(results.length, 2);
    expect(refreshCalls, 1);
    expect(getCalls, 4);
    expect(api.accessToken, 'new-access');
  });
}
