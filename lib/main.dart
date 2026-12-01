import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'core/config/env.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? initError;
  try {
    await dotenv.load(fileName: '.env');
    if (!Env.isConfigured) {
      initError =
          'API is not configured yet. Open the .env file in the project root '
          'and set API_BASE_URL, then restart the app.';
    }
  } catch (error) {
    initError = 'The app could not start:\n$error';
  }

  runApp(RhonalynsApp(initError: initError));
}
