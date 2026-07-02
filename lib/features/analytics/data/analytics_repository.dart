import 'package:iconsax/iconsax.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/currency_utils.dart';
import '../domain/analytics_models.dart';

class AnalyticsRepository {
  Future<BusinessOverviewData> getBusinessOverview(
    AnalyticsDateRange range,
  ) async {
    final invoices = await _rows('invoices');
    final payments = await _rows('payments');
    final leads = await _rows('leads');
    final clients = await _rows('clients');
    final projects = await _rows('projects');
    final tickets = await _rows('support_tickets');

    final paymentsInRange = payments.where(
      (row) => range.contains(_date(row['paid_at']) ?? DateTime(1900)),
    );
    final currentMonth = AnalyticsDateRange.thisMonth();

    final totalRevenue = _sum(payments, 'amount');
    final monthlyRevenue = _sum(
      payments.where(
        (row) => currentMonth.contains(_date(row['paid_at']) ?? DateTime(1900)),
      ),
      'amount',
    );
    final leadsInRange = leads
        .where(
          (row) => range.contains(_date(row['created_at']) ?? DateTime(1900)),
        )
        .toList();
    final wonLeads = leadsInRange
        .where((row) => row['status']?.toString() == 'won')
        .length;

    return BusinessOverviewData(
      totalRevenue: totalRevenue,
      monthlyRevenue: monthlyRevenue,
      leadsGenerated: leadsInRange.length,
      leadConversionRate: _percent(wonLeads, leadsInRange.length),
      activeClients: clients
          .where((row) => row['status']?.toString() == 'active')
          .length,
      activeProjects: projects
          .where((row) => row['status']?.toString() == 'active')
          .length,
      pendingPayments: _pendingPayments(invoices, payments),
      supportResponseHours: _supportResponseHours(tickets),
      revenueTrend: _bucketSeries(
        rows: paymentsInRange.toList(),
        range: range,
        dateKey: 'paid_at',
        valueKey: 'amount',
      ),
      leadsBySource: _breakdown(leadsInRange, 'source'),
    );
  }

  Future<SalesAnalyticsData> getSalesAnalytics(AnalyticsDateRange range) async {
    var leads = await _rowsWithSelect(
      'leads',
      'id, assigned_to, status, country, created_at, profiles(full_name)',
    );
    if (leads.isEmpty) leads = await _rows('leads');

    final leadsInRange = leads
        .where(
          (row) => range.contains(_date(row['created_at']) ?? DateTime(1900)),
        )
        .toList();

    return SalesAnalyticsData(
      leadsByStatus: _breakdown(leadsInRange, 'status'),
      leadsByCountry: _breakdown(leadsInRange, 'country'),
      conversionTrend: _conversionTrend(leadsInRange, range),
      agentPerformance: _agentPerformance(leadsInRange),
    );
  }

  Future<ReferralAnalyticsData> getReferralAnalytics(
    AnalyticsDateRange range,
  ) async {
    var referrals = await _rowsWithSelect(
      'referrals',
      '*, referral_partners(referral_code, profiles(full_name))',
    );
    if (referrals.isEmpty) referrals = await _rows('referrals');

    final inRange = referrals
        .where(
          (row) => range.contains(_date(row['created_at']) ?? DateTime(1900)),
        )
        .toList();

    return ReferralAnalyticsData(
      topPartners: _topPartners(inRange),
      revenueTrend: _bucketSeries(
        rows: inRange,
        range: range,
        dateKey: 'created_at',
        valueKey: 'commission_amount',
      ),
      commissionStatus: [
        AnalyticsBreakdown(
          label: 'Paid',
          value: _sum(
            inRange.where(
              (row) => row['commission_status']?.toString() == 'paid',
            ),
            'commission_amount',
          ),
        ),
        AnalyticsBreakdown(
          label: 'Pending',
          value: _sum(
            inRange.where(
              (row) => row['commission_status']?.toString() != 'paid',
            ),
            'commission_amount',
          ),
        ),
      ],
    );
  }

