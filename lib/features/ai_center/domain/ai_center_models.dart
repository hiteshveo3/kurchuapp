import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

import '../../../core/widgets/k_badge.dart';

class AiCenterDashboardData {
  const AiCenterDashboardData({
    required this.tokensUsedThisMonth,
    required this.actionsThisMonth,
    required this.leadInsights,
    required this.pendingDrafts,
    required this.automationLogs,
  });

  final int tokensUsedThisMonth;
  final int actionsThisMonth;
  final List<AiLeadInsight> leadInsights;
  final List<AiPendingDraft> pendingDrafts;
  final List<AiAutomationLog> automationLogs;
}

class AiLeadInsight {
  const AiLeadInsight({
    required this.id,
    required this.leadName,
    required this.summary,
    required this.suggestedAction,
    required this.score,
    required this.createdAt,
  });

  final String id;
  final String leadName;
  final String summary;
  final String suggestedAction;
  final int score;
  final DateTime createdAt;

  factory AiLeadInsight.fromLeadMap(Map<String, dynamic> map) {
    final companyName = map['company_name']?.toString();
    final name = companyName == null || companyName.isEmpty
        ? map['name']?.toString() ?? 'Lead'
        : companyName;
    final score = _intOrDefault(map['lead_score'], 0);
    return AiLeadInsight(
      id: map['id']?.toString() ?? '',
      leadName: name,
      summary:
          map['ai_summary']?.toString() ??
          'This lead is ready for manual review.',
      suggestedAction: score >= 80
          ? 'Send proposal'
          : score >= 60
          ? 'Schedule follow-up'
          : 'Qualify lead',
      score: score,
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class AiPendingDraft {
  const AiPendingDraft({
    required this.id,
    required this.type,
    required this.title,
    required this.status,
    required this.createdAt,
    this.route,
  });

  final String id;
  final String type;
  final String title;
  final String status;
  final String? route;
  final DateTime createdAt;

  KBadgeType get badgeType {
    return switch (type) {
      'proposal' => KBadgeType.ai,
      'ticket_reply' => KBadgeType.warning,
      _ => KBadgeType.info,
    };
  }

  factory AiPendingDraft.fromMap(Map<String, dynamic> map) {
    return AiPendingDraft(
      id: map['id']?.toString() ?? '',
      type: map['type']?.toString() ?? 'draft',
      title: map['title']?.toString() ?? 'AI draft',
      status: map['status']?.toString() ?? 'pending_review',
      route: map['route']?.toString(),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }

  factory AiPendingDraft.fromProposalMap(Map<String, dynamic> map) {
    final id = map['id']?.toString() ?? '';
    return AiPendingDraft(
      id: id,
      type: 'proposal',
      title: map['title']?.toString() ?? 'AI proposal draft',
      status: map['status']?.toString() ?? 'draft',
      route: id.isEmpty ? null : '/proposals/$id',
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }

  factory AiPendingDraft.fromTicketMessageMap(Map<String, dynamic> map) {
    final ticketId = map['ticket_id']?.toString();
    return AiPendingDraft(
      id: map['id']?.toString() ?? '',
      type: 'ticket_reply',
      title: 'AI ticket reply awaiting approval',
      status: 'pending_review',
      route: ticketId == null || ticketId.isEmpty ? null : '/support/$ticketId',
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class AiAutomationLog {
  const AiAutomationLog({
    required this.id,
    required this.type,
    required this.triggerText,
    required this.status,
    required this.createdAt,
    this.details,
  });

  final String id;
  final String type;
  final String triggerText;
  final String status;
  final String? details;
  final DateTime createdAt;

  KBadgeType get statusBadge {
    return switch (status) {
      'completed' => KBadgeType.success,
      'failed' => KBadgeType.error,
      'queued' => KBadgeType.warning,
      _ => KBadgeType.info,
    };
  }

  factory AiAutomationLog.fromMap(Map<String, dynamic> map) {
    return AiAutomationLog(
      id: map['id']?.toString() ?? '',
      type: map['type']?.toString() ?? 'Automation',
      triggerText: map['trigger_text']?.toString() ?? 'Triggered rule',
      status: map['status']?.toString() ?? 'completed',
      details: map['details']?.toString(),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class AiAutomationRule {
  const AiAutomationRule({
    required this.id,
    required this.title,
    required this.triggerText,
    required this.actionText,
    required this.isEnabled,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String triggerText;
  final String actionText;
  final bool isEnabled;
  final DateTime createdAt;
  final DateTime updatedAt;

  AiAutomationRule copyWith({bool? isEnabled, DateTime? updatedAt}) {
    return AiAutomationRule(
      id: id,
      title: title,
      triggerText: triggerText,
      actionText: actionText,
      isEnabled: isEnabled ?? this.isEnabled,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory AiAutomationRule.fromMap(Map<String, dynamic> map) {
    return AiAutomationRule(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Automation rule',
      triggerText: map['trigger_text']?.toString() ?? 'Trigger',
      actionText: map['action_text']?.toString() ?? 'Action',
      isEnabled: map['is_enabled'] != false,
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
      updatedAt:
          _dateOrNull(map['updated_at']) ??
          _dateOrNull(map['created_at']) ??
          DateTime.now(),
    );
  }
}

class AiAutomationPreset {
  const AiAutomationPreset({
    required this.title,
    required this.triggerText,
    required this.actionText,
    required this.icon,
  });

  final String title;
  final String triggerText;
  final String actionText;
  final IconData icon;
}

const aiAutomationPresets = [
  AiAutomationPreset(
    title: 'High-value Lead Alert',
    triggerText: 'Lead score > 80',
    actionText: 'Notify sales manager immediately',
    icon: Iconsax.chart,
  ),
  AiAutomationPreset(
    title: 'Overdue Invoice Reminder',
    triggerText: 'Invoice overdue > 3 days',
    actionText: 'Send payment reminder to client',
    icon: Iconsax.receipt_2,
  ),
  AiAutomationPreset(
    title: 'Project Delay Alert',
    triggerText: 'Project delayed > 2 days',
    actionText: 'Alert project manager',
    icon: Iconsax.task_square,
  ),
  AiAutomationPreset(
    title: 'Urgent Ticket Escalation',
    triggerText: 'Ticket urgent + unassigned > 30 minutes',
    actionText: 'Escalate to admin',
    icon: Iconsax.message_question,
  ),
  AiAutomationPreset(
    title: 'Inactive Client Follow-up',
    triggerText: 'Client inactive > 14 days',
    actionText: 'Suggest follow-up to sales team',
    icon: Iconsax.profile_2user,
  ),
];

class AiChatMessage {
  const AiChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String role;
  final String content;
  final DateTime createdAt;

  bool get isAssistant => role == 'assistant';

  factory AiChatMessage.fromMap(Map<String, dynamic> map) {
    return AiChatMessage(
      id: map['id']?.toString() ?? '',
      role: map['role']?.toString() ?? 'assistant',
      content: map['content']?.toString() ?? '',
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

int _intOrDefault(dynamic value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

DateTime? _dateOrNull(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}
