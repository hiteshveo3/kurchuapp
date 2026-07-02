import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

import '../../../app/theme/app_colors.dart';

const notificationFilterOptions = {
  'all': 'All',
  'unread': 'Unread',
  'leads': 'Leads',
  'projects': 'Projects',
  'payments': 'Payments',
  'support': 'Support',
};

const notificationCategories = {
  'master': 'Push Notifications',
  'new_lead': 'New Lead',
  'message': 'Message',
  'project_update': 'Project Update',
  'task_assigned': 'Task Assigned',
  'invoice': 'Invoice',
  'support_ticket': 'Support Ticket',
  'referral': 'Referral',
  'commission': 'Commission',
};

class KurchuNotification {
  const KurchuNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    this.companyId,
    this.recipientId,
    this.route,
    this.readAt,
  });

  final String id;
  final String? companyId;
  final String? recipientId;
  final String title;
  final String body;
  final String type;
  final String? route;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get isUnread => readAt == null;

  IconData get icon {
    return switch (type) {
      'lead' || 'leads' || 'new_lead' => Iconsax.profile_add,
      'project' || 'projects' || 'project_update' => Iconsax.task_square,
      'task' || 'task_assigned' => Iconsax.tick_square,
      'payment' || 'payments' || 'invoice' => Iconsax.receipt_2,
      'support' || 'support_ticket' => Iconsax.message_question,
      'referral' || 'commission' => Iconsax.share,
      'message' => Iconsax.message,
      _ => Iconsax.notification,
    };
  }

  Color get iconColor {
    return switch (type) {
      'payment' ||
      'payments' ||
      'invoice' ||
      'commission' => AppColors.warningAmber,
      'support' || 'support_ticket' => AppColors.errorRed,
      'project' ||
      'projects' ||
      'project_update' ||
      'task_assigned' => AppColors.successGreen,
      _ => AppColors.primaryBlue,
    };
  }

  factory KurchuNotification.fromMap(Map<String, dynamic> map) {
    return KurchuNotification(
      id: map['id']?.toString() ?? '',
      companyId: map['company_id']?.toString(),
      recipientId: map['recipient_id']?.toString(),
      title: map['title']?.toString() ?? 'Notification',
      body: map['body']?.toString() ?? '',
      type: map['type']?.toString() ?? 'general',
      route: map['route']?.toString(),
      readAt: _dateOrNull(map['read_at']),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class NotificationPreference {
  const NotificationPreference({
    required this.category,
    required this.pushEnabled,
    required this.emailEnabled,
  });

  final String category;
  final bool pushEnabled;
  final bool emailEnabled;

  String get label => notificationCategories[category] ?? category;

  NotificationPreference copyWith({bool? pushEnabled, bool? emailEnabled}) {
    return NotificationPreference(
      category: category,
      pushEnabled: pushEnabled ?? this.pushEnabled,
      emailEnabled: emailEnabled ?? this.emailEnabled,
    );
  }

  factory NotificationPreference.fromMap(Map<String, dynamic> map) {
    return NotificationPreference(
      category: map['category']?.toString() ?? 'message',
      pushEnabled: map['push_enabled'] != false,
      emailEnabled: map['email_enabled'] == true,
    );
  }
}

DateTime? _dateOrNull(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}
