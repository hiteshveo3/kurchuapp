import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../../../core/services/audit_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../auth/domain/auth_user.dart';
import '../domain/settings_models.dart';

class SettingsRepository {
  SettingsRepository({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _companyPrefix = 'settings_company_';
  static const _appPrefix = 'settings_app_';

  Future<ProfileSettings> getProfile(AuthUser user) async {
    final client = SupabaseService.client;
    final currentUser = client?.auth.currentUser;
    if (client != null &&
        currentUser != null &&
        !user.id.startsWith('preview-')) {
      try {
        final row = await client
            .from('profiles')
            .select('full_name,email,phone,avatar_url')
            .eq('id', user.id)
            .maybeSingle();
        if (row != null) {
          return ProfileSettings.fromMap(
            Map<String, dynamic>.from(row),
            fallback: user,
          );
        }
      } catch (_) {}
    }

    return ProfileSettings.fromUser(user);
  }

  Future<void> saveProfile({
    required AuthUser user,
    required ProfileSettings profile,
  }) async {
    final client = SupabaseService.client;
    final currentUser = client?.auth.currentUser;
    if (client != null &&
        currentUser != null &&
        !user.id.startsWith('preview-')) {
      try {
        await client
            .from('profiles')
            .update({
              'full_name': profile.name.trim(),
              'email': profile.email.trim().toLowerCase(),
              'phone': _emptyToNull(profile.phone),
              if (profile.avatarUrl != null) 'avatar_url': profile.avatarUrl,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', user.id);
      } catch (_) {}

      try {
        await client.auth.updateUser(
          UserAttributes(
            data: {
              'name': profile.name.trim(),
              'phone': profile.phone?.trim(),
              if (profile.avatarUrl != null) 'avatar_url': profile.avatarUrl,
            },
          ),
        );
      } catch (_) {}

      await AuditService.log(
        action: 'profile.update',
        entityType: 'profile',
        entityId: user.id,
      );
    }
  }

  Future<String> uploadProfileAvatar({
    required AuthUser user,
    required XFile file,
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw const AuthException('Please log in before uploading a photo.');
    }

    final result = await StorageService.uploadAvatar(
      userId: user.id,
      file: file,
    );
    await client
        .from('profiles')
        .update({
          'avatar_url': result.url,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', user.id);
    await client.auth.updateUser(
      UserAttributes(data: {'avatar_url': result.url}),
    );
    await AuditService.log(
      action: 'profile.avatar_uploaded',
      entityType: 'profile',
      entityId: user.id,
    );
    return result.url;
  }

  Future<CompanySettings> getCompanySettings() async {
    final client = SupabaseService.client;
    if (client != null && client.auth.currentUser != null) {
      try {
        final companyId = await client.rpc('current_company_id');
        final row = await client
            .from('companies')
            .select()
            .eq('id', companyId)
            .maybeSingle();
        if (row != null) return CompanySettings.fromMap(row);
      } catch (_) {}
    }

    final defaults = CompanySettings.defaults.toStorage();
    return CompanySettings.fromStorage({
      for (final key in defaults.keys)
        key: await _storage.read(key: '$_companyPrefix$key') ?? defaults[key]!,
    });
  }

  Future<void> saveCompanySettings(CompanySettings settings) async {
    final client = SupabaseService.client;
    if (client != null && client.auth.currentUser != null) {
      try {
        final companyId = await client.rpc('current_company_id');
        await client
            .from('companies')
            .update(settings.toSupabasePayload())
            .eq('id', companyId);
        await AuditService.log(
          action: 'company_settings.update',
          entityType: 'company',
          entityId: companyId?.toString(),
          metadata: {
            'currency': settings.currency,
            'timezone': settings.timezone,
          },
        );
      } catch (_) {}
    }

    await _writeValues(_companyPrefix, settings.toStorage());
  }

  Future<AppSettings> getAppSettings() async {
    final defaults = AppSettings.defaults.toStorage();
    return AppSettings.fromStorage({
      for (final key in defaults.keys)
        key: await _storage.read(key: '$_appPrefix$key') ?? defaults[key]!,
    });
  }

  Future<void> saveAppSettings(AppSettings settings) async {
    await _writeValues(_appPrefix, settings.toStorage());
  }

  Future<SecuritySettings> getSecuritySettings() async {
    final now = DateTime.now();
    final loginHistory = await _loginHistoryFromSupabase();

    return SecuritySettings(
      twoFactorEnabled: false,
      sessions: [
        DeviceSession(
          id: 'current-device',
          device: 'Android phone',
          location: 'Karachi, PK',
          lastActiveAt: now,
          isCurrent: true,
        ),
        DeviceSession(
          id: 'backup-browser',
          device: 'Chrome on Windows',
          location: 'Karachi, PK',
          lastActiveAt: now.subtract(const Duration(days: 1, hours: 3)),
        ),
      ],
      loginHistory: [
        if (loginHistory.isNotEmpty)
          ...loginHistory
        else ...[
          LoginHistoryEntry(
            device: 'Android phone',
            location: 'Karachi, PK',
            loggedInAt: now,
            status: 'Success',
          ),
          LoginHistoryEntry(
            device: 'Chrome on Windows',
            location: 'Karachi, PK',
            loggedInAt: now.subtract(const Duration(days: 1, hours: 3)),
            status: 'Success',
          ),
          LoginHistoryEntry(
            device: 'Android phone',
            location: 'Karachi, PK',
            loggedInAt: now.subtract(const Duration(days: 3, hours: 7)),
            status: 'Success',
          ),
        ],
      ],
    );
  }

  Future<void> setTwoFactorEnabled(bool enabled) async {
    await AuditService.log(
      action: 'security.2fa_requested',
      entityType: 'profile',
    );
  }

  Future<void> changePassword(String newPassword) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw const AuthException('Please log in before changing password.');
    }

    await client.auth.updateUser(UserAttributes(password: newPassword));
    await AuditService.log(
      action: 'security.password_changed',
      entityType: 'profile',
    );
  }

  Future<void> revokeSession(String id) async {
    if (id == 'current-device') return;
    await AuditService.log(
      action: 'security.session_revoke_requested',
      entityType: 'session',
      entityId: id,
    );
  }

  Future<List<LoginHistoryEntry>> _loginHistoryFromSupabase() async {
    final client = SupabaseService.client;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return const [];

    try {
      final rows = await client
          .from('login_events')
          .select('device,location,status,created_at')
          .eq('profile_id', userId)
          .order('created_at', ascending: false)
          .limit(10);
      return rows
          .map(
            (row) => LoginHistoryEntry(
              device: row['device']?.toString() ?? 'Kurchu app',
              location: row['location']?.toString() ?? 'Unknown',
              loggedInAt:
                  DateTime.tryParse(row['created_at']?.toString() ?? '') ??
                  DateTime.now(),
              status: row['status']?.toString() ?? 'Success',
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeValues(String prefix, Map<String, String> values) async {
    await Future.wait([
      for (final entry in values.entries)
        _storage.write(key: '$prefix${entry.key}', value: entry.value),
    ]);
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
