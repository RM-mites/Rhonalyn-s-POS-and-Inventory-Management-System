import 'dart:io';

import 'package:rhonalyns_pos_api/api.dart';
import 'package:rhonalyns_pos_api/src/auth_service.dart';
import 'package:rhonalyns_pos_api/src/config.dart';
import 'package:rhonalyns_pos_api/src/database.dart';
import 'package:rhonalyns_pos_api/src/env_loader.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

Future<void> main(List<String> arguments) async {
  try {
    final config = ServerConfig.fromEnv(loadEnvironment());
    final database = Database.fromConfig(config);
    final auth = AuthService(database, config);
    final securityContext = _buildSecurityContext(config);
    final server = await shelf_io.serve(
      createApiHandler(
        database: database,
        auth: auth,
        corsOrigin: config.corsOrigin,
      ),
      config.apiHost,
      config.apiPort,
      securityContext: securityContext,
    );

    final scheme = securityContext == null ? 'http' : 'https';
    stdout.writeln(
      'API listening on $scheme://${server.address.host}:${server.port}',
    );
    stdout.writeln(
      'Database: ${config.dbHost}:${config.dbPort}/${config.dbName}',
    );

    ProcessSignal.sigint.watch().listen((_) => _shutdown(server));
    if (!Platform.isWindows) {
      ProcessSignal.sigterm.watch().listen((_) => _shutdown(server));
    }
  } on Object catch (error) {
    stderr.writeln('Failed to start API: $error');
    exitCode = 1;
  }
}

SecurityContext? _buildSecurityContext(ServerConfig config) {
  final cert = config.tlsCertPath;
  final key = config.tlsKeyPath;
  if (cert == null || key == null) return null;
  return SecurityContext()
    ..useCertificateChain(cert)
    ..usePrivateKey(key);
}

Future<void> _shutdown(HttpServer server) async {
  stdout.writeln('Shutting down API...');
  await server.close(force: true);
  exit(0);
}
