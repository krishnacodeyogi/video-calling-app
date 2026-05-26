import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

class AppUser {
  final String id;
  final String name;
  final String email;
  final String avatar;
  bool isOnline;
  DateTime? lastSeen;

  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.avatar,
    required this.isOnline,
    this.lastSeen,
  });

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['_id'].toString(),
        name: j['name']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        avatar: j['profilePicture']?.toString() ?? '',
        isOnline: j['isOnline'] == true,
        lastSeen: j['lastSeen'] != null ? DateTime.tryParse(j['lastSeen'].toString()) : null,
      );
}

class UserRepository {
  UserRepository(this._api);
  final ApiClient _api;

  Future<List<AppUser>> listUsers() async {
    final res = await _api.get(ApiEndpoints.users);
    final users = (res['users'] as List).cast<Map<String, dynamic>>();
    return users.map(AppUser.fromJson).toList();
  }
}
