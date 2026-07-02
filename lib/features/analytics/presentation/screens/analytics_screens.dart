import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_avatar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../domain/analytics_models.dart';
import '../providers/analytics_providers.dart';

class BusinessOverviewScreen extends ConsumerStatefulWidget {
  const BusinessOverviewScreen({super.key});

  @override
  ConsumerState<BusinessOverviewScreen> createState() =>
      _BusinessOverviewScreenState();
}

class _BusinessOverviewScreenState
    extends ConsumerState<BusinessOverviewScreen> {
  var _range = AnalyticsDateRange.thisMonth();

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(businessOverviewProvider(_range));

    return Scaffold(
      appBar: KAppBar(
        title: 'Analytics',
        actions: [
          IconButton(
            tooltip: 'Sales',
            icon: const Icon(Iconsax.chart, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/analytics/sales'),
          ),
          IconButton(
            tooltip: 'Referrals',
            icon: const Icon(Iconsax.share, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/analytics/referrals'),
          ),
          IconButton(
            tooltip: 'Projects',
            icon: const Icon(Iconsax.box, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/analytics/projects'),
          ),
        ],
      ),
      body: overview.when(
        data: (data) {
          final metrics = ref
              .read(analyticsRepositoryProvider)
              .overviewMetrics(data);
          return RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(businessOverviewProvider(_range)),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _RangeSelector(range: _range, onChanged: _setRange),
                const SizedBox(height: AppSpacing.md),
                _MetricGrid(metrics: metrics),
                const SizedBox(height: AppSpacing.md),
                _LineChartCard(
                  title: 'Revenue',
                  points: data.revenueTrend,
                  valueLabel: (value) => CurrencyUtils.format(value),
                  color: AppColors.successGreen,
                ),
                const SizedBox(height: AppSpacing.md),
                _PieChartCard(
                  title: 'Leads by Source',
                  values: data.leadsBySource,
                ),
              ],
            ),
          );
        },
        loading: () => const _AnalyticsLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Business analytics could not load',
          onRetry: () => ref.invalidate(businessOverviewProvider(_range)),
        ),
      ),
    );
  }

  void _setRange(AnalyticsDateRange range) {
    setState(() => _range = range);
  }
}

class SalesAnalyticsScreen extends ConsumerStatefulWidget {
  const SalesAnalyticsScreen({super.key});

  @override
  ConsumerState<SalesAnalyticsScreen> createState() =>
      _SalesAnalyticsScreenState();
}

class _SalesAnalyticsScreenState extends ConsumerState<SalesAnalyticsScreen> {
  var _range = AnalyticsDateRange.thisMonth();

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(salesAnalyticsProvider(_range));

    return Scaffold(
      appBar: const KAppBar(title: 'Sales Analytics', showBack: true),
      body: analytics.when(
        data: (data) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(salesAnalyticsProvider(_range)),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _RangeSelector(range: _range, onChanged: _setRange),
              const SizedBox(height: AppSpacing.md),
              _BarChartCard(
                title: 'Leads by Status',
                values: data.leadsByStatus,
              ),
              const SizedBox(height: AppSpacing.md),
              _HorizontalBreakdownCard(
                title: 'Leads by Country',
                values: data.leadsByCountry,
                emptyTitle: 'No country data',
              ),
              const SizedBox(height: AppSpacing.md),
              _LineChartCard(
                title: 'Conversion Trend',
                points: data.conversionTrend,
                valueLabel: (value) => '${value.toStringAsFixed(0)}%',
                color: AppColors.primaryBlue,
              ),
              const SizedBox(height: AppSpacing.md),
              _AgentPerformanceTable(agents: data.agentPerformance),
            ],
          ),
        ),
        loading: () => const _AnalyticsLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Sales analytics could not load',
          onRetry: () => ref.invalidate(salesAnalyticsProvider(_range)),
        ),
      ),
    );
  }

  void _setRange(AnalyticsDateRange range) {
    setState(() => _range = range);
  }
}

class ReferralAnalyticsScreen extends ConsumerStatefulWidget {
  const ReferralAnalyticsScreen({super.key});

  @override
  ConsumerState<ReferralAnalyticsScreen> createState() =>
      _ReferralAnalyticsScreenState();
}