  Future<ProjectAnalyticsData> getProjectAnalytics(
    AnalyticsDateRange range,
  ) async {
    final projects = await _rows('projects');
    var tasks = await _rowsWithSelect(
      'tasks',
      'id, assigned_to, status, created_at, updated_at, profiles(full_name)',
    );
    if (tasks.isEmpty) tasks = await _rows('tasks');

    return ProjectAnalyticsData(
      projectsByStatus: _breakdown(projects, 'status'),
      onTimeVsDelayed: _onTimeVsDelayed(projects),
      averageDeliveryDays: _averageDeliveryDays(projects),
      teamWorkload: _teamWorkload(tasks, range),
    );
  }

  List<AnalyticsMetric> overviewMetrics(BusinessOverviewData data) {
    return [
      AnalyticsMetric(
        label: 'Total Revenue',
        value: CurrencyUtils.format(data.totalRevenue),
        caption: 'All recorded payments',
        icon: Iconsax.money_4,
        color: AppColors.successGreen,
      ),
      AnalyticsMetric(
        label: 'Monthly Revenue',
        value: CurrencyUtils.format(data.monthlyRevenue),
        caption: 'Current month',
        icon: Iconsax.chart,
        color: AppColors.primaryBlue,
      ),
      AnalyticsMetric(
        label: 'Leads Generated',
        value: data.leadsGenerated.toString(),
        caption: 'Selected range',
        icon: Iconsax.profile_add,
        color: AppColors.infoPurple,
      ),
      AnalyticsMetric(
        label: 'Conversion Rate',
        value: '${data.leadConversionRate.toStringAsFixed(0)}%',
        caption: 'Won leads / total leads',
        icon: Iconsax.tick_circle,
        color: AppColors.successGreen,
      ),
      AnalyticsMetric(
        label: 'Active Clients',
        value: data.activeClients.toString(),
        caption: 'Currently active',
        icon: Iconsax.people,
        color: AppColors.primaryBlue,
      ),
      AnalyticsMetric(
        label: 'Active Projects',
        value: data.activeProjects.toString(),
        caption: 'In delivery',
        icon: Iconsax.box,
        color: AppColors.warningAmber,
      ),
      AnalyticsMetric(
        label: 'Pending Payments',
        value: CurrencyUtils.format(data.pendingPayments),
        caption: 'Open invoice balance',
        icon: Iconsax.receipt_2,
        color: AppColors.errorRed,
      ),
      AnalyticsMetric(
        label: 'Support Response',
        value: '${data.supportResponseHours.toStringAsFixed(1)}h',
        caption: 'Avg resolved ticket time',
        icon: Iconsax.message_question,
        color: AppColors.infoPurple,
      ),
    ];
  }

  Future<List<Map<String, dynamic>>> _rows(String table) async {
    return _rowsWithSelect(table, '*');
  }

  Future<List<Map<String, dynamic>>> _rowsWithSelect(
    String table,
    String select,
  ) async {
    final client = SupabaseService.client;
    if (client == null) return const [];

    try {
      final rows = await client.from(table).select(select);
      return rows.map((row) => Map<String, dynamic>.from(row)).toList();
    } catch (_) {
      return const [];
    }
  }

  List<AnalyticsBreakdown> _breakdown(
    Iterable<Map<String, dynamic>> rows,
    String key,
  ) {
    final counts = <String, int>{};
    for (final row in rows) {
      final raw = row[key]?.toString();
      final label = raw == null || raw.isEmpty ? 'Unknown' : raw;
      counts[label] = (counts[label] ?? 0) + 1;
    }
    final values = [
      for (final entry in counts.entries)
        AnalyticsBreakdown(label: _label(entry.key), value: entry.value),
    ]..sort((a, b) => b.value.compareTo(a.value));
    return values;
  }

