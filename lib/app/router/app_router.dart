import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'route_guards.dart';
import '../../core/widgets/k_error_state.dart';
import '../../features/ai_center/presentation/screens/ai_center_screens.dart';
import '../../features/analytics/presentation/screens/analytics_screens.dart';
import '../../features/auth/presentation/providers/auth_controller.dart';
import '../../features/auth/presentation/screens/auth_screens.dart';
import '../../features/bookings/presentation/screens/booking_screens.dart';
import '../../features/contracts/presentation/screens/contract_screens.dart';
import '../../features/dashboard/presentation/screens/dashboard_screens.dart';
import '../../features/files/presentation/screens/file_screens.dart';
import '../../features/leads/presentation/screens/crm_screens.dart';
import '../../features/learning/presentation/screens/learning_screens.dart';
import '../../features/messages/presentation/screens/message_screens.dart';
import '../../features/notifications/presentation/screens/notification_screens.dart';
import '../../features/payments/presentation/screens/crypto_payment_screen.dart';
import '../../features/payments/presentation/screens/invoice_screens.dart';
import '../../features/projects/presentation/screens/project_screens.dart';
import '../../features/proposals/presentation/screens/proposal_screens.dart';
import '../../features/referrals/presentation/screens/referral_screens.dart';
import '../../features/settings/presentation/screens/settings_screens.dart';
import '../../features/services/presentation/screens/service_screens.dart';
import '../../features/support/presentation/screens/support_screens.dart';
import '../../features/team/presentation/screens/team_management_screens.dart';
import '../../features/tasks/presentation/screens/task_screens.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.read(authControllerProvider);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: auth,
    redirect: (context, state) {
      final path = state.uri.path;
      final isPublicPath = _isPublicPath(path);
      final authState = auth.state;

      if (authState.isChecking) return null;

      if (!authState.isAuthenticated) {
        if (path == '/') return '/onboarding';
        return isPublicPath ? null : '/login';
      }

      if (authState.isPasswordRecovery) {
        return path == '/reset-password' ? null : '/reset-password';
      }

      final user = authState.user!;
      if (isPublicPath) return user.role.dashboardRoute;

      if (!RouteGuards.canAccess(path: path, role: user.role)) {
        return user.role.dashboardRoute;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) =>
            const Scaffold(backgroundColor: Colors.white),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => const SetNewPasswordScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: '/admin/dashboard',
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: AdminDashboardScreen()),
      ),
      GoRoute(
        path: '/sales',
        builder: (context, state) => const SalesDashboardScreen(),
      ),
      GoRoute(
        path: '/sales/dashboard',
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: SalesDashboardScreen()),
      ),
      GoRoute(
        path: '/client',
        builder: (context, state) => const ClientDashboardScreen(),
      ),
      GoRoute(
        path: '/client/dashboard',
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: ClientDashboardScreen()),
      ),
      GoRoute(
        path: '/partner',
        builder: (context, state) => const PartnerDashboardScreen(),
      ),
      GoRoute(
        path: '/partner/dashboard',
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: PartnerDashboardScreen()),
      ),
      GoRoute(
        path: '/team',
        builder: (context, state) => const TeamDashboardScreen(),
      ),
      GoRoute(
        path: '/team/dashboard',
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: TeamDashboardScreen()),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsMenuScreen(),
      ),
      GoRoute(
        path: '/leads/new',
        builder: (context, state) => const AddLeadScreen(),
      ),
      GoRoute(
        path: '/leads/pipeline',
        builder: (context, state) => const LeadPipelineScreen(),
      ),
      GoRoute(
        path: '/leads/:id/follow-up',
        builder: (context, state) =>
            FollowUpScreen(leadId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/leads/:id',
        builder: (context, state) =>
            LeadDetailScreen(leadId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/leads',
        builder: (context, state) => const LeadsListScreen(),
      ),
      GoRoute(
        path: '/clients/:id/edit',
        builder: (context, state) =>
            ClientProfileEditScreen(clientId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/clients/:id',
        builder: (context, state) =>
            ClientDetailScreen(clientId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/clients',
        builder: (context, state) => const ClientsListScreen(),
      ),
      GoRoute(
        path: '/projects/new',
        builder: (context, state) => const CreateProjectScreen(),
      ),
      GoRoute(
        path: '/projects/:id/milestones',
        builder: (context, state) =>
            MilestonesScreen(projectId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/projects/:id/timeline',
        builder: (context, state) =>
            ProjectTimelineScreen(projectId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/projects/:id',
        builder: (context, state) =>
            ProjectDetailScreen(projectId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/projects',
        builder: (context, state) => const ProjectsListScreen(),
      ),
      GoRoute(
        path: '/tasks/new',
        builder: (context, state) => CreateTaskScreen(
          initialProjectId: state.uri.queryParameters['projectId'],
        ),
      ),
      GoRoute(
        path: '/tasks/:id',
        builder: (context, state) =>
            TaskDetailScreen(taskId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/tasks',
        builder: (context, state) => const TasksListScreen(),
      ),
      GoRoute(
        path: '/messages/new',
        builder: (context, state) => const NewConversationScreen(),
      ),
      GoRoute(
        path: '/messages/team/:channelId',
        builder: (context, state) => InternalChatScreen(
          channelId: state.pathParameters['channelId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/messages/:conversationId',
        builder: (context, state) => ChatScreen(
          conversationId: state.pathParameters['conversationId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/messages',
        builder: (context, state) => const MessagesInboxScreen(),
      ),
      GoRoute(
        path: '/support/new',
        builder: (context, state) => const CreateTicketScreen(),
      ),
      GoRoute(
        path: '/support/knowledge/articles/:id',
        builder: (context, state) =>
            ArticleDetailScreen(articleId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/support/knowledge',
        builder: (context, state) => const KnowledgeBaseScreen(),
      ),
      GoRoute(
        path: '/support/:id',
        builder: (context, state) =>
            TicketDetailScreen(ticketId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/support',
        builder: (context, state) => const SupportTicketsListScreen(),
      ),
      GoRoute(
        path: '/referrals/link',
        builder: (context, state) => const ReferralLinkScreen(),
      ),
      GoRoute(
        path: '/referrals/leads',
        builder: (context, state) => const ReferredLeadsScreen(),
      ),
      GoRoute(
        path: '/referrals/wallet',
        builder: (context, state) => const CommissionWalletScreen(),
      ),
      GoRoute(
        path: '/referrals/withdraw',
        builder: (context, state) => const WithdrawalRequestScreen(),
      ),
      GoRoute(
        path: '/referrals',
        builder: (context, state) => const ReferralDashboardScreen(),
      ),
      GoRoute(
        path: '/invoices/new',
        builder: (context, state) => const CreateInvoiceScreen(),
      ),
      GoRoute(
        path: '/invoices/:id/payment',
        builder: (context, state) =>
            RecordPaymentScreen(invoiceId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/invoices/:id/crypto-payment',
        builder: (context, state) =>
            CryptoPaymentScreen(invoiceId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/invoices/:id',
        builder: (context, state) =>
            InvoiceDetailScreen(invoiceId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/invoices',
        builder: (context, state) => const InvoicesListScreen(),
      ),
      GoRoute(
        path: '/files/upload',
        builder: (context, state) => const UploadFileScreen(),
      ),
      GoRoute(
        path: '/files/:id',
        builder: (context, state) =>
            FileDetailScreen(fileId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(path: '/files', builder: (context, state) => const FilesScreen()),
      GoRoute(
        path: '/proposals/new',
        builder: (context, state) => const CreateProposalScreen(),
      ),
      GoRoute(
        path: '/proposals/:id',
        builder: (context, state) =>
            ProposalDetailScreen(proposalId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/proposals',
        builder: (context, state) => const ProposalsListScreen(),
      ),
      GoRoute(
        path: '/contracts/:id',
        builder: (context, state) =>
            ContractDetailScreen(contractId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/contracts',
        builder: (context, state) => const ContractsListScreen(),
      ),
      GoRoute(
        path: '/learning/videos/:id',
        builder: (context, state) =>
            VideoGuideScreen(guideId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/learning/articles/:id',
        builder: (context, state) =>
            LearningArticleScreen(articleId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/learning',
        builder: (context, state) => const LearningHomeScreen(),
      ),
      GoRoute(
        path: '/ai/assistant',
        builder: (context, state) => const AiAssistantScreen(),
      ),
      GoRoute(
        path: '/ai/automations',
        builder: (context, state) => const AiAutomationsScreen(),
      ),
      GoRoute(
        path: '/ai',
        builder: (context, state) => const AiDashboardScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/settings/notifications',
        builder: (context, state) => const NotificationSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/profile',
        builder: (context, state) => const ProfileSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/company',
        builder: (context, state) => const CompanySettingsScreen(),
      ),
      GoRoute(
        path: '/settings/app',
        builder: (context, state) => const AppSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/security',
        builder: (context, state) => const SecuritySettingsScreen(),
      ),
      GoRoute(
        path: '/team-management/new',
        builder: (context, state) => const AddTeamMemberScreen(),
      ),
      GoRoute(
        path: '/team-management/roles',
        builder: (context, state) => const RolesPermissionsScreen(),
      ),
      GoRoute(
        path: '/team-management/:id',
        builder: (context, state) =>
            TeamMemberDetailScreen(memberId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/team-management',
        builder: (context, state) => const TeamMembersScreen(),
      ),
      GoRoute(
        path: '/payments/crypto/success',
        builder: (context, state) => PaymentResultScreen.success(
          invoiceId: state.uri.queryParameters['invoice_id'],
        ),
      ),
      GoRoute(
        path: '/payments/crypto/cancel',
        builder: (context, state) => PaymentResultScreen.cancel(
          invoiceId: state.uri.queryParameters['invoice_id'],
        ),
      ),
      GoRoute(
        path: '/analytics/sales',
        builder: (context, state) => const SalesAnalyticsScreen(),
      ),
      GoRoute(
        path: '/analytics/referrals',
        builder: (context, state) => const ReferralAnalyticsScreen(),
      ),
      GoRoute(
        path: '/analytics/projects',
        builder: (context, state) => const ProjectAnalyticsScreen(),
      ),
      GoRoute(
        path: '/analytics',
        builder: (context, state) => const BusinessOverviewScreen(),
      ),
      GoRoute(
        path: '/services/:id/packages',
        builder: (context, state) =>
            PackageSelectionScreen(serviceId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/services/:id/requirements',
        builder: (context, state) => RequirementFormScreen(
          serviceId: state.pathParameters['id'] ?? '',
          selectedPackageId: state.uri.queryParameters['package'],
        ),
      ),
      GoRoute(
        path: '/services/:id',
        builder: (context, state) =>
            ServiceDetailScreen(serviceId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/services',
        builder: (context, state) => const ServicesListScreen(),
      ),
      GoRoute(
        path: '/bookings/new',
        builder: (context, state) => BookConsultationScreen(
          serviceId: state.uri.queryParameters['serviceId'],
        ),
      ),
      GoRoute(
        path: '/bookings/:id/confirmation',
        builder: (context, state) => BookingConfirmationScreen(
          bookingId: state.pathParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: '/bookings',
        builder: (context, state) => const MyBookingsScreen(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: KErrorState(
        message: state.error?.toString() ?? 'This screen is not available',
        onRetry: () => context.go('/'),
      ),
    ),
  );
});

const _publicPaths = {
  '/',
  '/onboarding',
  '/login',
  '/register',
  '/forgot-password',
  '/reset-password',
};

bool _isPublicPath(String path) {
  return _publicPaths.contains(path) ||
      path == '/services' ||
      path.startsWith('/services/') ||
      path == '/bookings/new' ||
      path.startsWith('/bookings/') && path.endsWith('/confirmation');
}
