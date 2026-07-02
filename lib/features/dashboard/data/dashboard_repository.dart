import 'package:iconsax/iconsax.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/currency_utils.dart';
import '../../../core/widgets/k_badge.dart';
import '../domain/dashboard_models.dart';

class DashboardRepository {
  static const _timeout = Duration(seconds: 8);

  Future<AdminDashboardData> getAdminDashboard() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      return _emptyAdminDashboard();
    }

    try {
      final results = await Future.wait<dynamic>([
        client
            .from('leads')
            .select('id,name,company_name,status,lead_score,created_at')
            .order('created_at', ascending: false)
            .limit(50)
            .timeout(_timeout),
        client.from('clients').select('id,status,created_at').timeout(_timeout),
        client
            .from('projects')
            .select('id,status,progress,due_date,created_at')
            .timeout(_timeout),
        client
            .from('invoices')
            .select('id,status,amount,due_date,created_at')
            .timeout(_timeout),
        client
            .from('notifications')
            .select('id,title,body,route,created_at')
            .order('created_at', ascending: false)
            .limit(5)
            .timeout(_timeout),
      ]);

      final leads = _rows(results[0]);
      final clients = _rows(results[1]);
      final projects = _rows(results[2]);
      final invoices = _rows(results[3]);
      final notifications = _rows(results[4]);
      final pendingAmount = invoices
          .where((row) => !_isPaid(row['status']))
          .fold<num>(0, (sum, row) => sum + _num(row['amount']));
      final activeProjects = projects
          .where((row) => row['status']?.toString() != 'completed')
          .length;
      final activeClients = clients
          .where((row) => row['status']?.toString() != 'inactive')
          .length;

      return AdminDashboardData(
        metrics: [
          DashboardMetric(
            label: 'New Leads Today',
            value: leads.where((row) => _isToday(row['created_at'])).length,
            caption: '${leads.length} total leads',
            icon: Iconsax.profile_2user,
            color: AppColors.primaryBlue,
          ),
          DashboardMetric(
            label: 'Active Customers',
            value: activeClients,
            caption: '${clients.length} total records',
            icon: Iconsax.people,
            color: AppColors.successGreen,
          ),
          DashboardMetric(
            label: 'Active Projects',
            value: activeProjects,
            caption: '${projects.length} total projects',
            icon: Iconsax.task_square,
            color: AppColors.infoPurple,
          ),
          DashboardMetric(
            label: 'Pending Payments',
            value: pendingAmount,
            caption:
                '${invoices.where((row) => !_isPaid(row['status'])).length} invoices',
            icon: Iconsax.wallet,
            color: AppColors.warningAmber,
            isMoney: true,
          ),
        ],
        actions: _adminActions,
        insights: _insightsFromRealData(leads, invoices, projects),
        revenueTrend: _trendFromInvoices(invoices),
        pipeline: [
          for (final lead in leads.take(3))
            DashboardReferral(
              business:
                  lead['company_name']?.toString() ??
                  lead['name']?.toString() ??
                  'Lead',
              status: _titleCase(lead['status']?.toString() ?? 'new'),
              commission: lead['lead_score'] == null
                  ? 'No score'
                  : 'Score ${lead['lead_score']}',
              badgeType: _statusBadge(lead['status']?.toString()),
            ),
        ],
        activity: [
          for (final item in notifications)
            DashboardMessage(
              sender: item['title']?.toString() ?? 'Kurchu',
              preview: item['body']?.toString() ?? '',
              time: _timeAgo(item['created_at']),
              route: item['route']?.toString() ?? '/notifications',
            ),
        ],
      );
    } catch (error) {
      throw StateError('Admin dashboard could not load: $error');
    }
  }

  Future<ClientDashboardData> getClientDashboard() async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return _emptyClientDashboard();

    try {
      final customerRow = await client
          .from('clients')
          .select('id,name,company_name,status')
          .eq('profile_id', user.id)
          .maybeSingle()
          .timeout(_timeout);
      final customer = customerRow == null
          ? null
          : Map<String, dynamic>.from(customerRow);
      final customerId = customer?['id']?.toString();

      final results = await Future.wait<dynamic>([
        if (customerId == null)
          Future.value(<Map<String, dynamic>>[])
        else
          client
              .from('projects')
              .select('id,name,progress,status,due_date,updated_at')
              .eq('client_id', customerId)
              .order('updated_at', ascending: false)
              .limit(5)
              .timeout(_timeout),
        if (customerId == null)
          Future.value(<Map<String, dynamic>>[])
        else
          client
              .from('invoices')
              .select('id,invoice_number,amount,status,due_date')
              .eq('client_id', customerId)
              .order('created_at', ascending: false)
              .limit(5)
              .timeout(_timeout),
        client
            .from('conversations')
            .select('id,type,title,last_message,last_message_at,unread_count')
            .eq('is_archived', false)
            .order('updated_at', ascending: false)
            .limit(5)
            .timeout(_timeout),
        client
            .from('support_tickets')
            .select('id,status')
            .inFilter('status', ['open', 'pending', 'in_progress'])
            .timeout(_timeout),
      ]);

      final projects = _rows(results[0]);
      final invoices = _rows(results[1]);
      final conversations = _rows(results[2]);
      final tickets = _rows(results[3]);
      final pendingInvoices = invoices.where((row) => !_isPaid(row['status']));
      final unread = conversations.fold<num>(
        0,
        (sum, row) => sum + _num(row['unread_count']),
      );
      final displayName =
          customer?['company_name']?.toString() ??
          customer?['name']?.toString() ??
          'Kurchu workspace';

      return ClientDashboardData(
        planName: displayName,
        packageName: 'Active workspace',
        planStatus: _titleCase(customer?['status']?.toString() ?? 'active'),
        metrics: [
          DashboardMetric(
            label: 'Active Projects',
            value: projects
                .where((row) => row['status']?.toString() != 'completed')
                .length,
            caption: '${projects.length} total',
            icon: Iconsax.task_square,
            color: AppColors.infoPurple,
          ),
          DashboardMetric(
            label: 'Pending Invoices',
            value: pendingInvoices.length,
            caption: pendingInvoices.isEmpty
                ? 'All clear'
                : 'Due ${_shortDate(pendingInvoices.first['due_date'])}',
            icon: Iconsax.receipt_2,
            color: AppColors.warningAmber,
          ),
          DashboardMetric(
            label: 'Unread Messages',
            value: unread,
            caption: 'Live conversations',
            icon: Iconsax.message,
            color: AppColors.primaryBlue,
          ),
          DashboardMetric(
            label: 'Open Tickets',
            value: tickets.length,
            caption: tickets.isEmpty ? 'No open tickets' : 'Awaiting update',
            icon: Iconsax.message_question,
            color: AppColors.errorRed,
          ),
        ],
        projects: [
          for (final project in projects)
            DashboardProject(
              name: project['name']?.toString() ?? 'Project',
              progress: (_num(project['progress']) / 100)
                  .clamp(0, 1)
                  .toDouble(),
              milestone: _titleCase(project['status']?.toString() ?? 'active'),
              deadline: _shortDate(project['due_date']),
              route: '/projects/${project['id']}',
            ),
        ],
        invoices: [
          for (final invoice in pendingInvoices)
            DashboardInvoice(
              number: invoice['invoice_number']?.toString() ?? 'Invoice',
              amount: _num(invoice['amount']),
              dueDate: _shortDate(invoice['due_date']),
              route: '/invoices/${invoice['id']}',
            ),
        ],
        actions: _clientActions,
        messages: [
          for (final conversation in conversations)
            DashboardMessage(
              sender: conversation['title']?.toString() ?? 'Conversation',
              preview: conversation['last_message']?.toString() ?? '',
              time: _timeAgo(conversation['last_message_at']),
              route: '/messages/${conversation['id']}',
            ),
        ],
      );
    } catch (error) {
      throw StateError('Customer dashboard could not load: $error');
    }
  }

  Future<PartnerDashboardData> getPartnerDashboard() async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return _emptyPartnerDashboard();

    try {
      final partnerRow = await client
          .from('referral_partners')
          .select('id,referral_code')
          .eq('profile_id', user.id)
          .maybeSingle()
          .timeout(_timeout);
      final partner = partnerRow == null
          ? null
          : Map<String, dynamic>.from(partnerRow);
      final partnerId = partner?['id']?.toString();
      final results = await Future.wait<dynamic>([
        if (partnerId == null)
          Future.value(<Map<String, dynamic>>[])
        else
          client
              .from('referrals')
              .select('id,status,commission_amount,leads(name,company_name)')
              .eq('partner_id', partnerId)
              .order('created_at', ascending: false)
              .limit(10)
              .timeout(_timeout),
        client
            .from('withdrawal_requests')
            .select('amount,status')
            .timeout(_timeout),
      ]);
      final referrals = _rows(results[0]);
      final withdrawals = _rows(results[1]);
      final earned = referrals.fold<num>(
        0,
        (sum, row) => sum + _num(row['commission_amount']),
      );
      final paid = withdrawals
          .where((row) => row['status']?.toString() == 'paid')
          .fold<num>(0, (sum, row) => sum + _num(row['amount']));
      final pending = withdrawals
          .where((row) => row['status']?.toString() != 'paid')
          .fold<num>(0, (sum, row) => sum + _num(row['amount']));

      return PartnerDashboardData(
        referralLink:
            'https://kurchu.app/ref/${partner?['referral_code'] ?? ''}',
        availableBalance: (earned - paid - pending).clamp(0, double.infinity),
        pendingBalance: pending,
        paidBalance: paid,
        metrics: [
          DashboardMetric(
            label: 'Total Clicks',
            value: 0,
            caption: 'Tracking pending',
            icon: Iconsax.link,
            color: AppColors.primaryBlue,
          ),
          DashboardMetric(
            label: 'Total Leads',
            value: referrals.length,
            caption: 'From your link',
            icon: Iconsax.profile_2user,
            color: AppColors.infoPurple,
          ),
          DashboardMetric(
            label: 'Converted Customers',
            value: referrals
                .where((row) => row['status']?.toString() == 'converted')
                .length,
            caption: 'Closed referrals',
            icon: Iconsax.tick_circle,
            color: AppColors.successGreen,
          ),
          DashboardMetric(
            label: 'Commission Earned',
            value: earned,
            caption: 'All time',
            icon: Iconsax.coin,
            color: AppColors.warningAmber,
            isMoney: true,
          ),
        ],
        referrals: [
          for (final referral in referrals.take(5))
            DashboardReferral(
              business: _nestedName(referral['leads']),
              status: _titleCase(referral['status']?.toString() ?? 'pending'),
              commission: CurrencyUtils.format(
                _num(referral['commission_amount']),
              ),
              badgeType: _statusBadge(referral['status']?.toString()),
            ),
        ],
      );
    } catch (error) {
      throw StateError('Partner dashboard could not load: $error');
    }
  }

  Future<TeamDashboardData> getTeamDashboard() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      return _emptyTeamDashboard();
    }

    try {
      final results = await Future.wait<dynamic>([
        client
            .from('tasks')
            .select('id,title,priority,status,due_at,projects(name)')
            .order('due_at', ascending: true)
            .limit(10)
            .timeout(_timeout),
        client
            .from('projects')
            .select('id,name,progress,status,due_date')
            .order('updated_at', ascending: false)
            .limit(5)
            .timeout(_timeout),
        client
            .from('conversations')
            .select('id,title,last_message,last_message_at,type')
            .eq('is_archived', false)
            .order('updated_at', ascending: false)
            .limit(5)
            .timeout(_timeout),
      ]);
      final tasks = _rows(results[0]);
      final projects = _rows(results[1]);
      final conversations = _rows(results[2]);

      return TeamDashboardData(
        tasksDueToday: tasks.where((row) => _isToday(row['due_at'])).length,
        overdueTasks: tasks.where((row) => _isOverdue(row['due_at'])).length,
        tasks: [
          for (final task in tasks.take(5))
            DashboardTask(
              title: task['title']?.toString() ?? 'Task',
              project: _nestedName(task['projects']),
              priority: _titleCase(task['priority']?.toString() ?? 'normal'),
              badgeType: _statusBadge(task['priority']?.toString()),
              route: '/tasks/${task['id']}',
            ),
        ],
        actions: _teamActions,
        projects: [
          for (final project in projects)
            DashboardProject(
              name: project['name']?.toString() ?? 'Project',
              progress: (_num(project['progress']) / 100)
                  .clamp(0, 1)
                  .toDouble(),
              milestone: _titleCase(project['status']?.toString() ?? 'active'),
              deadline: _shortDate(project['due_date']),
              route: '/projects/${project['id']}',
            ),
        ],
        messages: [
          for (final conversation in conversations)
            DashboardMessage(
              sender: conversation['title']?.toString() ?? 'Conversation',
              preview: conversation['last_message']?.toString() ?? '',
              time: _timeAgo(conversation['last_message_at']),
              route: '/messages/${conversation['id']}',
            ),
        ],
      );
    } catch (error) {
      throw StateError('Team dashboard could not load: $error');
    }
  }

  AdminDashboardData _emptyAdminDashboard() {
    return const AdminDashboardData(
      metrics: [
        DashboardMetric(
          label: 'New Leads Today',
          value: 0,
          caption: 'No leads yet',
          icon: Iconsax.profile_2user,
          color: AppColors.primaryBlue,
        ),
        DashboardMetric(
          label: 'Active Customers',
          value: 0,
          caption: 'No customer records',
          icon: Iconsax.people,
          color: AppColors.successGreen,
        ),
        DashboardMetric(
          label: 'Active Projects',
          value: 0,
          caption: 'No projects yet',
          icon: Iconsax.task_square,
          color: AppColors.infoPurple,
        ),
        DashboardMetric(
          label: 'Pending Payments',
          value: 0,
          caption: 'No unpaid invoices',
          icon: Iconsax.wallet,
          color: AppColors.warningAmber,
          isMoney: true,
        ),
      ],
      actions: _adminActions,
      insights: [],
      revenueTrend: [0, 0, 0, 0, 0, 0, 0],
      pipeline: [],
      activity: [],
    );
  }

  ClientDashboardData _emptyClientDashboard() {
    return const ClientDashboardData(
      planName: 'Kurchu workspace',
      packageName: 'No active package yet',
      planStatus: 'Ready',
      metrics: [
        DashboardMetric(
          label: 'Active Projects',
          value: 0,
          caption: 'No projects yet',
          icon: Iconsax.task_square,
          color: AppColors.infoPurple,
        ),
        DashboardMetric(
          label: 'Pending Invoices',
          value: 0,
          caption: 'All clear',
          icon: Iconsax.receipt_2,
          color: AppColors.warningAmber,
        ),
        DashboardMetric(
          label: 'Unread Messages',
          value: 0,
          caption: 'No unread messages',
          icon: Iconsax.message,
          color: AppColors.primaryBlue,
        ),
        DashboardMetric(
          label: 'Open Tickets',
          value: 0,
          caption: 'No open tickets',
          icon: Iconsax.message_question,
          color: AppColors.errorRed,
        ),
      ],
      projects: [],
      invoices: [],
      actions: _clientActions,
      messages: [],
    );
  }

  PartnerDashboardData _emptyPartnerDashboard() {
    return const PartnerDashboardData(
      referralLink: 'https://kurchu.app/ref/',
      availableBalance: 0,
      pendingBalance: 0,
      paidBalance: 0,
      metrics: [
        DashboardMetric(
          label: 'Total Clicks',
          value: 0,
          caption: 'Tracking pending',
          icon: Iconsax.link,
          color: AppColors.primaryBlue,
        ),
        DashboardMetric(
          label: 'Total Leads',
          value: 0,
          caption: 'No referrals yet',
          icon: Iconsax.profile_2user,
          color: AppColors.infoPurple,
        ),
        DashboardMetric(
          label: 'Converted Customers',
          value: 0,
          caption: 'No closed referrals',
          icon: Iconsax.tick_circle,
          color: AppColors.successGreen,
        ),
        DashboardMetric(
          label: 'Commission Earned',
          value: 0,
          caption: 'All time',
          icon: Iconsax.coin,
          color: AppColors.warningAmber,
          isMoney: true,
        ),
      ],
      referrals: [],
    );
  }

  TeamDashboardData _emptyTeamDashboard() {
    return const TeamDashboardData(
      tasksDueToday: 0,
      overdueTasks: 0,
      tasks: [],
      actions: _teamActions,
      projects: [],
      messages: [],
    );
  }

  List<DashboardInsight> _insightsFromRealData(
    List<Map<String, dynamic>> leads,
    List<Map<String, dynamic>> invoices,
    List<Map<String, dynamic>> projects,
  ) {
    final insights = <DashboardInsight>[];
    final overdueInvoices = invoices.where(
      (row) => _isOverdue(row['due_date']),
    );
    final delayedProjects = projects.where(
      (row) => row['status']?.toString() == 'delayed',
    );
    if (leads.isNotEmpty) {
      insights.add(
        DashboardInsight(
          text: '${leads.first['name'] ?? 'A new lead'} is ready for review.',
          route: '/leads/${leads.first['id']}',
        ),
      );
    }
    if (overdueInvoices.isNotEmpty) {
      insights.add(
        DashboardInsight(
          text: '${overdueInvoices.length} invoices are overdue.',
          route: '/invoices',
        ),
      );
    }
    if (delayedProjects.isNotEmpty) {
      insights.add(
        DashboardInsight(
          text: '${delayedProjects.length} projects need attention.',
          route: '/projects',
        ),
      );
    }
    return insights;
  }

  List<int> _trendFromInvoices(List<Map<String, dynamic>> invoices) {
    final now = DateTime.now();
    return [
      for (var offset = 6; offset >= 0; offset--)
        invoices
            .where((row) {
              final created = _date(row['created_at']);
              if (created == null) return false;
              final day = now.subtract(Duration(days: offset));
              return created.year == day.year &&
                  created.month == day.month &&
                  created.day == day.day;
            })
            .fold<num>(0, (sum, row) => sum + _num(row['amount']))
            .round(),
    ];
  }

  List<Map<String, dynamic>> _rows(dynamic value) {
    if (value is! List) return const [];
    return [
      for (final row in value)
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }

  String _nestedName(Object? value) {
    if (value is Map) {
      return (value['company_name'] ?? value['name'])?.toString() ?? 'Kurchu';
    }
    return 'Kurchu';
  }

  num _num(Object? value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '') ?? 0;
  }

  bool _isPaid(Object? status) {
    return {'paid', 'cancelled', 'failed'}.contains(status?.toString());
  }

  bool _isToday(Object? value) {
    final date = _date(value);
    if (date == null) return false;
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  bool _isOverdue(Object? value) {
    final date = _date(value);
    if (date == null) return false;
    final today = DateTime.now();
    return DateTime(
      date.year,
      date.month,
      date.day,
    ).isBefore(DateTime(today.year, today.month, today.day));
  }

  DateTime? _date(Object? value) {
    if (value is DateTime) return value;
    final text = value?.toString();
    if (text == null || text.isEmpty) return null;
    return DateTime.tryParse(text);
  }

  String _shortDate(Object? value) {
    final date = _date(value);
    if (date == null) return 'Not set';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}';
  }

  String _timeAgo(Object? value) {
    final date = _date(value);
    if (date == null) return 'now';
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }

  String _titleCase(String value) {
    final text = value.replaceAll('_', ' ').trim();
    if (text.isEmpty) return 'Ready';
    return text
        .split(RegExp(r'\s+'))
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  KBadgeType _statusBadge(String? status) {
    return switch (status) {
      'won' || 'converted' || 'paid' || 'active' || 'low' => KBadgeType.success,
      'lost' || 'failed' || 'delayed' || 'urgent' || 'high' => KBadgeType.error,
      'follow_up' || 'pending' || 'medium' => KBadgeType.warning,
      'qualified' || 'proposal' || 'sent' => KBadgeType.info,
      _ => KBadgeType.draft,
    };
  }
}

