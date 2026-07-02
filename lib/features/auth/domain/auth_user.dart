import '../../../app/router/route_guards.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String? phone;
  final String? avatarUrl;

  String get initials {
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) return 'KU';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return '${words.first[0]}${words.last[0]}'.toUpperCase();
  }

  Map<String, String> toStorage() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role.storageValue,
      'phone': phone ?? '',
      'avatarUrl': avatarUrl ?? '',
    };
  }

  factory AuthUser.fromStorage(Map<String, String> values) {
    return AuthUser(
      id: values['id'] ?? 'local-user',
      name: values['name'] ?? 'Kurchu User',
      email: values['email'] ?? 'admin@kurchu.com',
      role: UserRoleX.fromStorageValue(values['role']),
      phone: values['phone']?.isEmpty ?? true ? null : values['phone'],
      avatarUrl: values['avatarUrl']?.isEmpty ?? true
          ? null
          : values['avatarUrl'],
    );
  }
}
