import 'dart:io';

/// Loads configuration from the process environment plus the first available
/// `.env` file. Works from either the repository root or `server/`.
Map<String, String> loadEnvironment() {
  final values = <String, String>{};
  final file = _findEnvFile();

  if (file != null) {
    for (final rawLine in file.readAsLinesSync()) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;

      final content = line.startsWith('export ')
          ? line.substring(7).trim()
          : line;
      final separator = content.indexOf('=');
      if (separator <= 0) continue;

      final key = content.substring(0, separator).trim();
      if (key.isEmpty) continue;

      values[key] = _parseValue(content.substring(separator + 1));
    }
  }

  values.addAll(Platform.environment);
  return values;
}

File? _findEnvFile() {
  for (final path in <String>['server/.env', '.env']) {
    final file = File(path);
    if (file.existsSync()) return file;
  }
  return null;
}

String _parseValue(String raw) {
  var value = raw.trim();
  if (value.length >= 2) {
    final first = value[0];
    final last = value[value.length - 1];
    final quoted =
        (first == '"' && last == '"') || (first == "'" && last == "'");
    if (quoted) return value.substring(1, value.length - 1);
  }

  final comment = value.indexOf(' #');
  if (comment >= 0) value = value.substring(0, comment).trimRight();
  return value;
}
