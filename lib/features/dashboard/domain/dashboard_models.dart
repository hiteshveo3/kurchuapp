import 'package:flutter/material.dart';

import '../../../core/widgets/k_badge.dart';

class DashboardMetric {
  const DashboardMetric({
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.color,
    this.isMoney = false,
  });

  final String label;
  final num value;
  final String caption;
  final IconData icon;
  final Color color;
  final bool isMoney;
}

class DashboardAction {
  const DashboardAction({
    required this.label,
    required this.icon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final String route;
}

class DashboardInsight {
  const DashboardInsight({required this.text, required this.route});

  final String text;
  final String route;
}

class DashboardProject {
  const DashboardProject({
    required this.name,
    required this.progress,
    required this.milestone,
    required this.deadline,
    required this.route,
  });

  final String name;
  final double progress;
  final String milestone;
  final String deadline;
  final String route;
}

class DashboardInvoice {
  const DashboardInvoice({
    required this.number,
    required this.amount,
    required this.dueDate,
    required this.route,
  });

  final String number;
  final num amount;
  final String dueDate;
  final String route;
}

class DashboardMessage {
  const DashboardMessage({
    required this.sender,
    required this.preview,
    required this.time,
    required this.route,
  });

  final String sender;
  final String preview;
  final String time;
  final String route;
}

class DashboardReferral {
  const DashboardReferral({
    required this.business,
    required this.status,
    required this.commission,
    required this.badgeType,
  });

  final String business;
  final String status;
  final String commission;
  final KBadgeType badgeType;
}

class DashboardTask {
  const DashboardTask({
    required this.title,
    required this.project,
    required this.priority,
    required this.badgeType,
    required this.route,
  });

  final String title;
  final String project;
  final String priority;
  final KBadgeType badgeType;
  final String route;
}

class AdminDashboardData {
  const AdminDashboardData({
    required this.metrics,
    required this.actions,
    required this.insights,
    required this.revenueTrend,
    required this.pipeline,
    required this.activity,
  });

  final List<DashboardMetric> metrics;
  final List<DashboardAction> actions;
  final List<DashboardInsight> insights;
  final List<int> revenueTrend;
  final List<DashboardReferral> pipeline;
  final List<DashboardMessage> activity;
}

class ClientDashboardData {
  const ClientDashboardData({
    required this.planName,
    required this.packageName,
    required this.planStatus,
    required this.metrics,
    required this.projects,
    required this.invoices,
    required this.actions,
    required this.messages,
  });

  final String planName;
  final String packageName;
  final String planStatus;
  final List<DashboardMetric> metrics;
  final List<DashboardProject> projects;
  final List<DashboardInvoice> invoices;
  final List<DashboardAction> actions;
  final List<DashboardMessage> messages;
}

class PartnerDashboardData {
  const PartnerDashboardData({
    required this.referralLink,
    required this.metrics,
    required this.availableBalance,
    required this.pendingBalance,
    required this.paidBalance,
    required this.referrals,
  });

  final String referralLink;
  final List<DashboardMetric> metrics;
  final num availableBalance;
  final num pendingBalance;
  final num paidBalance;
  final List<DashboardReferral> referrals;
}

class TeamDashboardData {
  const TeamDashboardData({
    required this.tasksDueToday,
    required this.overdueTasks,
    required this.tasks,
    required this.actions,
    required this.projects,
    required this.messages,
  });

  final int tasksDueToday;
  final int overdueTasks;
  final List<DashboardTask> tasks;
  final List<DashboardAction> actions;
  final List<DashboardProject> projects;
  final List<DashboardMessage> messages;
}
