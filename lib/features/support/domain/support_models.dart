import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/k_badge.dart';

const ticketFilterOptions = {
  'all': 'All',
  'open': 'Open',
  'in_progress': 'In Progress',
  'resolved': 'Resolved',
  'urgent': 'Urgent',
};

const ticketCategoryValues = [
  'technical',
  'billing',
  'feature_request',
  'general',
  'project_issue',
];

const ticketPriorityValues = ['low', 'medium', 'high', 'urgent'];

const ticketStatusValues = [
  'open',
  'in_progress',
  'waiting_client',
  'resolved',
];

const knowledgeCategories = [
  'general',
  'billing',
  'projects',
  'technical',
  'getting_started',
];

String ticketCategoryLabel(String value) {
  return switch (value) {
    'technical' => 'Technical',
    'billing' => 'Billing',
    'feature_request' => 'Feature Request',
    'project_issue' => 'Project Issue',
    'getting_started' => 'Getting Started',
    _ => value.replaceAll('_', ' '),
  };
}

String ticketPriorityLabel(String value) {
  return switch (value) {
    'low' => 'Low',
    'medium' => 'Medium',
    'high' => 'High',
    'urgent' => 'Urgent',
    _ => value.replaceAll('_', ' '),
  };
}

String ticketStatusLabel(String value) {
  return switch (value) {
    'open' => 'Open',
    'in_progress' => 'In Progress',
    'waiting_client' => 'Waiting Client',
    'resolved' => 'Resolved',
    _ => value.replaceAll('_', ' '),
  };
}

Color ticketPriorityColor(String value) {
  return switch (value) {
    'urgent' => AppColors.errorRed,
    'high' => AppColors.warningAmber,
    'medium' => AppColors.primaryBlue,
    _ => AppColors.successGreen,
  };
}

