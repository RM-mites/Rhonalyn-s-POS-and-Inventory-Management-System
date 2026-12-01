import '../api/api_client.dart';
import '../models/store_settings.dart';

class SettingsRepository {
  SettingsRepository({ApiClient? api}) : _api = api ?? ApiClient.shared;

  final ApiClient _api;

  Future<StoreSettings> fetchSettings() async {
    final json = await _api.getJson('/settings');
    return StoreSettings.fromMap(json);
  }

  Future<StoreSettings> saveSettings(StoreSettings settings) async {
    final json = await _api.putJson('/settings', body: settings.toUpdateMap());
    return StoreSettings.fromMap(json);
  }
}
