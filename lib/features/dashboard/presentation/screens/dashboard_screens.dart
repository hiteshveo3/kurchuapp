import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/router/route_guards.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_avatar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_bottom_nav_bar.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../domain/dashboard_models.dart';
import '../providers/dashboard_providers.dart';
import '../../../auth/presentation/providers/auth_controller.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(adminDashboardProvider);

    return _DashboardScaffold(
      title: 'Admin Dashboard',
      greeting: 'Good morning',
      currentIndex: 0,
      navRole: UserRole.admin,
      child: dashboard.when(
        data: (data) => _AdminDashboardBody(data: data),
        loading: () => const _DashboardLoading(),
        error: (_, _) => const KErrorState(message: 'Dashboard could not load'),
      ),
    );
  }
}

class SalesDashboardScreen extends ConsumerWidget {
  const SalesDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(adminDashboardProvider);

    return _DashboardScaffold(
      title: 'Sales Dashboard',
      greeting: 'Good morning',
      currentIndex: 0,
      navRole: UserRole.salesAgent,
      child: dashboard.when(
        data: (data) => _SalesDashboardBody(data: data),
        loading: () => const _DashboardLoading(),
        error: (_, _) => const KErrorState(message: 'Dashboard could not load'),
      ),
    );
  }
}

class ClientDashboardScreen extends ConsumerWidget {
  const ClientDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(clientDashboardProvider);

    return _DashboardScaffold(
      title: 'Client Dashboard',
      greeting: 'Hello',
      currentIndex: 0,
      navRole: UserRole.client,
      child: dashboard.when(
        data: (data) => _ClientDashboardBody(data: data),
        loading: () => const _DashboardLoading(),
        error: (_, _) => const KErrorState(message: 'Dashboard could not load'),
      ),
    );
  }
}

class PartnerDashboardScreen extends ConsumerWidget {
  const PartnerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(partnerDashboardProvider);

    return _DashboardScaffold(
      title: 'Partner Dashboard',
      greeting: 'Hello',
      currentIndex: 0,
      navRole: UserRole.referralPartner,
      child: dashboard.when(
        data: (data) => _PartnerDashboardBody(data: data),
        loading: () => const _DashboardLoading(),
        error: (_, _) => const KErrorState(message: 'Dashboard could not load'),
      ),
    );
  }
}

class TeamDashboardScreen extends ConsumerWidget {
  const TeamDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(teamDashboardProvider);

    return _DashboardScaffold(
      title: 'Team Dashboard',
      greeting: 'Good morning',
      currentIndex: 0,
      navRole: UserRole.teamMember,
      child: dashboard.when(
        data: (data) => _TeamDashboardBody(data: data),
        loading: () => const _DashboardLoading(),
        error: (_, _) => const KErrorState(message: 'Dashboard could not load'),
      ),
    );
  }
}

class _AdminDashboardBody extends StatelessWidget {
  const _AdminDashboardBody({required this.data});

  final AdminDashboardData data;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _MetricGrid(metrics: data.metrics),
        const SizedBox(height: AppSpacing.md),
        _QuickActions(actions: data.actions),
        const SizedBox(height: AppSpacing.md),
        _AiInsightsCard(insights: data.insights),
        const SizedBox(height: AppSpacing.md),
        _TrendCard(values: data.revenueTrend),
        const SizedBox(height: AppSpacing.md),
        _ReferralListCard(
          title: 'Pipeline Watch',
          items: data.pipeline,
          actionLabel: 'Open Leads',
          actionRoute: '/leads',
        ),
        const SizedBox(height: AppSpacing.md),
        _MessageListCard(title: 'Recent Activity', messages: data.activity),
      ],
    );
  }
}

class _SalesDashboardBody extends StatelessWidget {
  const _SalesDashboardBody({required this.data});

  final AdminDashboardData data;

