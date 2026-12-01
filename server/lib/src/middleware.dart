import 'dart:io';

import 'package:shelf/shelf.dart';

import 'api_exception.dart';
import 'json_helpers.dart';

Middleware errorMiddleware() {
  return (Handler handler) {
    return (Request request) async {
      try {
        return await handler(request);
      } on ApiException catch (error) {
        return jsonError(error.statusCode, error.message, code: error.code);
      } catch (error, stackTrace) {
        stderr.writeln('Unhandled API error: ${error.runtimeType}');
        stderr.writeln(stackTrace);
        return jsonError(500, 'Internal server error');
      }
    };
  };
}

Middleware corsMiddleware({String allowedOrigin = '*'}) {
  final headers = <String, String>{
    'access-control-allow-origin': allowedOrigin,
    'access-control-allow-methods': 'GET, POST, PUT, DELETE, OPTIONS',
    'access-control-allow-headers': 'Origin, Content-Type, Authorization',
    'access-control-max-age': '86400',
  };

  return (Handler handler) {
    return (Request request) async {
      if (request.method == 'OPTIONS') {
        return Response(204, headers: headers);
      }
      final response = await handler(request);
      return response.change(
        headers: <String, String>{...response.headers, ...headers},
      );
    };
  };
}
