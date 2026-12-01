import '../api/api_client.dart';
import '../models/profile.dart';
import '../models/user_role.dart';

class TeamRepository {
  TeamRepository({ApiClient? api}) : _api = api ?? ApiClient.shared;

  final ApiClient _api;

  Future<List<Profile>> fetchMembers() async {
    final rows = await _api.getList('/team');
    return rows.map(Profile.fromMap).toList();
  }

  Future<Profile> createMember({
    required String fullName,
    required String email,
    required UserRole role,
    required String password,
  }) async {
    final json = await _api.postJson(
      '/team',
      body: <String, dynamic>{
        'fullName': fullName,
        'email': email,
        'role': role.dbValue,
        'password': password,
      },
    );
    return Profile.fromMap(json);
  }

  Future<void> updateMember({
    required String id,
    required String fullName,
    required UserRole role,
    required bool isActive,
  }) async {
    await _api.putJson(
      '/team/$id',
      body: <String, dynamic>{
        'fullName': fullName,
        'role': role.dbValue,
        'isActive': isActive,
      },
    );
  }

  Future<void> resetPassword({
    required String id,
    required String password,
  }) async {
    await _api.postJson(
      '/team/$id/reset-password',
      body: <String, dynamic>{'password': password},
    );
  }
}