  @override
  Widget build(BuildContext context) {
    final salesMetrics = [
      data.metrics[0],
      const DashboardMetric(
        label: 'Proposals Ready',
        value: 3,
        caption: 'Need review',
        icon: Iconsax.document_text,
        color: AppColors.infoPurple,
      ),
      const DashboardMetric(
        label: 'Follow-ups Due',
        value: 8,
        caption: 'Today',
        icon: Iconsax.calendar,
        color: AppColors.warningAmber,
      ),
      const DashboardMetric(
        label: 'Won This Month',
        value: 6,
        caption: '+20% conversion',
        icon: Iconsax.tick_circle,
        color: AppColors.successGreen,
      ),
    ];

    return Column(
      children: [
        _MetricGrid(metrics: salesMetrics),
        const SizedBox(height: AppSpacing.md),
        _QuickActions(
          actions: const [
            DashboardAction(
              label: 'Add Lead',
              icon: Iconsax.add_circle,
              route: '/leads/new',
            ),
            DashboardAction(
              label: 'Pipeline',
              icon: Iconsax.chart,
              route: '/leads/pipeline',
            ),
            DashboardAction(
              label: 'Proposal',
              icon: Iconsax.document_text,
              route: '/proposals/new',
            ),
            DashboardAction(
              label: 'Follow-up',
              icon: Iconsax.calendar,
              route: '/leads/lead-1/follow-up',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _AiInsightsCard(insights: data.insights.take(2).toList()),
        const SizedBox(height: AppSpacing.md),
        _ReferralListCard(
          title: 'Lead Priority',
          items: data.pipeline,
          actionLabel: 'Open CRM',
          actionRoute: '/leads',
        ),
      ],
    );
  }
}

class _ClientDashboardBody extends StatelessWidget {
  const _ClientDashboardBody({required this.data});

  final ClientDashboardData data;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _ActivePlanCard(data: data),
        const SizedBox(height: AppSpacing.md),
        _MetricGrid(metrics: data.metrics),
        const SizedBox(height: AppSpacing.md),
        _ProjectListCard(
          title: 'Active Projects',
          projects: data.projects,
          actionLabel: 'View All Projects',
          actionRoute: '/projects',
        ),
        const SizedBox(height: AppSpacing.md),
        _InvoiceListCard(invoices: data.invoices),
        const SizedBox(height: AppSpacing.md),
        _QuickActions(actions: data.actions),
        const SizedBox(height: AppSpacing.md),
        _MessageListCard(title: 'Recent Messages', messages: data.messages),
      ],
    );
  }
}

class _PartnerDashboardBody extends StatelessWidget {
  const _PartnerDashboardBody({required this.data});

  final PartnerDashboardData data;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _ReferralLinkCard(link: data.referralLink),
        const SizedBox(height: AppSpacing.md),
        _MetricGrid(metrics: data.metrics),
        const SizedBox(height: AppSpacing.md),
        _WalletCard(data: data),
        const SizedBox(height: AppSpacing.md),
        _ReferralListCard(
          title: 'Recent Referrals',
          items: data.referrals,
          actionLabel: 'View Leads',
          actionRoute: '/referrals/leads',
        ),
      ],
    );
  }
}

class _TeamDashboardBody extends StatelessWidget {
  const _TeamDashboardBody({required this.data});

  final TeamDashboardData data;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TodayTasksCard(data: data),
        const SizedBox(height: AppSpacing.md),
        _QuickActions(actions: data.actions),
        const SizedBox(height: AppSpacing.md),
        _ProjectListCard(
          title: 'Assigned Projects',
          projects: data.projects,
          actionLabel: 'Open Projects',
          actionRoute: '/projects',
        ),
        const SizedBox(height: AppSpacing.md),
        _MessageListCard(title: 'Mentions', messages: data.messages),
      ],
    );
  }
}

class _DashboardScaffold extends ConsumerWidget {
  const _DashboardScaffold({
    required this.title,
    required this.greeting,
    required this.currentIndex,
    required this.navRole,
    required this.child,
  });

  final String title;
  final String greeting;
  final int currentIndex;
  final UserRole navRole;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).state.user;
    final name = user?.name ?? 'Kurchu User';
    final firstName = name.split(RegExp(r'\s+')).first;
    final initials = user?.initials ?? 'KU';
    final role = user?.role ?? navRole;

    return Scaffold(
      appBar: KAppBar(
        title: '$greeting, $firstName',
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Iconsax.notification, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/notifications'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: KAvatar(
              initials: initials,
              imageUrl: user?.avatarUrl,
              size: KAvatarSize.small,
            ),
          ),
        ],
      ),
      bottomNavigationBar: KBottomNavBar(
        currentIndex: currentIndex,
        items: _navItemsFor(role),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _RoleHeader(title: title, name: name, role: role),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

class _RoleHeader extends StatelessWidget {
  const _RoleHeader({
    required this.title,
    required this.name,
    required this.role,
  });

  final String title;
  final String name;
  final UserRole role;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.display),
              const SizedBox(height: 2),
              Text(
                name,
                style: AppTypography.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        KBadge(label: role.label, type: KBadgeType.info),
      ],
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.metrics});

  final List<DashboardMetric> metrics;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: metrics.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
        childAspectRatio: 1.18,
      ),
      itemBuilder: (context, index) {
        final metric = metrics[index];
        final value = metric.isMoney
            ? CurrencyUtils.format(metric.value)
            : metric.value.toString();

        return KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(metric.icon, color: metric.color, size: 24),
              const Spacer(),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.display,
              ),
              const SizedBox(height: 2),
              Text(
                metric.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  color: AppColors.darkNavy,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                metric.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.micro,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.actions});

  final List<DashboardAction> actions;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: actions.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final action = actions[index];
          return KButton(
            label: action.label,
            icon: action.icon,
            type: KButtonType.ghost,
            isFullWidth: false,
            onTap: () => context.push(action.route),
          );
        },
      ),
    );
  }
}