class _ReferralAnalyticsScreenState
    extends ConsumerState<ReferralAnalyticsScreen> {
  var _range = AnalyticsDateRange.thisMonth();

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(referralAnalyticsProvider(_range));

    return Scaffold(
      appBar: const KAppBar(title: 'Referral Analytics', showBack: true),
      body: analytics.when(
        data: (data) => RefreshIndicator(
          onRefresh: () async =>
              ref.invalidate(referralAnalyticsProvider(_range)),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _RangeSelector(range: _range, onChanged: _setRange),
              const SizedBox(height: AppSpacing.md),
              _TopPartnersCard(partners: data.topPartners),
              const SizedBox(height: AppSpacing.md),
              _LineChartCard(
                title: 'Referral Revenue',
                points: data.revenueTrend,
                valueLabel: (value) => CurrencyUtils.format(value),
                color: AppColors.infoPurple,
              ),
              const SizedBox(height: AppSpacing.md),
              _StackedCommissionCard(values: data.commissionStatus),
            ],
          ),
        ),
        loading: () => const _AnalyticsLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Referral analytics could not load',
          onRetry: () => ref.invalidate(referralAnalyticsProvider(_range)),
        ),
      ),
    );
  }

  void _setRange(AnalyticsDateRange range) {
    setState(() => _range = range);
  }
}

class ProjectAnalyticsScreen extends ConsumerStatefulWidget {
  const ProjectAnalyticsScreen({super.key});

  @override
  ConsumerState<ProjectAnalyticsScreen> createState() =>
      _ProjectAnalyticsScreenState();
}

class _ProjectAnalyticsScreenState
    extends ConsumerState<ProjectAnalyticsScreen> {
  var _range = AnalyticsDateRange.thisMonth();

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(projectAnalyticsProvider(_range));

    return Scaffold(
      appBar: const KAppBar(title: 'Project Analytics', showBack: true),
      body: analytics.when(
        data: (data) => RefreshIndicator(
          onRefresh: () async =>
              ref.invalidate(projectAnalyticsProvider(_range)),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _RangeSelector(range: _range, onChanged: _setRange),
              const SizedBox(height: AppSpacing.md),
              _PieChartCard(
                title: 'Projects by Status',
                values: data.projectsByStatus,
                isDonut: true,
              ),
              const SizedBox(height: AppSpacing.md),
              _BarChartCard(
                title: 'On-time vs Delayed',
                values: data.onTimeVsDelayed,
              ),
              const SizedBox(height: AppSpacing.md),
              _SingleMetricCard(
                label: 'Average Delivery Time',
                value: '${data.averageDeliveryDays.toStringAsFixed(1)} days',
                icon: Iconsax.timer,
                color: AppColors.warningAmber,
              ),
              const SizedBox(height: AppSpacing.md),
              _HorizontalBreakdownCard(
                title: 'Team Workload',
                values: data.teamWorkload,
                emptyTitle: 'No task workload',
              ),
            ],
          ),
        ),
        loading: () => const _AnalyticsLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Project analytics could not load',
          onRetry: () => ref.invalidate(projectAnalyticsProvider(_range)),
        ),
      ),
    );
  }

  void _setRange(AnalyticsDateRange range) {
    setState(() => _range = range);
  }
}

class _RangeSelector extends StatelessWidget {
  const _RangeSelector({required this.range, required this.onChanged});

  final AnalyticsDateRange range;
  final ValueChanged<AnalyticsDateRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = [
      AnalyticsDateRange.thisWeek(),
      AnalyticsDateRange.thisMonth(),
      AnalyticsDateRange.thisQuarter(),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final option in options) ...[
                ChoiceChip(
                  label: Text(option.label),
                  selected: range.label == option.label,
                  onSelected: (_) => onChanged(option),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
              ActionChip(
                avatar: const Icon(Iconsax.calendar, size: 16),
                label: const Text('Custom'),
                onPressed: () => _pickCustom(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${_dateText(range.start)} - ${_dateText(range.end)}',
          style: AppTypography.caption,
        ),
      ],
    );
  }

  Future<void> _pickCustom(BuildContext context) async {
    final start = await showDatePicker(
      context: context,
      initialDate: range.start,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (start == null || !context.mounted) return;

    final end = await showDatePicker(
      context: context,
      initialDate: range.end.isBefore(start) ? start : range.end,
      firstDate: start,
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (end == null) return;

    onChanged(
      range.custom(
        start: DateTime(start.year, start.month, start.day),
        end: DateTime(end.year, end.month, end.day, 23, 59, 59),
      ),
    );
  }

  String _dateText(DateTime value) {
    return '${value.month}/${value.day}/${value.year}';
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.metrics});

  final List<AnalyticsMetric> metrics;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: metrics.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppSpacing.sm,
        mainAxisSpacing: AppSpacing.sm,
        childAspectRatio: 1.35,
      ),
      itemBuilder: (context, index) => _MetricCard(metric: metrics[index]),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric});

  final AnalyticsMetric metric;

  @override
  Widget build(BuildContext context) {
    return KCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(metric.icon, color: metric.color, size: 20),
          const Spacer(),
          Text(
            metric.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.subtitle,
          ),
          Text(
            metric.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
          Text(
            metric.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.micro,
          ),
        ],
      ),
    );
  }
}

