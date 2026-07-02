import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    hide AuthState, AuthUser;

import '../../../app/router/route_guards.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/services/audit_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/supabase_service.dart';
import '../domain/auth_user.dart';

class AuthRepository {
  AuthRepository({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _keyId = 'auth_user_id';
  static const _keyName = 'auth_user_name';
  static const _keyEmail = 'auth_user_email';
  static const _keyRole = 'auth_user_role';
  static const _keyPhone = 'auth_user_phone';
  static const _keyAvatarUrl = 'auth_user_avatar_url';

  Future<AuthUser?> restoreSession() async {
    final storedUser = await _restoreStoredUser();
    if (storedUser != null && storedUser.id.startsWith('preview-')) {
      await _clearStoredUser();
      return null;
    }

    final client = SupabaseService.client;
    if (client != null) {
      final user = client.auth.currentUser ?? client.auth.currentSession?.user;
      if (user != null) {
        final authUser = await _fromSupabaseUser(user);
        await _persist(authUser);
        await NotificationService.registerCurrentDevice();
        return authUser;
      }
    }

    return null;
  }

  Future<AuthUser?> currentSessionUser({
    UserRole fallbackRole = UserRole.admin,
  }) async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser ?? client?.auth.currentSession?.user;
    if (client == null || user == null) return null;

    final authUser = await _fromSupabaseUser(user, fallbackRole: fallbackRole);
    await _persist(authUser);
    await NotificationService.registerCurrentDevice();
    return authUser;
  }

  Future<AuthUser?> _restoreStoredUser() async {
    try {
      final values = <String, String>{
        _keyId: await _storage.read(key: _keyId) ?? '',
        _keyName: await _storage.read(key: _keyName) ?? '',
        _keyEmail: await _storage.read(key: _keyEmail) ?? '',
        _keyRole: await _storage.read(key: _keyRole) ?? '',
        _keyPhone: await _storage.read(key: _keyPhone) ?? '',
        _keyAvatarUrl: await _storage.read(key: _keyAvatarUrl) ?? '',
      };

      if (values[_keyEmail] == null || values[_keyEmail]!.isEmpty) {
        return null;
      }

      return AuthUser.fromStorage({
        'id': values[_keyId]!,
        'name': values[_keyName]!,
        'email': values[_keyEmail]!,
        'role': values[_keyRole]!,
        'phone': values[_keyPhone]!,
        'avatarUrl': values[_keyAvatarUrl]!,
      });
    } catch (_) {
      return null;
    }
  }

  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
    required UserRole fallbackRole,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final client = SupabaseService.client;

    if (client != null) {
      final response = await client.auth.signInWithPassword(
        email: normalizedEmail,
        password: password,
      );
      final user = response.user;
      if (user == null) throw const AuthException('Unable to sign in');
      final authUser = await _fromSupabaseUser(
        user,
        fallbackRole: fallbackRole,
      );
      await _persist(authUser);
      await AuditService.recordLogin(
        status: 'Success',
        metadata: {'method': 'password'},
      );
      await NotificationService.registerCurrentDevice();
      return authUser;
    }

    throw const AuthException('Supabase is required for login');
  }

  Future<void> updateStoredUser(AuthUser user) => _persist(user);

  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required UserRole role,
    String? city,
    String? companyName,
    String? websiteUrl,
    String? serviceInterest,
    String? budgetRange,
    String? projectBrief,
    String? preferredContact,
    String? audienceDescription,
    String? preferredPayoutMethod,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final client = SupabaseService.client;

