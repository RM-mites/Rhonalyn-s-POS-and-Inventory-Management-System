import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rhonalyns_pos_inventory/core/config/env.dart';

void main() {
  tearDown(() => dotenv.clean());

  test('Env reports a configured API URL', () {
    dotenv.loadFromString(envString: 'API_BASE_URL=https://api.example.com');

    expect(Env.apiBaseUrl, 'https://api.example.com');
    expect(Env.isConfigured, isTrue);
    expect(Env.apiHost, 'api.example.com');
  });

  test('Env rejects placeholder and invalid API URLs', () {
    dotenv.loadFromString(envString: 'API_BASE_URL=http://your-api-host:8080');
    expect(Env.isConfigured, isFalse);

    dotenv.loadFromString(envString: 'API_BASE_URL=not-a-url');
    expect(Env.isConfigured, isFalse);
  });
}
