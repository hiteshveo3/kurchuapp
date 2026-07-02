import '../../../core/services/supabase_service.dart';
import '../domain/notification_models.dart';

class NotificationRepository {
  static const _timeout = Duration(seconds: 8);

  Future<List<KurchuNotification>> getNotifications() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    try {
      final rows = await client
          .from('notifications')
          .select()
          .order('created_at', ascending: false)
          .timeout(_timeout);
      return rows
          .map(
            (row) => KurchuNotification.fromMap(Map<String, dynamic>.from(row)),
          )
          .where((item) => item.id.isNotEmpty)
          .toList();
    } catch (error) {
      throw StateError('Notifications could not load: $error');
    }
  }

  Future<void> markRead(String id) async {
    final now = DateTime.now();
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    try {
      await client
          .from('notifications')
          .update({'read_at': now.toIso8601String()})
          .eq('id', id)
          .timeout(_timeout);
    } catch (error) {
      throw StateError('Notification could not be marked read: $error');
    }
  }

  Future<void> markAllRead() async {
    final now = DateTime.now();
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    try {
      await client
          .from('notifications')
          .update({'read_at': now.toIso8601String()})
          .filter('read_at', 'is', null)
          .timeout(_timeout);
    } catch (error) {
      throw StateError('Notifications could not be marked read: $error');
    }
  }

  Future<List<NotificationPreference>> getPreferences() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      return _mergePreferences(const []);
    }

    try {
      final rows = await client
          .from('notification_settings')
          .select()
          .order('category', ascending: true)
          .timeout(_timeout);
      final remote = rows
          .map(
            (row) =>
                NotificationPreference.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList();
      return _mergePreferences(remote);
    } catch (error) {
      throw StateError('Notification settings could not load: $error');
    }
  }

  Future<void> updatePreference(NotificationPreference preference) async {
    final client = SupabaseService.client;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) {
      throw StateError('Please log in before changing notifications.');
    }

    try {
      await client
          .from('notification_settings')
          .upsert({
            'profile_id': userId,
            'category': preference.category,
            'push_enabled': preference.pushEnabled,
            'email_enabled': preference.emailEnabled,
            'updated_at': DateTime.now().toIso8601String(),
          }, onConflict: 'profile_id,category')
          .timeout(_timeout);
    } catch (error) {
      throw StateError('Notification setting could not update: $error');
    }
  }

  List<NotificationPreference> _mergePreferences(
    List<NotificationPreference> rows,
  ) {
    final byCategory = {for (final row in rows) row.category: row};
    return [
      for (final category in notificationCategories.keys)
        byCategory[category] ??
            NotificationPreference(
              category: category,
              pushEnabled: true,
              emailEnabled: false,
            ),
    ];
  }
}
