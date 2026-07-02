import 'supabase_service.dart';

abstract final class InAppNotificationService {
  static Future<void> notifyRoles({
    required String type,
    required String title,
    required String body,
    required String route,
    required List<String> roles,
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    try {
      await client.rpc(
        'kurchu_notify_roles',
        params: {
          'notification_type': type,
          'notification_title': title,
          'notification_body': body,
          'notification_route': route,
          'target_roles': roles,
        },
      );
    } catch (_) {}
  }

  static Future<void> notifyUser({
    required String profileId,
    required String type,
    required String title,
    required String body,
    required String route,
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;
    if (profileId == client.auth.currentUser?.id) return;

    try {
      await client.rpc(
        'kurchu_create_notification',
        params: {
          'target_profile_id': profileId,
          'notification_type': type,
          'notification_title': title,
          'notification_body': body,
          'notification_route': route,
        },
      );
    } catch (_) {}
  }

  static Future<void> notifyConversationParticipants({
    required String conversationId,
    required String title,
    required String body,
  }) async {
    final client = SupabaseService.client;
    final currentUserId = client?.auth.currentUser?.id;
    if (client == null || currentUserId == null) return;

    try {
      final rows = await client
          .from('conversation_participants')
          .select('profile_id')
          .eq('conversation_id', conversationId);
      for (final row in rows) {
        final profileId = row['profile_id']?.toString();
        if (profileId == null || profileId == currentUserId) continue;
        await notifyUser(
          profileId: profileId,
          type: 'message',
          title: title,
          body: body,
          route: '/messages/$conversationId',
        );
      }
    } catch (_) {}
  }

  static Future<String?> profileIdForClient(String clientId) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    try {
      final row = await client
          .from('clients')
          .select('profile_id')
          .eq('id', clientId)
          .maybeSingle();
      return row?['profile_id']?.toString();
    } catch (_) {
      return null;
    }
  }
}
