import 'supabase_service.dart';

abstract final class AuditService {
  static Future<void> log({
    required String action,
    String? entityType,
    String? entityId,
    Map<String, dynamic> metadata = const {},
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    try {
      await client.rpc(
        'record_audit_log',
        params: {
          'p_action': action,
          'p_entity_type': _emptyToNull(entityType),
          'p_entity_id': _uuidOrNull(entityId),
          'p_metadata': metadata,
        },
      );
    } catch (_) {
      try {
        final companyId = await client.rpc('current_company_id');
        await client.from('audit_logs').insert({
          'company_id': companyId,
          'profile_id': client.auth.currentUser?.id,
          'action': action,
          'entity_type': _emptyToNull(entityType),
          'entity_id': _uuidOrNull(entityId),
          'metadata': metadata,
        });
      } catch (_) {}
    }
  }

  static Future<void> recordLogin({
    required String status,
    String device = 'Kurchu Android app',
    String location = 'Unknown',
    Map<String, dynamic> metadata = const {},
  }) async {
    final client = SupabaseService.client;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return;

    try {
      await client.from('login_events').insert({
        'profile_id': userId,
        'device': device,
        'location': location,
        'status': status,
        'metadata': metadata,
      });
    } catch (_) {}
  }

  static String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  static String? _uuidOrNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final uuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      caseSensitive: false,
    );
    return uuid.hasMatch(trimmed) ? trimmed : null;
  }
}