  List<AnalyticsPoint> _bucketSeries({
    required List<Map<String, dynamic>> rows,
    required AnalyticsDateRange range,
    required String dateKey,
    required String valueKey,
  }) {
    final totalDays = range.end.difference(range.start).inDays.abs() + 1;
    final bucketCount = totalDays <= 7 ? totalDays.clamp(1, 7) : 7;
    final bucketSize = (totalDays / bucketCount).ceil().clamp(1, 9999);
    final buckets = List<num>.filled(bucketCount, 0);

    for (final row in rows) {
      final date = _date(row[dateKey]);
      if (date == null || !range.contains(date)) continue;
      final index = date.difference(range.start).inDays ~/ bucketSize;
      final safeIndex = index.clamp(0, bucketCount - 1);
      buckets[safeIndex] += _num(row[valueKey]);
    }

    return [
      for (var index = 0; index < bucketCount; index++)
        AnalyticsPoint(
          label: _shortDate(
            range.start.add(Duration(days: index * bucketSize)),
          ),
          value: buckets[index],
        ),
    ];
  }

  List<AnalyticsPoint> _conversionTrend(
    List<Map<String, dynamic>> leads,
    AnalyticsDateRange range,
  ) {
    final buckets = _bucketSeries(
      rows: leads,
      range: range,
      dateKey: 'created_at',
      valueKey: 'lead_score',
    );

    return [
      for (final bucket in buckets)
        AnalyticsPoint(
          label: bucket.label,
          value: _bucketConversion(leads, range, bucket.label),
        ),
    ];
  }

  num _bucketConversion(
    List<Map<String, dynamic>> leads,
    AnalyticsDateRange range,
    String label,
  ) {
    final matching = leads.where((row) {
      final date = _date(row['created_at']);
      return date != null && _shortDate(date) == label && range.contains(date);
    }).toList();
    if (matching.isEmpty) return 0;
    final won = matching
        .where((row) => row['status']?.toString() == 'won')
        .length;
    return _percent(won, matching.length);
  }