class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.category,
    required this.subject,
    required this.description,
    required this.priority,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.clientId,
    this.clientName,
    this.projectId,
    this.projectName,
    this.assignedTo,
    this.assignedAgentName,
    this.slaDeadline,
    this.resolvedAt,
    this.clientRating,
    this.aiSummary,
    this.attachmentName,
  });

  final String id;
  final String? clientId;
  final String? clientName;
  final String? projectId;
  final String? projectName;
  final String? assignedTo;
  final String? assignedAgentName;
  final String category;
  final String subject;
  final String description;
  final String priority;
  final String status;
  final DateTime? slaDeadline;
  final DateTime? resolvedAt;
  final int? clientRating;
  final String? aiSummary;
  final String? attachmentName;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get displayClient => clientName ?? 'Client';
  String get displayProject => projectName ?? 'No project';
  String get displayAgent => assignedAgentName ?? 'Unassigned';

  bool get isUrgent => priority == 'urgent';
  bool get isResolved => status == 'resolved';
  bool get isOverdue =>
      !isResolved &&
      slaDeadline != null &&
      DateTime.now().isAfter(slaDeadline!);

  KBadgeType get statusBadge {
    return switch (status) {
      'resolved' => KBadgeType.success,
      'waiting_client' => KBadgeType.warning,
      'in_progress' => KBadgeType.info,
      'open' => KBadgeType.draft,
      _ => KBadgeType.draft,
    };
  }

  KBadgeType get priorityBadge {
    return switch (priority) {
      'urgent' || 'high' => KBadgeType.error,
      'medium' => KBadgeType.warning,
      _ => KBadgeType.success,
    };
  }

  SupportTicket copyWith({
    String? id,
    String? clientId,
    String? clientName,
    String? projectId,
    String? projectName,
    String? assignedTo,
    String? assignedAgentName,
    String? category,
    String? subject,
    String? description,
    String? priority,
    String? status,
    DateTime? slaDeadline,
    DateTime? resolvedAt,
    int? clientRating,
    String? aiSummary,
    String? attachmentName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SupportTicket(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      clientName: clientName ?? this.clientName,
      projectId: projectId ?? this.projectId,
      projectName: projectName ?? this.projectName,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedAgentName: assignedAgentName ?? this.assignedAgentName,
      category: category ?? this.category,
      subject: subject ?? this.subject,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      slaDeadline: slaDeadline ?? this.slaDeadline,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      clientRating: clientRating ?? this.clientRating,
      aiSummary: aiSummary ?? this.aiSummary,
      attachmentName: attachmentName ?? this.attachmentName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory SupportTicket.fromMap(Map<String, dynamic> map) {
    final client = map['clients'];
    final project = map['projects'];
    final agent = map['profiles'];

    return SupportTicket(
      id: map['id']?.toString() ?? '',
      clientId: map['client_id']?.toString(),
      clientName: client is Map
          ? (client['name'] ?? client['company_name'])?.toString()
          : map['client_name']?.toString(),
      projectId: map['project_id']?.toString(),
      projectName: project is Map
          ? project['name']?.toString()
          : map['project_name']?.toString(),
      assignedTo: map['assigned_to']?.toString(),
      assignedAgentName: agent is Map
          ? agent['full_name']?.toString()
          : map['assigned_agent_name']?.toString(),
      category: map['category']?.toString() ?? 'general',
      subject: map['subject']?.toString() ?? 'Support ticket',
      description: map['description']?.toString() ?? '',
      priority: map['priority']?.toString() ?? 'medium',
      status: map['status']?.toString() ?? 'open',
      slaDeadline: _dateOrNull(map['sla_deadline']),
      resolvedAt: _dateOrNull(map['resolved_at']),
      clientRating: _intOrNull(map['client_rating']),
      aiSummary: map['ai_summary']?.toString(),
      attachmentName: map['attachment_name']?.toString(),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
      updatedAt:
          _dateOrNull(map['updated_at']) ??
          _dateOrNull(map['created_at']) ??
          DateTime.now(),
    );
  }
}

class TicketMessage {
  const TicketMessage({
    required this.id,
    required this.ticketId,
    required this.content,
    required this.createdAt,
    this.userId,
    this.authorName,
    this.authorRole,
    this.isInternal = false,
    this.isAiGenerated = false,
    this.approvedBy,
    this.attachmentName,
    this.isMine = false,
  });

  final String id;
  final String ticketId;
  final String? userId;
  final String? authorName;
  final String? authorRole;
  final String content;
  final bool isInternal;
  final bool isAiGenerated;
  final String? approvedBy;
  final String? attachmentName;
  final bool isMine;
  final DateTime createdAt;

  String get displayAuthor {
    if (authorName == null || authorName!.trim().isEmpty) return 'Kurchu';
    return authorName!.trim();
  }

  factory TicketMessage.fromMap(
    Map<String, dynamic> map, {
    String? currentUserId,
  }) {
    final profile = map['profiles'] ?? map['users'];
    final author = profile is Map ? profile : null;
    final userId = map['user_id']?.toString();

    return TicketMessage(
      id: map['id']?.toString() ?? '',
      ticketId: map['ticket_id']?.toString() ?? '',
      userId: userId,
      authorName: (author?['full_name'] ?? author?['name'])?.toString(),
      authorRole: author?['role']?.toString(),
      content: map['content']?.toString() ?? '',
      isInternal: map['is_internal'] == true,
      isAiGenerated: map['is_ai_generated'] == true,
      approvedBy: map['approved_by']?.toString(),
      attachmentName: map['attachment_name']?.toString(),
      isMine:
          map['is_mine'] == true ||
          (currentUserId != null && userId != null && userId == currentUserId),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class KnowledgeArticle {
  const KnowledgeArticle({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    required this.isPublished,
    required this.viewCount,
    required this.createdAt,
    required this.updatedAt,
    this.tags = const [],
    this.createdBy,
  });

  final String id;
  final String title;
  final String content;
  final String category;
  final List<String> tags;
  final bool isPublished;
  final int viewCount;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory KnowledgeArticle.fromMap(Map<String, dynamic> map) {
    final rawTags = map['tags'];
    return KnowledgeArticle(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Knowledge article',
      content: map['content']?.toString() ?? '',
      category: map['category']?.toString() ?? 'general',
      tags: rawTags is List
          ? rawTags.map((tag) => tag.toString()).toList()
          : [],
      isPublished: map['is_published'] != false,
      viewCount: _intOrNull(map['view_count']) ?? 0,
      createdBy: map['created_by']?.toString(),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
      updatedAt:
          _dateOrNull(map['updated_at']) ??
          _dateOrNull(map['created_at']) ??
          DateTime.now(),
    );
  }
}

class SupportTicketDraft {
  const SupportTicketDraft({
    required this.category,
    required this.subject,
    required this.description,
    required this.priority,
    this.projectId,
    this.attachmentName,
  });

  final String category;
  final String subject;
  final String description;
  final String priority;
  final String? projectId;
  final String? attachmentName;
}

class TicketMessageDraft {
  const TicketMessageDraft({
    required this.ticketId,
    required this.content,
    this.isInternal = false,
    this.attachmentName,
  });

  final String ticketId;
  final String content;
  final bool isInternal;
  final String? attachmentName;
}

class SupportTicketBundle {
  const SupportTicketBundle({required this.ticket, required this.messages});

  final SupportTicket ticket;
  final List<TicketMessage> messages;
}

class SupportProjectOption {
  const SupportProjectOption({required this.id, required this.name});

  final String id;
  final String name;
}

int? _intOrNull(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

DateTime? _dateOrNull(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}
