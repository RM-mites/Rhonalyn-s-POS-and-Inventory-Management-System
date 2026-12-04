class DbConfig {
  const DbConfig._();

  static const String host = String.fromEnvironment(
    'DB_HOST',
    defaultValue: '127.0.0.1',
  );
  static const int port = int.fromEnvironment('DB_PORT', defaultValue: 5432);
  static const String database = String.fromEnvironment(
    'DB_NAME',
    defaultValue: 'rhonalyns_db',
  );
  static const String username = String.fromEnvironment(
    'DB_USER',
    defaultValue: 'rhonalyns_app',
  );
  static const String password = String.fromEnvironment(
    'DB_PASSWORD',
    defaultValue: 'rhonalyns_app_2026',
  );

  static String get summary => '$username@$host:$port/$database';
}