class _AiInsightsCard extends StatelessWidget {
  const _AiInsightsCard({required this.insights});

  final List<DashboardInsight> insights;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.infoPurple,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Iconsax.cpu, size: 24, color: AppColors.infoPurple),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('AI Insights', style: AppTypography.subtitle),
              ),
              const KBadge(label: 'Human review', type: KBadgeType.ai),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final insight in insights) ...[
            _InlineBullet(text: insight.text),
            const SizedBox(height: AppSpacing.xs),
          ],
          const SizedBox(height: AppSpacing.sm),
          KButton(
            label: 'View AI Center',
            type: KButtonType.secondary,
            icon: Iconsax.arrow_right,
            onTap: () => context.push('/ai'),
          ),
        ],
      ),
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.values});

  final List<int> values;

  @override
  Widget build(BuildContext context) {
    final maxValue = values.reduce((a, b) => a > b ? a : b).toDouble();

    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Iconsax.chart, size: 22, color: AppColors.primaryBlue),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('Revenue Trend', style: AppTypography.subtitle),
              ),
              const KBadge(label: '7 days', type: KBadgeType.info),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final value in values) ...[
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: value / maxValue,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.primaryBlue,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (value != values.last)
                    const SizedBox(width: AppSpacing.xs),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivePlanCard extends StatelessWidget {
  const _ActivePlanCard({required this.data});

  final ClientDashboardData data;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.primaryBlue,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your active plan', style: AppTypography.caption),
                const SizedBox(height: 2),
                Text(data.planName, style: AppTypography.subtitle),
                Text(data.packageName, style: AppTypography.caption),
              ],
            ),
          ),
          KBadge(label: data.planStatus, type: KBadgeType.success),
        ],
      ),
    );
  }
}

class _ProjectListCard extends StatelessWidget {
  const _ProjectListCard({
    required this.title,
    required this.projects,
    required this.actionLabel,
    required this.actionRoute,
  });

  final String title;
  final List<DashboardProject> projects;
  final String actionLabel;
  final String actionRoute;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            icon: Iconsax.task_square,
            title: title,
            actionLabel: actionLabel,
            actionRoute: actionRoute,
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final (index, project) in projects.indexed) ...[
            _ProjectRow(project: project),
            if (index != projects.length - 1) const Divider(),
          ],
        ],
      ),
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({required this.project});

  final DashboardProject project;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push(project.route),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(project.name, style: AppTypography.body)),
                Text(project.deadline, style: AppTypography.caption),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: project.progress,
                minHeight: 7,
                backgroundColor: AppColors.lightGray,
                valueColor: const AlwaysStoppedAnimation(AppColors.primaryBlue),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(project.milestone, style: AppTypography.caption),
          ],
        ),
      ),
    );
  }
}

class _InvoiceListCard extends StatelessWidget {
  const _InvoiceListCard({required this.invoices});

