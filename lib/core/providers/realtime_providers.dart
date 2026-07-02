import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/ai_center/presentation/providers/ai_center_providers.dart';
import '../../features/analytics/presentation/providers/analytics_providers.dart';
import '../../features/auth/presentation/providers/auth_controller.dart';
import '../../features/bookings/presentation/providers/booking_providers.dart';
import '../../features/dashboard/presentation/providers/dashboard_providers.dart';
import '../../features/files/presentation/providers/file_providers.dart';
import '../../features/leads/presentation/providers/crm_providers.dart';
import '../../features/messages/presentation/providers/messages_providers.dart';
import '../../features/notifications/presentation/providers/notification_providers.dart';
import '../../features/payments/presentation/providers/invoice_providers.dart';
import '../../features/projects/presentation/providers/delivery_providers.dart';
import '../../features/referrals/presentation/providers/referral_providers.dart';
import '../../features/services/presentation/providers/service_providers.dart';
import '../../features/support/presentation/providers/support_providers.dart';
import '../../features/team/presentation/providers/team_providers.dart';
import '../services/supabase_service.dart';

final appRealtimeProvider = Provider<void>((ref) {
  final authState = ref.watch(authControllerProvider).state;
  final user = authState.user;
  final client = SupabaseService.client;

  if (!authState.isAuthenticated ||
      user == null ||
      user.id.startsWith('preview-') ||
      client == null) {
    return;
  }

  final channel = client.channel('kurchu-app-live-${user.id}');

  for (final table in _realtimeTables) {
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: table,
      callback: (_) => _invalidateForTable(ref, table),
    );
  }

  channel.subscribe();
  ref.onDispose(() {
    client.removeChannel(channel);
  });
});

const _realtimeTables = [
  'notifications',
  'messages',
  'conversation_participants',
  'support_tickets',
  'ticket_messages',
  'projects',
  'milestones',
  'tasks',
  'leads',
  'clients',
  'invoices',
  'payments',
  'crypto_payments',
  'files',
  'referrals',
  'commissions',
  'withdrawal_requests',
  'services',
  'service_packages',
  'bookings',
  'team_invites',
  'role_permissions',
  'ai_chat_messages',
  'ai_pending_drafts',
  'ai_automation_logs',
];

void _invalidateForTable(Ref ref, String table) {
  switch (table) {
    case 'notifications':
      ref.invalidate(notificationsProvider);
      ref.invalidate(notificationPreferencesProvider);
      break;
    case 'messages':
    case 'conversation_participants':
      ref.invalidate(conversationsProvider);
      ref.invalidate(conversationMessagesProvider);
      break;
    case 'support_tickets':
    case 'ticket_messages':
      ref.invalidate(supportTicketsProvider);
      ref.invalidate(supportTicketBundleProvider);
      ref.invalidate(ticketMessagesProvider);
      break;
    case 'projects':
    case 'milestones':
      ref.invalidate(projectsProvider);
      ref.invalidate(projectBundleProvider);
      ref.invalidate(adminDashboardProvider);
      ref.invalidate(clientDashboardProvider);
      ref.invalidate(teamDashboardProvider);
      break;
    case 'tasks':
      ref.invalidate(tasksProvider);
      ref.invalidate(projectTasksProvider);
      ref.invalidate(teamDashboardProvider);
      break;
    case 'leads':
    case 'clients':
      ref.invalidate(leadsProvider);
      ref.invalidate(clientsProvider);
      ref.invalidate(adminDashboardProvider);
      ref.invalidate(aiDashboardProvider);
      break;
    case 'invoices':
    case 'payments':
    case 'crypto_payments':
      ref.invalidate(invoicesProvider);
      ref.invalidate(invoiceBundleProvider);
      ref.invalidate(invoicePaymentsProvider);
      ref.invalidate(clientDashboardProvider);
      break;
    case 'files':
      ref.invalidate(filesProvider);
      break;
    case 'referrals':
    case 'commissions':
    case 'withdrawal_requests':
      ref.invalidate(referralOverviewProvider);
      ref.invalidate(referredLeadsProvider);
      ref.invalidate(commissionWalletProvider);
      ref.invalidate(commissionTransactionsProvider);
      ref.invalidate(withdrawalRequestsProvider);
      ref.invalidate(partnerDashboardProvider);
      break;
    case 'services':
    case 'service_packages':
      ref.invalidate(servicesProvider);
      break;
    case 'bookings':
      ref.invalidate(bookingsProvider);
      ref.invalidate(clientDashboardProvider);
      break;
    case 'team_invites':
    case 'role_permissions':
      ref.invalidate(teamMembersProvider);
      ref.invalidate(rolePermissionsProvider);
      break;
    case 'ai_chat_messages':
    case 'ai_pending_drafts':
    case 'ai_automation_logs':
      ref.invalidate(aiDashboardProvider);
      ref.invalidate(aiChatMessagesProvider);
      break;
  }

  ref.invalidate(businessOverviewProvider);
  ref.invalidate(salesAnalyticsProvider);
  ref.invalidate(referralAnalyticsProvider);
  ref.invalidate(projectAnalyticsProvider);
}
