import 'package:flutter_dotenv/flutter_dotenv.dart';

class Env {
  Env._();

  static String get apiBaseUrl => dotenv.env['API_BASE_URL']?.trim() ?? '';

  static bool get isConfigured {
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null) return false;
    if (uri.scheme != 'http' && uri.scheme != 'https') return false;
    if (uri.host.isEmpty || uri.host == 'your-api-host') return false;
    return !apiBaseUrl.contains('your-api-host');
  }

  static String get apiHost {
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.port == 80 || uri.port == 443
          ? uri.host
          : '${uri.host}:${uri.port}';
    }
    return apiBaseUrl;
  }
}