  final List<DashboardInvoice> invoices;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(
            icon: Iconsax.receipt_2,
            title: 'Pending Invoices',
            actionLabel: 'All Invoices',
            actionRoute: '/invoices',
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final invoice in invoices)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(invoice.number, style: AppTypography.body),
                      Text(
                        'Due ${invoice.dueDate}',
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
                Text(
                  CurrencyUtils.format(invoice.amount),
                  style: AppTypography.subtitle,
                ),
                const SizedBox(width: AppSpacing.sm),
                KButton(
                  label: 'Pay Now',
                  type: KButtonType.ghost,
                  isFullWidth: false,
                  onTap: () => context.push(invoice.route),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ReferralLinkCard extends StatelessWidget {
  const _ReferralLinkCard({required this.link});

  final String link;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.primaryBlue,
      child: Row(
        children: [
          QrImageView(
            data: link,
            version: QrVersions.auto,
            size: 72,
            backgroundColor: AppColors.white,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your Referral Link', style: AppTypography.caption),
                const SizedBox(height: 2),
                Text(
                  link,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    KButton(
                      label: 'Copy',
                      icon: Iconsax.copy,
                      type: KButtonType.ghost,
                      isFullWidth: false,
                      onTap: () async {
                        await Clipboard.setData(ClipboardData(text: link));
                        if (context.mounted) {
                          _showSnack(context, 'Referral link copied');
                        }
                      },
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    KButton(
                      label: 'Share',
                      icon: Iconsax.send_2,
                      type: KButtonType.secondary,
                      isFullWidth: false,
                      onTap: () =>
                          SharePlus.instance.share(ShareParams(text: link)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({required this.data});

  final PartnerDashboardData data;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.successGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Iconsax.wallet,
                size: 24,
                color: AppColors.successGreen,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('Commission Wallet', style: AppTypography.subtitle),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            CurrencyUtils.format(data.availableBalance),
            style: AppTypography.display,
          ),
          Text('Available Balance', style: AppTypography.caption),
          const SizedBox(height: AppSpacing.md),
          KButton(
            label: 'Request Withdrawal',
            icon: Iconsax.money_recive,
            onTap: () => context.push('/referrals/withdraw'),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pending ${CurrencyUtils.format(data.pendingBalance)}',
                  style: AppTypography.caption,
                ),
              ),
              Expanded(
                child: Text(
                  'Paid ${CurrencyUtils.format(data.paidBalance)}',
                  textAlign: TextAlign.right,
                  style: AppTypography.caption,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReferralListCard extends StatelessWidget {
  const _ReferralListCard({
    required this.title,
    required this.items,
    required this.actionLabel,
    required this.actionRoute,
  });

  final String title;
  final List<DashboardReferral> items;
  final String actionLabel;
  final String actionRoute;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            icon: Iconsax.profile_2user,
            title: title,
            actionLabel: actionLabel,
            actionRoute: actionRoute,
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final (index, item) in items.indexed) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.business,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body,
                  ),
                ),
                KBadge(label: item.status, type: item.badgeType),
                const SizedBox(width: AppSpacing.xs),
                KBadge(label: item.commission, type: KBadgeType.draft),
              ],
            ),
            if (index != items.length - 1)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Divider(),
              ),
          ],
        ],
      ),
    );
  }
}

class _TodayTasksCard extends StatelessWidget {
  const _TodayTasksCard({required this.data});

  final TeamDashboardData data;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: data.overdueTasks > 0
          ? AppColors.errorRed
          : AppColors.successGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Iconsax.tick_square,
                size: 24,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text("Today's Tasks", style: AppTypography.subtitle),
              ),
              KBadge(
                label: '${data.overdueTasks} overdue',
                type: data.overdueTasks > 0
                    ? KBadgeType.error
                    : KBadgeType.success,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${data.tasksDueToday} tasks due today',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final (index, task) in data.tasks.indexed) ...[
            InkWell(
              onTap: () => context.push(task.route),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(task.title, style: AppTypography.body),
                          Text(task.project, style: AppTypography.caption),
                        ],
                      ),
                    ),
                    KBadge(label: task.priority, type: task.badgeType),
                  ],
                ),
              ),
            ),
            if (index != data.tasks.length - 1) const Divider(),
          ],
        ],
      ),
    );
  }
}

class _MessageListCard extends StatelessWidget {
  const _MessageListCard({required this.title, required this.messages});

  final String title;
  final List<DashboardMessage> messages;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            icon: Iconsax.message,
            title: title,
            actionLabel: 'Open',
            actionRoute: '/messages',
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final (index, message) in messages.indexed) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: KAvatar(
                initials: _initials(message.sender),
                size: KAvatarSize.small,
              ),
              title: Text(message.sender, style: AppTypography.body),
              subtitle: Text(
                message.preview,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption,
              ),
              trailing: Text(message.time, style: AppTypography.micro),
              onTap: () => context.push(message.route),
            ),
            if (index != messages.length - 1) const Divider(),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.actionLabel,
    required this.actionRoute,
  });

  final IconData icon;
  final String title;
  final String actionLabel;
  final String actionRoute;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primaryBlue),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: Text(title, style: AppTypography.subtitle)),
        TextButton(
          onPressed: () => context.push(actionRoute),
          child: Text(
            actionLabel,
            style: AppTypography.caption.copyWith(
              color: AppColors.primaryBlue,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _InlineBullet extends StatelessWidget {
  const _InlineBullet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 6,
          height: 6,
          margin: const EdgeInsets.only(top: 8, right: AppSpacing.xs),
          decoration: const BoxDecoration(
            color: AppColors.infoPurple,
            shape: BoxShape.circle,
          ),
        ),
        Expanded(
          child: Text(
            text,
            style: AppTypography.body.copyWith(color: AppColors.mediumGray),
          ),
        ),
      ],
    );
  }
}