  List<AgentPerformance> _agentPerformance(List<Map<String, dynamic>> leads) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final lead in leads) {
      final profile = lead['profiles'];
      final name = profile is Map
          ? profile['full_name']?.toString() ?? 'Unassigned'
          : 'Unassigned';
      grouped.putIfAbsent(name, () => []).add(lead);
    }

    final rows = [
      for (final entry in grouped.entries)
        AgentPerformance(
          agentName: entry.key,
          assignedLeads: entry.value.length,
          wonLeads: entry.value
              .where((lead) => lead['status']?.toString() == 'won')
              .length,
          conversionRate: _percent(
            entry.value
                .where((lead) => lead['status']?.toString() == 'won')
                .length,
            entry.value.length,
          ),
        ),
    ]..sort((a, b) => b.assignedLeads.compareTo(a.assignedLeads));
    return rows;
  }

  List<PartnerPerformance> _topPartners(List<Map<String, dynamic>> referrals) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final referral in referrals) {
      final partner = referral['referral_partners'];
      final profile = partner is Map ? partner['profiles'] : null;
      final name = profile is Map
          ? profile['full_name']?.toString()
          : partner is Map
          ? partner['referral_code']?.toString()
          : null;
      grouped.putIfAbsent(name ?? 'Partner', () => []).add(referral);
    }

    final rows = [
      for (final entry in grouped.entries)
        PartnerPerformance(
          partnerName: entry.key,
          conversions: entry.value
              .where(
                (row) =>
                    row['status']?.toString() == 'converted' ||
                    row['status']?.toString() == 'won',
              )
              .length,
          commission: _sum(entry.value, 'commission_amount'),
        ),
    ]..sort((a, b) => b.commission.compareTo(a.commission));
    return rows;
  }

  List<AnalyticsBreakdown> _onTimeVsDelayed(
    List<Map<String, dynamic>> projects,
  ) {
    final now = DateTime.now();
    var delayed = 0;
    var onTime = 0;
    for (final project in projects) {
      final due = _date(project['due_date']);
      final status = project['status']?.toString() ?? 'active';
      if (due != null && due.isBefore(now) && status != 'completed') {
        delayed++;
      } else {
        onTime++;
      }
    }

    return [
      AnalyticsBreakdown(label: 'On Time', value: onTime),
      AnalyticsBreakdown(label: 'Delayed', value: delayed),
    ];
  }

  num _averageDeliveryDays(List<Map<String, dynamic>> projects) {
    final completed = projects.where(
      (project) => project['status']?.toString() == 'completed',
    );
    final durations = <int>[];
    for (final project in completed) {
      final start =
          _date(project['start_date']) ?? _date(project['created_at']);
      final end = _date(project['updated_at']);
      if (start != null && end != null) {
        durations.add(end.difference(start).inDays.abs());
      }
    }
    if (durations.isEmpty) return 0;
    return durations.reduce((a, b) => a + b) / durations.length;
  }

  List<AnalyticsBreakdown> _teamWorkload(
    List<Map<String, dynamic>> tasks,
    AnalyticsDateRange range,
  ) {
    final grouped = <String, int>{};
    for (final task in tasks) {
      final date = _date(task['created_at']);
      if (date != null && !range.contains(date)) continue;
      final profile = task['profiles'];
      final name = profile is Map
          ? profile['full_name']?.toString() ?? 'Unassigned'
          : 'Unassigned';
      grouped[name] = (grouped[name] ?? 0) + 1;
    }

    final rows = [
      for (final entry in grouped.entries)
        AnalyticsBreakdown(label: entry.key, value: entry.value),
    ]..sort((a, b) => b.value.compareTo(a.value));
    return rows.take(8).toList();
  }

  num _pendingPayments(
    List<Map<String, dynamic>> invoices,
    List<Map<String, dynamic>> payments,
  ) {
    final paidByInvoice = <String, num>{};
    for (final payment in payments) {
      final invoiceId = payment['invoice_id']?.toString();
      if (invoiceId == null) continue;
      paidByInvoice[invoiceId] =
          (paidByInvoice[invoiceId] ?? 0) + _num(payment['amount']);
    }

    num total = 0;
    for (final invoice in invoices) {
      final status = invoice['status']?.toString();
      if (status == 'paid') continue;
      final invoiceId = invoice['id']?.toString();
      final amount = _num(invoice['amount']);
      final paid = invoiceId == null ? 0 : paidByInvoice[invoiceId] ?? 0;
      total += (amount - paid).clamp(0, amount);
    }
    return total;
  }

  num _supportResponseHours(List<Map<String, dynamic>> tickets) {
    final resolved = tickets.where(
      (row) => row['status']?.toString() == 'resolved',
    );
    final hours = <num>[];
    for (final ticket in resolved) {
      final created = _date(ticket['created_at']);
      final updated = _date(ticket['updated_at']);
      if (created != null && updated != null) {
        hours.add(updated.difference(created).inMinutes.abs() / 60);
      }
    }
    if (hours.isEmpty) return 0;
    return hours.reduce((a, b) => a + b) / hours.length;
  }

  num _sum(Iterable<Map<String, dynamic>> rows, String key) {
    return rows.fold<num>(0, (sum, row) => sum + _num(row[key]));
  }

  num _percent(num value, num total) {
    if (total <= 0) return 0;
    return (value / total) * 100;
  }

  num _num(dynamic value) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value) ?? 0;
    return 0;
  }

  DateTime? _date(dynamic value) {
    if (value is DateTime) return value;
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
    return null;
  }

  String _shortDate(DateTime value) {
    return '${value.month}/${value.day}';
  }

  String _label(String value) {
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .map((part) {
          if (part.isEmpty) return part;
          return '${part[0].toUpperCase()}${part.substring(1)}';
        })
        .join(' ');
  }
}
