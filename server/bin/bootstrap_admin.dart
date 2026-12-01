import 'dart:io';

import 'package:rhonalyns_pos_api/src/auth_service.dart';
import 'package:rhonalyns_pos_api/src/config.dart';
import 'package:rhonalyns_pos_api/src/database.dart';
import 'package:rhonalyns_pos_api/src/env_loader.dart';
import 'package:rhonalyns_pos_api/src/sql_helpers.dart';

Future<void> main(List<String> arguments) async {
  try {
    final config = ServerConfig.fromEnv(loadEnvironment());
    final database = Database.fromConfig(config);
    final auth = AuthService(database, config);

    stdout.writeln('Bootstrap Rhonalyn\'s POS administrator');
    final email = normalizeEmail(_prompt('Email'));
    final fullName = _prompt('Full name');
    final password = _prompt('Password (minimum 8 characters)', hidden: true);

    final existing = await database.queryOne(
      'select id, role from public.profiles where email = @email:text',
      <String, Object?>{'email': email},
    );

    if (existing != null) {
      await auth.updateStaff(
        id: existing['id'] as String,
        fullName: fullName,
        role: 'admin',
        isActive: true,
      );
      await auth.resetPassword(existing['id'] as String, password);
      stdout.writeln('Existing account updated to an active administrator.');
      return;
    }

    final profile = await auth.createStaff(
      fullName: fullName,
      email: email,
      role: 'admin',
      password: password,
    );
    stdout.writeln('Administrator created: ${profile['email']}');
  } on Object catch (error) {
    stderr.writeln('Bootstrap failed: $error');
    exitCode = 1;
  }
}

String _prompt(String label, {bool hidden = false}) {
  stdout.write('$label: ');
  final previousEcho = hidden ? stdin.echoMode : null;
  if (hidden) stdin.echoMode = false;
  final value = stdin.readLineSync()?.trim() ?? '';
  if (hidden) stdin.echoMode = previousEcho ?? true;
  if (hidden) stdout.writeln();
  if (value.isEmpty) throw StateError('$label is required.');
  return value;
}