const _adminActions = [
  DashboardAction(
    label: 'Add Lead',
    icon: Iconsax.add_circle,
    route: '/leads/new',
  ),
  DashboardAction(
    label: 'Create Invoice',
    icon: Iconsax.receipt_2,
    route: '/invoices/new',
  ),
  DashboardAction(
    label: 'Create Project',
    icon: Iconsax.task_square,
    route: '/projects/new',
  ),
  DashboardAction(
    label: 'Send Proposal',
    icon: Iconsax.document_text,
    route: '/proposals/new',
  ),
  DashboardAction(
    label: 'Add Team Member',
    icon: Iconsax.profile_2user,
    route: '/team-management/new',
  ),
];

const _clientActions = [
  DashboardAction(
    label: 'Book Service',
    icon: Iconsax.calendar,
    route: '/services',
  ),
  DashboardAction(
    label: 'Message Team',
    icon: Iconsax.message,
    route: '/messages',
  ),
  DashboardAction(
    label: 'Support Ticket',
    icon: Iconsax.message_question,
    route: '/support/new',
  ),
  DashboardAction(
    label: 'Refer Business',
    icon: Iconsax.share,
    route: '/referrals/link',
  ),
];

const _teamActions = [
  DashboardAction(
    label: 'Update Task',
    icon: Iconsax.tick_square,
    route: '/tasks',
  ),
  DashboardAction(
    label: 'Upload File',
    icon: Iconsax.document_upload,
    route: '/files/upload',
  ),
  DashboardAction(
    label: 'Message Manager',
    icon: Iconsax.message,
    route: '/messages',
  ),
  DashboardAction(label: 'Log Time', icon: Iconsax.clock, route: '/tasks'),
];
