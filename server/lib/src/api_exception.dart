class ApiException implements Exception {
  const ApiException(this.statusCode, this.message, {this.code});

  final int statusCode;
  final String message;
  final String? code;

  static ApiException badRequest(String message, {String? code}) {
    return ApiException(400, message, code: code);
  }

  static ApiException unauthorized(String message, {String? code}) {
    return ApiException(401, message, code: code);
  }

  static ApiException forbidden(String message, {String? code}) {
    return ApiException(403, message, code: code);
  }

  static ApiException notFound(String message, {String? code}) {
    return ApiException(404, message, code: code);
  }

  static ApiException conflict(String message, {String? code}) {
    return ApiException(409, message, code: code);
  }

  @override
  String toString() {
    final suffix = code == null ? '' : ', code: $code';
    return 'ApiException($statusCode, $message$suffix)';
  }
}
