import 'api_exception.dart';

final RegExp _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

String requireUuid(String? value, String label) {
  final normalized = value?.trim() ?? '';
  if (!_uuidPattern.hasMatch(normalized)) {
    throw ApiException.badRequest('Invalid $label.');
  }
  return normalized.toLowerCase();
}

String quoteIdentifier(String value) {
  if (value.isEmpty || value.contains('\u0000')) {
    throw ArgumentError.value(value, 'value', 'Invalid SQL identifier');
  }
  return '"${value.replaceAll('"', '""')}"';
}

String quoteLiteral(String value) {
  if (value.contains('\u0000')) {
    throw ArgumentError.value(value, 'value', 'Invalid SQL literal');
  }
  return "'${value.replaceAll("'", "''")}'";
}

String normalizeEmail(String value) => value.trim().toLowerCase();

String? blankToNull(Object? value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

double asDouble(Object? value, String label, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  throw ApiException.badRequest('Invalid $label.');
}

int asInt(Object? value, String label, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  throw ApiException.badRequest('Invalid $label.');
}

bool asBool(Object? value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is String) {
    final normalized = value.toLowerCase();
    if (normalized == 'true' || normalized == '1') return true;
    if (normalized == 'false' || normalized == '0') return false;
  }
  return fallback;
}

Map<String, dynamic>? asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return null;
}