    if (client != null) {
      final metadata = <String, dynamic>{
        'name': name.trim(),
        'phone': phone.trim(),
        'role': role.storageValue,
        if (_clean(city) != null) 'city': _clean(city),
        if (_clean(preferredContact) != null)
          'preferred_contact': _clean(preferredContact),
        if (_clean(companyName) != null) 'company_name': _clean(companyName),
        if (_clean(websiteUrl) != null) 'website_url': _clean(websiteUrl),
        if (_clean(serviceInterest) != null)
          'service_interest': _clean(serviceInterest),
        if (_clean(budgetRange) != null) 'budget_range': _clean(budgetRange),
        if (_clean(projectBrief) != null) 'project_brief': _clean(projectBrief),
        if (_clean(audienceDescription) != null)
          'audience_description': _clean(audienceDescription),
        if (_clean(preferredPayoutMethod) != null)
          'preferred_payout_method': _clean(preferredPayoutMethod),
      };
      final response = await client.auth.signUp(
        email: normalizedEmail,
        password: password,
        emailRedirectTo: ApiConstants.authRedirectUrl,
        data: metadata,
      );
      final user = response.user;
      if (user == null) throw const AuthException('Unable to create account');
      await _ensureProfileForUser(user, fallbackRole: role);
      await _saveOnboardingDetails(
        user,
        role: role,
        name: name,
        phone: phone,
        city: city,
        companyName: companyName,
        websiteUrl: websiteUrl,
        serviceInterest: serviceInterest,
        budgetRange: budgetRange,
        projectBrief: projectBrief,
        preferredContact: preferredContact,
        audienceDescription: audienceDescription,
        preferredPayoutMethod: preferredPayoutMethod,
      );
      if (response.session == null) {
        throw const AuthException(
          'Check your email to confirm your account, then log in.',
        );
      }
      final authUser = await _fromSupabaseUser(user, fallbackRole: role);
      await _persist(authUser);
      await AuditService.recordLogin(
        status: 'Success',
        metadata: {'method': 'signup', 'role': role.storageValue},
      );
      await NotificationService.registerCurrentDevice();
      return authUser;
    }