class _SingleMetricCard extends StatelessWidget {
  const _SingleMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: AppTypography.title),
                Text(label, style: AppTypography.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LineChartCard extends StatelessWidget {
  const _LineChartCard({
    required this.title,
    required this.points,
    required this.valueLabel,
    required this.color,
  });

  final String title;
  final List<AnalyticsPoint> points;
  final String Function(num value) valueLabel;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return _ChartEmpty(title: title, icon: Iconsax.chart);
    }

    final maxValue = points.fold<num>(0, (max, point) {
      return point.value > max ? point.value : max;
    });
    final maxY = math.max(1.0, (maxValue * 1.25).toDouble());

    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 210,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: maxY,
                gridData: FlGridData(show: true, drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                titlesData: _chartTitles(points),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (final (index, point) in points.indexed)
                        FlSpot(index.toDouble(), point.value.toDouble()),
                    ],
                    isCurved: true,
                    color: color,
                    barWidth: 3,
                    dotData: FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: color.withValues(alpha: 0.12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Latest ${valueLabel(points.last.value)}',
            style: AppTypography.caption,
          ),
        ],
      ),
    );
  }
}

class _BarChartCard extends StatelessWidget {
  const _BarChartCard({required this.title, required this.values});

  final String title;
  final List<AnalyticsBreakdown> values;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return _ChartEmpty(title: title, icon: Iconsax.chart);
    }

    final maxValue = values.fold<num>(0, (max, item) {
      return item.value > max ? item.value : max;
    });

    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 220,
            child: BarChart(
              BarChartData(
                maxY: math.max(1.0, (maxValue * 1.2).toDouble()),
                gridData: FlGridData(show: true, drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                titlesData: _barTitles(values),
                barGroups: [
                  for (final (index, item) in values.take(7).indexed)
                    BarChartGroupData(
                      x: index,
                      barRods: [
                        BarChartRodData(
                          toY: item.value.toDouble(),
                          color: _palette[index % _palette.length],
                          width: 18,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PieChartCard extends StatelessWidget {
  const _PieChartCard({
    required this.title,
    required this.values,
    this.isDonut = false,
  });

  final String title;
  final List<AnalyticsBreakdown> values;
  final bool isDonut;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return _ChartEmpty(title: title, icon: Iconsax.chart);
    }
    final total = values.fold<num>(0, (sum, item) => sum + item.value);

    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 210,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: isDonut ? 42 : 0,
                sectionsSpace: 2,
                sections: [
                  for (final (index, item) in values.take(6).indexed)
                    PieChartSectionData(
                      value: item.value.toDouble(),
                      color: _palette[index % _palette.length],
                      radius: 72,
                      title: total == 0
                          ? ''
                          : '${((item.value / total) * 100).toStringAsFixed(0)}%',
                      titleStyle: AppTypography.micro.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _Legend(values: values),
        ],
      ),
    );
  }
}

class _HorizontalBreakdownCard extends StatelessWidget {
  const _HorizontalBreakdownCard({
    required this.title,
    required this.values,
    required this.emptyTitle,
  });

  final String title;
  final List<AnalyticsBreakdown> values;
  final String emptyTitle;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return _ChartEmpty(title: emptyTitle, icon: Iconsax.chart);
    }
    final maxValue = values.fold<num>(0, (max, item) {
      return item.value > max ? item.value : max;
    });

    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.md),
          for (final (index, item) in values.take(8).indexed) ...[
            Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: maxValue == 0 ? 0 : item.value / maxValue,
                      minHeight: 10,
                      color: _palette[index % _palette.length],
                      backgroundColor: AppColors.lightGray,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(item.value.toStringAsFixed(0), style: AppTypography.micro),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _AgentPerformanceTable extends StatelessWidget {
  const _AgentPerformanceTable({required this.agents});

  final List<AgentPerformance> agents;

  @override
  Widget build(BuildContext context) {
    if (agents.isEmpty) {
      return const _ChartEmpty(
        title: 'Agent Performance',
        icon: Iconsax.people,
      );
    }

    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Agent Performance', style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.sm),
          for (final agent in agents.take(8)) ...[
            Row(
              children: [
                KAvatar(
                  initials: _initials(agent.agentName),
                  size: KAvatarSize.small,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    agent.agentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body,
                  ),
                ),
                Text(
                  '${agent.assignedLeads} leads',
                  style: AppTypography.caption,
                ),
                const SizedBox(width: AppSpacing.sm),
                KBadge(
                  label: '${agent.conversionRate.toStringAsFixed(0)}%',
                  type: KBadgeType.info,
                ),
              ],
            ),
            const Divider(height: AppSpacing.lg),
          ],
        ],
      ),
    );
  }
}

