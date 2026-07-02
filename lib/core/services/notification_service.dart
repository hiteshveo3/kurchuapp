import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'supabase_service.dart';

@pragma('vm:entry-point')
Future<void> kurchuFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

abstract final class NotificationService {
  static final routeNotifier = ValueNotifier<String?>(null);

  static final _localNotifications = FlutterLocalNotificationsPlugin();
  static const _androidChannel = AndroidNotificationChannel(
    'kurchu_updates',
    'Kurchu Updates',
    description: 'Operational alerts from Kurchu',
    importance: Importance.high,
  );
  static var _initialized = false;
  static var _firebaseReady = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (_) {
      return;
    }

    FirebaseMessaging.onBackgroundMessage(
      kurchuFirebaseMessagingBackgroundHandler,
    );

    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (_) {}

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (response) {
        _openRoute(response.payload);
      },
    );

    final androidNotifications = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidNotifications?.createNotificationChannel(_androidChannel);
    await androidNotifications?.requestNotificationsPermission();

    FirebaseMessaging.onMessage.listen(_showForegroundNotification);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteMessageTap);

    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) _handleRemoteMessageTap(initialMessage);

    await _persistDeviceToken();
    FirebaseMessaging.instance.onTokenRefresh.listen((_) {
      unawaited(_persistDeviceToken());
    });
  }

  static void clearPendingRoute() {
    routeNotifier.value = null;
  }

  static Future<void> registerCurrentDevice() async {
    if (!_firebaseReady) return;
    await _persistDeviceToken();
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString();
    final body = notification?.body ?? message.data['body']?.toString();
    if (title == null || title.isEmpty) return;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'kurchu_updates',
        'Kurchu Updates',
        channelDescription: 'Operational alerts from Kurchu',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    );

    await _localNotifications.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: details,
      payload: _routeFromData(message.data),
    );
  }

  static void _handleRemoteMessageTap(RemoteMessage message) {
    _openRoute(_routeFromData(message.data));
  }

  static void _openRoute(String? route) {
    if (route == null || route.isEmpty || !route.startsWith('/')) return;
    routeNotifier.value = route;
  }

  static String? _routeFromData(Map<String, dynamic> data) {
    return data['route']?.toString() ??
        data['navigate_to']?.toString() ??
        data['path']?.toString();
  }

  static Future<void> _persistDeviceToken() async {
    final client = SupabaseService.client;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;

      await client.from('notification_devices').upsert({
        'profile_id': userId,
        'platform': defaultTargetPlatform.name,
        'fcm_token': token,
        'last_seen_at': DateTime.now().toIso8601String(),
      }, onConflict: 'profile_id,fcm_token');
    } catch (_) {}
  }
}