    throw const AuthException('Supabase is required for signup');
  }

  Future<void> resetPassword(String email) async {
    final client = SupabaseService.client;
    if (client == null) return;
    await client.auth.resetPasswordForEmail(
      email.trim().toLowerCase(),
      redirectTo: ApiConstants.authRedirectUrl,
    );
  }

  Future<void> updatePassword(String password) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw const AuthException(
        'Reset link expired. Request a new password reset link.',
      );
    }

    await client.auth.updateUser(UserAttributes(password: password));
    await AuditService.log(
      action: 'security.password_reset_completed',
      entityType: 'profile',
      entityId: client.auth.currentUser?.id,
    );
  }

  Future<void> signInWithOAuth(OAuthProvider provider) async {
    final client = SupabaseService.client;
    if (client == null) {
      throw const AuthException('OAuth will activate after Supabase setup');
    }
    await client.auth.signInWithOAuth(provider);
  }

  Future<void> signOut() async {
    final client = SupabaseService.client;
    if (client != null) {
      await AuditService.log(action: 'auth.sign_out', entityType: 'profile');
      await client.auth.signOut();
    }

    await _clearStoredUser();
  }

  Future<void> _persist(AuthUser user) async {
    try {
      await Future.wait([
        _storage.write(key: _keyId, value: user.id),
        _storage.write(key: _keyName, value: user.name),
        _storage.write(key: _keyEmail, value: user.email),
        _storage.write(key: _keyRole, value: user.role.storageValue),
        _storage.write(key: _keyPhone, value: user.phone ?? ''),
        _storage.write(key: _keyAvatarUrl, value: user.avatarUrl ?? ''),
      ]);
    } catch (_) {}
  }

  Future<void> _clearStoredUser() async {
    try {
      await Future.wait([
        _storage.delete(key: _keyId),
        _storage.delete(key: _keyName),
        _storage.delete(key: _keyEmail),
        _storage.delete(key: _keyRole),
        _storage.delete(key: _keyPhone),
        _storage.delete(key: _keyAvatarUrl),
      ]);
    } catch (_) {}
  }

  Future<AuthUser> _fromSupabaseUser(
    User user, {
    UserRole fallbackRole = UserRole.admin,
  }) async {
    final metadata = user.userMetadata ?? {};
    var roleValue = metadata['role']?.toString();
    var name = metadata['name']?.toString();
    var phone = metadata['phone']?.toString();
    var avatarUrl = metadata['avatar_url']?.toString();
    var email = user.email ?? '';

    try {
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('full_name,email,phone,role,avatar_url')
          .eq('id', user.id)
          .maybeSingle();

      if (profile != null) {
        name = profile['full_name']?.toString() ?? name;
        email = profile['email']?.toString() ?? email;
        phone = profile['phone']?.toString() ?? phone;
        roleValue = profile['role']?.toString() ?? roleValue;
        avatarUrl = profile['avatar_url']?.toString() ?? avatarUrl;
      }
    } catch (_) {}

    return AuthUser(
      id: user.id,
      name: name == null || name.isEmpty
          ? _nameFromEmail(email, fallbackRole)
          : name,
      email: email,
      role: roleValue == null
          ? fallbackRole
          : UserRoleX.fromStorageValue(roleValue),
      phone: phone,
      avatarUrl: avatarUrl == null || avatarUrl.isEmpty ? null : avatarUrl,
    );
  }

  String _nameFromEmail(String email, UserRole role) {
    if (email.isEmpty) return role.label;
    final local = email.split('@').first;
    final words = local
        .split(RegExp(r'[._-]+'))
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}');
    final name = words.join(' ');
    return name.isEmpty ? role.label : name;
  }

  Future<void> _ensureProfileForUser(
    User user, {
    required UserRole fallbackRole,
  }) async {
    try {
      final client = Supabase.instance.client;
      final companyId = await client.rpc('current_company_id');
      final metadata = user.userMetadata ?? {};
      final metadataName = metadata['name']?.toString().trim();
      await client.from('profiles').upsert({
        'id': user.id,
        'company_id': companyId,
        'full_name': metadataName == null || metadataName.isEmpty
            ? _nameFromEmail(user.email ?? '', fallbackRole)
            : metadataName,
        'email': user.email?.trim().toLowerCase() ?? '',
        'phone': metadata['phone']?.toString(),
        'role': fallbackRole.storageValue,
        'is_active': true,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } catch (_) {}
  }

  Future<void> _saveOnboardingDetails(
    User user, {
    required UserRole role,
    required String name,
    required String phone,
    String? city,
    String? companyName,
    String? websiteUrl,
    String? serviceInterest,
    String? budgetRange,
    String? projectBrief,
    String? preferredContact,
    String? audienceDescription,
    String? preferredPayoutMethod,
  }) async {
    try {
      final client = Supabase.instance.client;
      await client
          .from('profiles')
          .update({
            'city': _clean(city),
            'preferred_contact': _clean(preferredContact),
            'onboarding_completed':
                role == UserRole.client || role == UserRole.referralPartner,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', user.id);

      if (role == UserRole.client) {
        await client
            .from('clients')
            .update({
              'name': name.trim(),
              'company_name': _clean(companyName),
              'email': user.email?.trim().toLowerCase(),
              'phone': phone.trim(),
              'country': _clean(city),
              'notes': _clean(projectBrief),
              'website_url': _clean(websiteUrl),
              'service_interest': _clean(serviceInterest),
              'budget_range': _clean(budgetRange),
              'project_brief': _clean(projectBrief),
              'preferred_contact': _clean(preferredContact),
              'onboarding_completed': true,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('profile_id', user.id);
      } else if (role == UserRole.referralPartner) {
        await client
            .from('referral_partners')
            .update({
              'city': _clean(city),
              'website_url': _clean(websiteUrl),
              'audience_description': _clean(audienceDescription),
              'preferred_payout_method': _clean(preferredPayoutMethod),
              'notes': _clean(preferredContact),
              'onboarding_completed': true,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('profile_id', user.id);
      }
    } catch (_) {}
  }

  String? _clean(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