class _DashboardLoading extends StatelessWidget {
  const _DashboardLoading();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        KShimmer.leadCard(),
        const SizedBox(height: AppSpacing.md),
        KShimmer.projectCard(),
        const SizedBox(height: AppSpacing.md),
        KShimmer.invoiceCard(),
      ],
    );
  }
}

List<KBottomNavItem> _navItemsFor(UserRole role) {
  return switch (role) {
    UserRole.admin => const [
      KBottomNavItem(
        label: 'Home',
        icon: Iconsax.home,
        route: '/admin/dashboard',
      ),
      KBottomNavItem(
        label: 'Leads',
        icon: Iconsax.profile_2user,
        route: '/leads',
      ),
      KBottomNavItem(
        label: 'Projects',
        icon: Iconsax.task_square,
        route: '/projects',
      ),
      KBottomNavItem(
        label: 'Analytics',
        icon: Iconsax.chart,
        route: '/analytics',
      ),
      KBottomNavItem(
        label: 'Settings',
        icon: Iconsax.setting_2,
        route: '/settings',
      ),
    ],
    UserRole.salesAgent => const [
      KBottomNavItem(
        label: 'Home',
        icon: Iconsax.home,
        route: '/sales/dashboard',
      ),
      KBottomNavItem(
        label: 'Leads',
        icon: Iconsax.profile_2user,
        route: '/leads',
      ),
      KBottomNavItem(
        label: 'Proposal',
        icon: Iconsax.document_text,
        route: '/proposals',
      ),
      KBottomNavItem(
        label: 'Bookings',
        icon: Iconsax.calendar,
        route: '/bookings',
      ),
      KBottomNavItem(
        label: 'Settings',
        icon: Iconsax.setting_2,
        route: '/settings',
      ),
    ],
    UserRole.client => const [
      KBottomNavItem(
        label: 'Home',
        icon: Iconsax.home,
        route: '/client/dashboard',
      ),
      KBottomNavItem(
        label: 'Projects',
        icon: Iconsax.task_square,
        route: '/projects',
      ),
      KBottomNavItem(
        label: 'Invoices',
        icon: Iconsax.receipt_2,
        route: '/invoices',
      ),
      KBottomNavItem(
        label: 'Messages',
        icon: Iconsax.message,
        route: '/messages',
      ),
      KBottomNavItem(
        label: 'Settings',
        icon: Iconsax.setting_2,
        route: '/settings',
      ),
    ],
    UserRole.referralPartner => const [
      KBottomNavItem(
        label: 'Home',
        icon: Iconsax.home,
        route: '/partner/dashboard',
      ),
      KBottomNavItem(
        label: 'Link',
        icon: Iconsax.share,
        route: '/referrals/link',
      ),
      KBottomNavItem(
        label: 'Leads',
        icon: Iconsax.profile_2user,
        route: '/referrals/leads',
      ),
      KBottomNavItem(
        label: 'Wallet',
        icon: Iconsax.wallet,
        route: '/referrals/wallet',
      ),
      KBottomNavItem(
        label: 'Settings',
        icon: Iconsax.setting_2,
        route: '/settings',
      ),
    ],
    _ => const [
      KBottomNavItem(
        label: 'Home',
        icon: Iconsax.home,
        route: '/team/dashboard',
      ),
      KBottomNavItem(
        label: 'Tasks',
        icon: Iconsax.tick_square,
        route: '/tasks',
      ),
      KBottomNavItem(
        label: 'Projects',
        icon: Iconsax.task_square,
        route: '/projects',
      ),
      KBottomNavItem(
        label: 'Messages',
        icon: Iconsax.message,
        route: '/messages',
      ),
      KBottomNavItem(
        label: 'Settings',
        icon: Iconsax.setting_2,
        route: '/settings',
      ),
    ],
  };
}

String _initials(String value) {
  final words = value.trim().split(RegExp(r'\s+'));
  if (words.isEmpty || words.first.isEmpty) return 'KU';
  if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
  return '${words.first[0]}${words.last[0]}'.toUpperCase();
}

void _showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: AppTypography.body.copyWith(color: AppColors.white),
      ),
    ),
  );
}
