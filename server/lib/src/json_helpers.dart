import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'api_exception.dart';

Response jsonResponse(
  Object? body, {
  int statusCode = 200,
  Map<String, String>? headers,
}) {
  final responseHeaders = <String, String>{...?headers};
  responseHeaders['content-type'] = 'application/json; charset=utf-8';
  return Response(
    statusCode,
    body: jsonEncode(
      body,
      toEncodable: (value) =>
          value is DateTime ? value.toIso8601String() : value.toString(),
    ),
    headers: responseHeaders,
  );
}

Response jsonError(int statusCode, String message, {String? code}) {
  final error = <String, dynamic>{'message': message};
  if (code != null) error['code'] = code;
  return jsonResponse(<String, dynamic>{
    'error': error,
  }, statusCode: statusCode);
}

Future<Map<String, dynamic>> readJsonMap(Request request) async {
  final body = await request.readAsString();
  if (body.trim().isEmpty) return <String, dynamic>{};

  Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    throw ApiException.badRequest('Request body must be valid JSON.');
  }

  if (decoded is Map<String, dynamic>) return decoded;
  if (decoded is Map) return Map<String, dynamic>.from(decoded);
  throw ApiException.badRequest('Request body must be a JSON object.');
}
