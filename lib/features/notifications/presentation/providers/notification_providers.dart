import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/notification_repository.dart';
import '../../domain/notification_models.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository();
});

final notificationsProvider = FutureProvider<List<KurchuNotification>>((ref) {
  return ref.watch(notificationRepositoryProvider).getNotifications();
});

final notificationPreferencesProvider =
    FutureProvider<List<NotificationPreference>>((ref) {
      return ref.watch(notificationRepositoryProvider).getPreferences();
    });