class _TopPartnersCard extends StatelessWidget {
  const _TopPartnersCard({required this.partners});

  final List<PartnerPerformance> partners;

  @override
  Widget build(BuildContext context) {
    if (partners.isEmpty) {
      return const _ChartEmpty(title: 'Top Partners', icon: Iconsax.share);
    }

    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Top Partners', style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.sm),
          for (final (index, partner) in partners.take(8).indexed) ...[
            Row(
              children: [
                KAvatar(
                  initials: (index + 1).toString(),
                  size: KAvatarSize.small,
                  backgroundColor: AppColors.lightBlue,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(partner.partnerName, style: AppTypography.body),
                      Text(
                        '${partner.conversions} conversions',
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
                Text(
                  CurrencyUtils.format(partner.commission),
                  style: AppTypography.body.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const Divider(height: AppSpacing.lg),
          ],
        ],
      ),
    );
  }
}

class _StackedCommissionCard extends StatelessWidget {
  const _StackedCommissionCard({required this.values});

  final List<AnalyticsBreakdown> values;

  @override
  Widget build(BuildContext context) {
    final paid = values
        .where((item) => item.label == 'Paid')
        .fold<num>(0, (sum, item) => sum + item.value);
    final pending = values
        .where((item) => item.label == 'Pending')
        .fold<num>(0, (sum, item) => sum + item.value);
    final total = paid + pending;

    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Commission Paid vs Pending', style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Row(
              children: [
                Expanded(
                  flex: total == 0 ? 1 : math.max(1, paid.round()),
                  child: Container(height: 20, color: AppColors.successGreen),
                ),
                Expanded(
                  flex: total == 0 ? 1 : math.max(1, pending.round()),
                  child: Container(height: 20, color: AppColors.warningAmber),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(child: Text('Paid ${CurrencyUtils.format(paid)}')),
              Expanded(child: Text('Pending ${CurrencyUtils.format(pending)}')),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.values});

  final List<AnalyticsBreakdown> values;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        for (final (index, item) in values.take(6).indexed)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: _palette[index % _palette.length],
                  shape: BoxShape.circle,
                ),
                child: const SizedBox(width: 8, height: 8),
              ),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                '${item.label} (${item.value.toStringAsFixed(0)})',
                style: AppTypography.micro,
              ),
            ],
          ),
      ],
    );
  }
}

class _ChartEmpty extends StatelessWidget {
  const _ChartEmpty({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: KEmptyState(
        icon: icon,
        title: title,
        subtitle: 'No data available for this range.',
      ),
    );
  }
}

class _AnalyticsLoadingList extends StatelessWidget {
  const _AnalyticsLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        KShimmer(child: SizedBox(height: 92, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 220, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 220, width: double.infinity)),
      ],
    );
  }
}

FlTitlesData _chartTitles(List<AnalyticsPoint> points) {
  return FlTitlesData(
    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 28,
        interval: 1,
        getTitlesWidget: (value, meta) {
          final index = value.toInt();
          if (index < 0 || index >= points.length) {
            return const SizedBox.shrink();
          }
          if (points.length > 5 && index.isOdd) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(points[index].label, style: AppTypography.micro),
          );
        },
      ),
    ),
  );
}

FlTitlesData _barTitles(List<AnalyticsBreakdown> values) {
  return FlTitlesData(
    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 42,
        getTitlesWidget: (value, meta) {
          final index = value.toInt();
          if (index < 0 || index >= values.length) {
            return const SizedBox.shrink();
          }
          final label = values[index].label;
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SizedBox(
              width: 54,
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.micro,
              ),
            ),
          );
        },
      ),
    ),
  );
}

String _initials(String value) {
  final parts = value
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'A';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
      .toUpperCase();
}

const _palette = [
  AppColors.primaryBlue,
  AppColors.successGreen,
  AppColors.warningAmber,
  AppColors.infoPurple,
  AppColors.errorRed,
  AppColors.darkNavy,
];
