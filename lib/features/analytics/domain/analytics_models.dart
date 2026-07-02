import 'package:flutter/material.dart';

class AnalyticsDateRange {
  const AnalyticsDateRange({
    required this.label,
    required this.start,
    required this.end,
  });

  final String label;
  final DateTime start;
  final DateTime end;

  static AnalyticsDateRange thisWeek() {
    final now = DateTime.now();
    final start = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    return AnalyticsDateRange(label: 'This Week', start: start, end: now);
  }

  static AnalyticsDateRange thisMonth() {
    final now = DateTime.now();
    return AnalyticsDateRange(
      label: 'This Month',
      start: DateTime(now.year, now.month),
      end: now,
    );
  }

  static AnalyticsDateRange thisQuarter() {
    final now = DateTime.now();
    final quarterStartMonth = ((now.month - 1) ~/ 3) * 3 + 1;
    return AnalyticsDateRange(
      label: 'This Quarter',
      start: DateTime(now.year, quarterStartMonth),
      end: now,
    );
  }

  AnalyticsDateRange custom({required DateTime start, required DateTime end}) {
    return AnalyticsDateRange(label: 'Custom', start: start, end: end);
  }

  bool contains(DateTime value) {
    return !value.isBefore(start) && !value.isAfter(end);
  }

  @override
  bool operator ==(Object other) {
    return other is AnalyticsDateRange &&
        other.label == label &&
        other.start == start &&
        other.end == end;
  }

  @override
  int get hashCode => Object.hash(label, start, end);
}

class AnalyticsMetric {
  const AnalyticsMetric({
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color color;
}

class AnalyticsPoint {
  const AnalyticsPoint({required this.label, required this.value});

  final String label;
  final num value;
}

class AnalyticsBreakdown {
  const AnalyticsBreakdown({
    required this.label,
    required this.value,
    this.secondaryValue,
  });

  final String label;
  final num value;
  final num? secondaryValue;
}

class BusinessOverviewData {
  const BusinessOverviewData({
    required this.totalRevenue,
    required this.monthlyRevenue,
    required this.leadsGenerated,
    required this.leadConversionRate,
    required this.activeClients,
    required this.activeProjects,
    required this.pendingPayments,
    required this.supportResponseHours,
    required this.revenueTrend,
    required this.leadsBySource,
  });

  final num totalRevenue;
  final num monthlyRevenue;
  final int leadsGenerated;
  final num leadConversionRate;
  final int activeClients;
  final int activeProjects;
  final num pendingPayments;
  final num supportResponseHours;
  final List<AnalyticsPoint> revenueTrend;
  final List<AnalyticsBreakdown> leadsBySource;
}

class SalesAnalyticsData {
  const SalesAnalyticsData({
    required this.leadsByStatus,
    required this.leadsByCountry,
    required this.conversionTrend,
    required this.agentPerformance,
  });

  final List<AnalyticsBreakdown> leadsByStatus;
  final List<AnalyticsBreakdown> leadsByCountry;
  final List<AnalyticsPoint> conversionTrend;
  final List<AgentPerformance> agentPerformance;
}

class AgentPerformance {
  const AgentPerformance({
    required this.agentName,
    required this.assignedLeads,
    required this.wonLeads,
    required this.conversionRate,
  });

  final String agentName;
  final int assignedLeads;
  final int wonLeads;
  final num conversionRate;
}

class ReferralAnalyticsData {
  const ReferralAnalyticsData({
    required this.topPartners,
    required this.revenueTrend,
    required this.commissionStatus,
  });

  final List<PartnerPerformance> topPartners;
  final List<AnalyticsPoint> revenueTrend;
  final List<AnalyticsBreakdown> commissionStatus;
}

class PartnerPerformance {
  const PartnerPerformance({
    required this.partnerName,
    required this.conversions,
    required this.commission,
  });

  final String partnerName;
  final int conversions;
  final num commission;
}

class ProjectAnalyticsData {
  const ProjectAnalyticsData({
    required this.projectsByStatus,
    required this.onTimeVsDelayed,
    required this.averageDeliveryDays,
    required this.teamWorkload,
  });

  final List<AnalyticsBreakdown> projectsByStatus;
  final List<AnalyticsBreakdown> onTimeVsDelayed;
  final num averageDeliveryDays;
  final List<AnalyticsBreakdown> teamWorkload;
}
