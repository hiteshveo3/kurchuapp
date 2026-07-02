import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../domain/notification_models.dart';
import '../providers/notification_providers.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  var _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final notifications = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: KAppBar(
        title: 'Notifications',
        actions: [
          TextButton(
            onPressed: _markAllRead,
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: notifications.when(
        data: (items) {
          final filtered = _filterNotifications(items);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(notificationsProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _NotificationFilter(
                  value: _filter,
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  const KEmptyState(
                    icon: Iconsax.notification,
                    title: 'No notifications',
                    subtitle: 'New updates will appear here.',
                  )
                else
                  for (final item in filtered) ...[
                    _NotificationCard(
                      notification: item,
                      onTap: () => _openNotification(item),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _NotificationLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Notifications could not load',
          onRetry: () => ref.invalidate(notificationsProvider),
        ),
      ),
    );
  }

  List<KurchuNotification> _filterNotifications(
    List<KurchuNotification> notifications,
  ) {
    return notifications.where((item) {
      return switch (_filter) {
        'unread' => item.isUnread,
        'leads' => {'lead', 'leads', 'new_lead'}.contains(item.type),
        'projects' => {
          'project',
          'projects',
          'project_update',
          'task',
          'task_assigned',
        }.contains(item.type),
        'payments' => {
          'payment',
          'payments',
          'invoice',
          'commission',
        }.contains(item.type),
        'support' => {'support', 'support_ticket'}.contains(item.type),
        _ => true,
      };
    }).toList();
  }

  Future<void> _markAllRead() async {
    await ref.read(notificationRepositoryProvider).markAllRead();
    ref.invalidate(notificationsProvider);
  }

  Future<void> _openNotification(KurchuNotification notification) async {
    if (notification.isUnread) {
      await ref.read(notificationRepositoryProvider).markRead(notification.id);
      ref.invalidate(notificationsProvider);
    }

    final route = notification.route;
    if (route != null && route.isNotEmpty && mounted) {
      context.push(route);
    }
  }
}

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(notificationPreferencesProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Notification Settings', showBack: true),
      body: preferences.when(
        data: (items) {
          final master = items.firstWhere(
            (item) => item.category == 'master',
            orElse: () => const NotificationPreference(
              category: 'master',
              pushEnabled: true,
              emailEnabled: false,
            ),
          );
          final categories = items
              .where((item) => item.category != 'master')
              .toList(growable: false);

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _PreferenceSwitch(
                title: master.label,
                subtitle: 'Master push notification toggle',
                value: master.pushEnabled,
                icon: Iconsax.notification,
                onChanged: (value) =>
                    _update(ref, master.copyWith(pushEnabled: value)),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('By Category', style: AppTypography.subtitle),
              const SizedBox(height: AppSpacing.sm),
              for (final item in categories) ...[
                _PreferenceSwitch(
                  title: item.label,
                  subtitle: 'Push notification',
                  value: item.pushEnabled,
                  icon: _categoryIcon(item.category),
                  onChanged: (value) =>
                      _update(ref, item.copyWith(pushEnabled: value)),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.md),
              Text('Email Notifications', style: AppTypography.subtitle),
              const SizedBox(height: AppSpacing.sm),
              for (final item in categories) ...[
                _PreferenceSwitch(
                  title: item.label,
                  subtitle: 'Email notification',
                  value: item.emailEnabled,
                  icon: Iconsax.sms,
                  onChanged: (value) =>
                      _update(ref, item.copyWith(emailEnabled: value)),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          );
        },
        loading: () => const _NotificationLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Notification settings could not load',
          onRetry: () => ref.invalidate(notificationPreferencesProvider),
        ),
      ),
    );
  }

  Future<void> _update(WidgetRef ref, NotificationPreference preference) async {
    await ref.read(notificationRepositoryProvider).updatePreference(preference);
    ref.invalidate(notificationPreferencesProvider);
  }

  IconData _categoryIcon(String category) {
    return switch (category) {
      'new_lead' => Iconsax.profile_add,
      'message' => Iconsax.message,
      'project_update' || 'task_assigned' => Iconsax.task_square,
      'invoice' || 'commission' => Iconsax.receipt_2,
      'support_ticket' => Iconsax.message_question,
      'referral' => Iconsax.share,
      _ => Iconsax.notification,
    };
  }
}

class _NotificationFilter extends StatelessWidget {
  const _NotificationFilter({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in notificationFilterOptions.entries) ...[
            ChoiceChip(
              label: Text(entry.value),
              selected: value == entry.key,
              onSelected: (_) => onChanged(entry.key),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final KurchuNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        color: notification.isUnread ? AppColors.white : AppColors.lightGray,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.borderGray),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (notification.isUnread)
              Container(width: 3, color: AppColors.primaryBlue),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Icon(
                      notification.icon,
                      size: 22,
                      color: notification.iconColor,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            notification.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body.copyWith(
                              fontWeight: notification.isUnread
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            notification.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            timeago.format(notification.createdAt),
                            style: AppTypography.micro,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        onTap: onTap,
        child: card,
      ),
    );
  }
}

class _PreferenceSwitch extends StatelessWidget {
  const _PreferenceSwitch({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.icon,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final IconData icon;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primaryBlue),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.body),
                Text(subtitle, style: AppTypography.caption),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _NotificationLoadingList extends StatelessWidget {
  const _NotificationLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        KShimmer(child: SizedBox(height: 72, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 92, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 92, width: double.infinity)),
      ],
    );
  }
}
