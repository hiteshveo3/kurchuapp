import '../../../core/widgets/k_badge.dart';

class DeliveryProject {
  const DeliveryProject({
    required this.id,
    required this.name,
    required this.status,
    required this.progress,
    required this.createdAt,
    this.clientId,
    this.clientName,
    this.description,
    this.startDate,
    this.dueDate,
    this.managerName,
  });

  final String id;
  final String name;
  final String? clientId;
  final String? clientName;
  final String? description;
  final String status;
  final int progress;
  final DateTime? startDate;
  final DateTime? dueDate;
  final String? managerName;
  final DateTime createdAt;

  KBadgeType get statusBadge {
    return switch (status) {
      'completed' => KBadgeType.success,
      'on_hold' => KBadgeType.warning,
      'delayed' => KBadgeType.error,
      'active' || 'planning' => KBadgeType.info,
      _ => KBadgeType.draft,
    };
  }

  String get statusLabel {
    return switch (status) {
      'active' => 'Active',
      'planning' => 'Planning',
      'on_hold' => 'On Hold',
      'completed' => 'Completed',
      'delayed' => 'Delayed',
      _ => status.replaceAll('_', ' '),
    };
  }

  factory DeliveryProject.fromMap(Map<String, dynamic> map) {
    final client = map['clients'];
    final manager = map['profiles'];

    return DeliveryProject(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? 'Untitled project',
      clientId: map['client_id']?.toString(),
      clientName: client is Map ? client['name']?.toString() : null,
      description: map['description']?.toString(),
      status: map['status']?.toString() ?? 'active',
      progress: _intOrDefault(map['progress'], 0),
      startDate: _dateOrNull(map['start_date']),
      dueDate: _dateOrNull(map['due_date']),
      managerName: manager is Map ? manager['full_name']?.toString() : null,
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class DeliveryMilestone {
  const DeliveryMilestone({
    required this.id,
    required this.projectId,
    required this.title,
    required this.status,
    required this.sortOrder,
    this.description,
    this.dueDate,
  });

  final String id;
  final String projectId;
  final String title;
  final String? description;
  final String status;
  final DateTime? dueDate;
  final int sortOrder;

  KBadgeType get statusBadge {
    return switch (status) {
      'completed' => KBadgeType.success,
      'in_progress' => KBadgeType.info,
      'blocked' => KBadgeType.error,
      _ => KBadgeType.warning,
    };
  }

  String get statusLabel {
    return switch (status) {
      'pending' => 'Pending',
      'in_progress' => 'In Progress',
      'completed' => 'Completed',
      'blocked' => 'Blocked',
      _ => status.replaceAll('_', ' '),
    };
  }

  factory DeliveryMilestone.fromMap(Map<String, dynamic> map) {
    return DeliveryMilestone(
      id: map['id']?.toString() ?? '',
      projectId: map['project_id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Untitled milestone',
      description: map['description']?.toString(),
      status: map['status']?.toString() ?? 'pending',
      dueDate: _dateOrNull(map['due_date']),
      sortOrder: _intOrDefault(map['sort_order'], 0),
    );
  }
}

class DeliveryTask {
  const DeliveryTask({
    required this.id,
    required this.title,
    required this.status,
    required this.priority,
    required this.createdAt,
    this.companyId,
    this.projectId,
    this.projectName,
    this.milestoneId,
    this.milestoneTitle,
    this.assignedTo,
    this.assigneeName,
    this.description,
    this.dueAt,
  });

  final String id;
  final String? companyId;
  final String? projectId;
  final String? projectName;
  final String? milestoneId;
  final String? milestoneTitle;
  final String? assignedTo;
  final String? assigneeName;
  final String title;
  final String? description;
  final String status;
  final String priority;
  final DateTime? dueAt;
  final DateTime createdAt;

  KBadgeType get statusBadge {
    return switch (status) {
      'done' => KBadgeType.success,
      'in_progress' => KBadgeType.info,
      'blocked' => KBadgeType.error,
      _ => KBadgeType.draft,
    };
  }

  KBadgeType get priorityBadge {
    return switch (priority) {
      'high' || 'urgent' => KBadgeType.error,
      'medium' => KBadgeType.warning,
      _ => KBadgeType.info,
    };
  }

  String get statusLabel {
    return switch (status) {
      'todo' => 'To Do',
      'in_progress' => 'In Progress',
      'blocked' => 'Blocked',
      'done' => 'Done',
      _ => status.replaceAll('_', ' '),
    };
  }

  String get priorityLabel {
    return switch (priority) {
      'low' => 'Low',
      'normal' => 'Normal',
      'medium' => 'Medium',
      'high' => 'High',
      'urgent' => 'Urgent',
      _ => priority,
    };
  }

  factory DeliveryTask.fromMap(Map<String, dynamic> map) {
    final project = map['projects'];
    final milestone = map['milestones'];
    final assignee = map['profiles'];

    return DeliveryTask(
      id: map['id']?.toString() ?? '',
      companyId: map['company_id']?.toString(),
      projectId: map['project_id']?.toString(),
      projectName: project is Map ? project['name']?.toString() : null,
      milestoneId: map['milestone_id']?.toString(),
      milestoneTitle: milestone is Map ? milestone['title']?.toString() : null,
      assignedTo: map['assigned_to']?.toString(),
      assigneeName: assignee is Map ? assignee['full_name']?.toString() : null,
      title: map['title']?.toString() ?? 'Untitled task',
      description: map['description']?.toString(),
      status: map['status']?.toString() ?? 'todo',
      priority: map['priority']?.toString() ?? 'normal',
      dueAt: _dateOrNull(map['due_at']),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class ProjectDraft {
  const ProjectDraft({
    required this.name,
    required this.clientId,
    required this.status,
    required this.progress,
    this.description,
    this.startDate,
    this.dueDate,
    this.autoMilestones = true,
  });

  final String name;
  final String clientId;
  final String status;
  final int progress;
  final String? description;
  final DateTime? startDate;
  final DateTime? dueDate;
  final bool autoMilestones;
}

class TaskDraft {
  const TaskDraft({
    required this.title,
    required this.status,
    required this.priority,
    this.projectId,
    this.milestoneId,
    this.description,
    this.dueAt,
  });

  final String title;
  final String? projectId;
  final String? milestoneId;
  final String? description;
  final String status;
  final String priority;
  final DateTime? dueAt;
}

class DeliveryBundle {
  const DeliveryBundle({
    required this.project,
    required this.milestones,
    required this.tasks,
  });

  final DeliveryProject project;
  final List<DeliveryMilestone> milestones;
  final List<DeliveryTask> tasks;
}

class ClientOption {
  const ClientOption({required this.id, required this.name});

  final String id;
  final String name;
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
