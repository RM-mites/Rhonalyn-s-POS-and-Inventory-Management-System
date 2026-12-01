import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/config/env.dart';
import 'api_exception.dart';
import 'auth_tokens.dart';

class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl = (baseUrl ?? Env.apiBaseUrl).replaceAll(RegExp(r'/+$'), '');

  static final ApiClient shared = ApiClient();

  final http.Client _client;
  final String baseUrl;

  String? accessToken;
  Future<AuthTokens?> Function()? refreshTokens;
  Future<void> Function()? onUnauthorized;
  Future<AuthTokens?>? _refreshing;

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? query,
    bool authenticated = true,
  }) async {
    final data = await request(
      'GET',
      path,
      query: query,
      authenticated: authenticated,
    );
    return _asMap(data);
  }

  Future<List<Map<String, dynamic>>> getList(
    String path, {
    Map<String, dynamic>? query,
    bool authenticated = true,
  }) async {
    final data = await request(
      'GET',
      path,
      query: query,
      authenticated: authenticated,
    );
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    throw const ApiException(0, 'Unexpected list response from the API.');
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    final data = await request(
      'POST',
      path,
      body: body,
      authenticated: authenticated,
    );
    return _asMap(data);
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    Object? body,
    bool authenticated = true,
  }) async {
    final data = await request(
      'PUT',
      path,
      body: body,
      authenticated: authenticated,
    );
    return _asMap(data);
  }

  Future<void> delete(String path, {bool authenticated = true}) async {
    await request('DELETE', path, authenticated: authenticated);
  }

  Future<dynamic> request(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    bool authenticated = true,
  }) async {
    var response = await _send(
      method,
      path,
      body: body,
      query: query,
      authenticated: authenticated,
    );

    if (response.statusCode == 401 && authenticated && refreshTokens != null) {
      final tokens = await _refreshOnce();
      if (tokens != null && tokens.accessToken.isNotEmpty) {
        response = await _send(
          method,
          path,
          body: body,
          query: query,
          authenticated: authenticated,
        );
      }
    }

    return _decode(response);
  }

  Future<AuthTokens?> _refreshOnce() {
    final pending = _refreshing;
    if (pending != null) return pending;
    final future = _performRefresh();
    _refreshing = future;
    return future.whenComplete(() {
      if (identical(_refreshing, future)) _refreshing = null;
    });
  }

  Future<AuthTokens?> _performRefresh() async {
    try {
      final tokens = await refreshTokens!();
      if (tokens == null || tokens.accessToken.isEmpty) {
        await onUnauthorized?.call();
        return null;
      }
      accessToken = tokens.accessToken;
      return tokens;
    } on Object {
      await onUnauthorized?.call();
      return null;
    }
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    required bool authenticated,
  }) {
    final uri = Uri.parse('$baseUrl$path');
    final queryParameters = <String, String>{
      ...uri.queryParameters,
      ...?query?.map((key, value) => MapEntry(key, value.toString())),
    };
    final target = uri.replace(queryParameters: queryParameters);
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (authenticated && accessToken != null)
        'Authorization': 'Bearer $accessToken',
    };
    final encodedBody = body == null ? null : jsonEncode(body);

    switch (method) {
      case 'GET':
        return _client.get(target, headers: headers);
      case 'POST':
        return _client.post(target, headers: headers, body: encodedBody);
      case 'PUT':
        return _client.put(target, headers: headers, body: encodedBody);
      case 'DELETE':
        return _client.delete(target, headers: headers);
      default:
        throw ArgumentError.value(method, 'method', 'Unsupported HTTP method');
    }
  }

  dynamic _decode(http.Response response) {
    Object? decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        if (response.statusCode >= 400) {
          throw ApiException(response.statusCode, response.body);
        }
        throw const ApiException(0, 'Invalid response from the API.');
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        response.statusCode,
        _errorMessage(decoded) ?? 'Request failed (${response.statusCode}).',
      );
    }
    return decoded ?? <String, dynamic>{};
  }

  String? _errorMessage(Object? decoded) {
    if (decoded is Map) {
      final error = decoded['error'];
      if (error is Map && error['message'] != null) {
        return error['message'].toString();
      }
      if (decoded['message'] != null) return decoded['message'].toString();
    }
    return null;
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const ApiException(0, 'Unexpected response from the API.');
  }
}
