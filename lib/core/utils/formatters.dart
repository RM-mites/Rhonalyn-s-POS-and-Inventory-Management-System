import 'package:intl/intl.dart';

class Fmt {
  const Fmt._();

  static final NumberFormat _currency = NumberFormat.currency(
    symbol: '₱',
    decimalDigits: 2,
  );
  static final NumberFormat _number = NumberFormat('#,##0.##');

  static double toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  static int toInt(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toInt();
    if (value is bool) return value ? 1 : 0;
    return int.tryParse(value.toString()) ?? 0;
  }

  static String peso(dynamic value) => _currency.format(toDouble(value));

  static String number(dynamic value) => _number.format(toDouble(value));

  static String date(DateTime? value) =>
      value == null ? '—' : DateFormat('MMM d, yyyy').format(value.toLocal());

  static String dateTime(DateTime? value) => value == null
      ? '—'
      : DateFormat('MMM d, yyyy h:mm a').format(value.toLocal());

  static String dateInput(DateTime? value) =>
      value == null ? '' : DateFormat('yyyy-MM-dd').format(value);

  static DateTime? parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString());
  }

  static String initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }
}
