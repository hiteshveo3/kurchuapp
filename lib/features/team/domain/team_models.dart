import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

import '../../../core/widgets/k_badge.dart';

const teamManageableRoles = [
  'admin',
  'sales_agent',
  'project_manager',
  'team_member',
  'support_agent',
];

const teamFeatureLabels = {
  'dashboard': 'Dashboard',
  'crm': 'CRM',
  'clients': 'Clients',
  'projects': 'Projects',
  'tasks': 'Tasks',
  'messages': 'Messages',
  'support': 'Support',
  'files': 'Files',
  'invoices': 'Invoices',
  'proposals': 'Proposals',
  'contracts': 'Contracts',
  'ai': 'AI Center',
  'analytics': 'Analytics',
  'settings': 'Settings',
};

String teamRoleLabel(String role) {
  return switch (role) {
    'admin' => 'Admin',
    'sales_agent' => 'Sales Agent',
    'project_manager' => 'Project Manager',
    'team_member' => 'Team Member',
    'support_agent' => 'Support Agent',
    _ => role.replaceAll('_', ' '),
  };
}

IconData teamRoleIcon(String role) {
  return switch (role) {
    'admin' => Iconsax.shield,
    'sales_agent' => Iconsax.chart,
    'project_manager' => Iconsax.task_square,
    'support_agent' => Iconsax.message_question,
    _ => Iconsax.profile_2user,
  };
}

class TeamMember {
  const TeamMember({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.isActive,
    required this.isInvite,
    required this.activeProjects,
    required this.activeTasks,
    required this.completedTasksThisMonth,
    required this.projects,
    required this.tasks,
    required this.createdAt,
    required this.updatedAt,
    this.phone,
    this.avatarUrl,
    this.inviteStatus,
  });

  final String id;
  final String name;
  final String email;
  final String? phone;
  final String role;
  final String? avatarUrl;
  final bool isActive;
  final bool isInvite;
  final String? inviteStatus;
  final int activeProjects;
  final int activeTasks;
  final int completedTasksThisMonth;
  final List<TeamProject> projects;
  final List<TeamTask> tasks;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get roleLabel => teamRoleLabel(role);

  String get statusLabel {
    if (isInvite) return inviteStatus == 'accepted' ? 'Accepted' : 'Invited';
    return isActive ? 'Online' : 'Inactive';
  }

  KBadgeType get roleBadge {
    return switch (role) {
      'admin' => KBadgeType.ai,
      'project_manager' => KBadgeType.info,
      'support_agent' => KBadgeType.warning,
      'sales_agent' => KBadgeType.success,
      _ => KBadgeType.draft,
    };
  }

  factory TeamMember.fromProfileMap(
    Map<String, dynamic> map, {
    required int activeProjects,
    required int activeTasks,
    required int completedTasksThisMonth,
    required List<TeamProject> projects,
    required List<TeamTask> tasks,
  }) {
    return TeamMember(
      id: map['id']?.toString() ?? '',
      name: map['full_name']?.toString() ?? 'Team Member',
      email: map['email']?.toString() ?? '',
      phone: map['phone']?.toString(),
      role: map['role']?.toString() ?? 'team_member',
      avatarUrl: map['avatar_url']?.toString(),
      isActive: map['is_active'] != false,
      isInvite: false,
      activeProjects: activeProjects,
      activeTasks: activeTasks,
      completedTasksThisMonth: completedTasksThisMonth,
      projects: projects,
      tasks: tasks,
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
      updatedAt:
          _dateOrNull(map['updated_at']) ??
          _dateOrNull(map['created_at']) ??
          DateTime.now(),
    );
  }

  factory TeamMember.fromInviteMap(Map<String, dynamic> map) {
    return TeamMember(
      id: map['id']?.toString() ?? '',
      name: map['full_name']?.toString() ?? 'Invited Member',
      email: map['email']?.toString() ?? '',
      phone: map['phone']?.toString(),
      role: map['role']?.toString() ?? 'team_member',
      isActive: false,
      isInvite: true,
      inviteStatus: map['status']?.toString() ?? 'pending',
      activeProjects: 0,
      activeTasks: 0,
      completedTasksThisMonth: 0,
      projects: const [],
      tasks: const [],
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
      updatedAt:
          _dateOrNull(map['updated_at']) ??
          _dateOrNull(map['created_at']) ??
          DateTime.now(),
    );
  }
}

class TeamProject {
  const TeamProject({
    required this.id,
    required this.name,
    required this.status,
    required this.progress,
  });

  final String id;
  final String name;
  final String status;
  final int progress;

  factory TeamProject.fromMap(Map<String, dynamic> map) {
    return TeamProject(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? 'Project',
      status: map['status']?.toString() ?? 'active',
      progress: _intOrDefault(map['progress'], 0),
    );
  }
}

class TeamTask {
  const TeamTask({
    required this.id,
    required this.title,
    required this.status,
    required this.priority,
    required this.updatedAt,
    this.projectName,
    this.dueAt,
  });

  final String id;
  final String title;
  final String status;
  final String priority;
  final String? projectName;
  final DateTime? dueAt;
  final DateTime updatedAt;

  factory TeamTask.fromMap(Map<String, dynamic> map) {
    final project = map['projects'];
    return TeamTask(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Task',
      status: map['status']?.toString() ?? 'todo',
      priority: map['priority']?.toString() ?? 'normal',
      projectName: project is Map ? project['name']?.toString() : null,
      dueAt: _dateOrNull(map['due_at']),
      updatedAt: _dateOrNull(map['updated_at']) ?? DateTime.now(),
    );
  }
}

class TeamMemberDraft {
  const TeamMemberDraft({
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.permissions,
  });

  final String name;
  final String email;
  final String phone;
  final String role;
  final List<RolePermission> permissions;
}

class RolePermission {
  const RolePermission({
    required this.role,
    required this.feature,
    required this.canView,
    required this.canCreate,
    required this.canEdit,
    required this.canDelete,
  });

  final String role;
  final String feature;
  final bool canView;
  final bool canCreate;
  final bool canEdit;
  final bool canDelete;

  String get featureLabel => teamFeatureLabels[feature] ?? feature;

  RolePermission copyWith({
    bool? canView,
    bool? canCreate,
    bool? canEdit,
    bool? canDelete,
  }) {
    return RolePermission(
      role: role,
      feature: feature,
      canView: canView ?? this.canView,
      canCreate: canCreate ?? this.canCreate,
      canEdit: canEdit ?? this.canEdit,
      canDelete: canDelete ?? this.canDelete,
    );
  }

  factory RolePermission.fromMap(Map<String, dynamic> map) {
    return RolePermission(
      role: map['role']?.toString() ?? 'team_member',
      feature: map['feature']?.toString() ?? 'dashboard',
      canView: map['can_view'] == true,
      canCreate: map['can_create'] == true,
      canEdit: map['can_edit'] == true,
      canDelete: map['can_delete'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'feature': feature,
      'can_view': canView,
      'can_create': canCreate,
      'can_edit': canEdit,
      'can_delete': canDelete,
    };
  }
}

List<RolePermission> defaultPermissionsForRole(String role) {
  return [
    for (final feature in teamFeatureLabels.keys)
      _defaultPermission(role: role, feature: feature),
  ];
}

RolePermission _defaultPermission({
  required String role,
  required String feature,
}) {
  if (role == 'admin') {
    return RolePermission(
      role: role,
      feature: feature,
      canView: true,
      canCreate: true,
      canEdit: true,
      canDelete: true,
    );
  }

  final viewOnly = {'dashboard', 'learning'};
  final salesFeatures = {'crm', 'clients', 'proposals', 'messages'};
  final projectFeatures = {'projects', 'tasks', 'messages', 'files'};
  final supportFeatures = {'support', 'messages', 'files'};

  final editable = switch (role) {
    'sales_agent' => salesFeatures,
    'project_manager' => {...projectFeatures, 'clients', 'contracts'},
    'team_member' => {'projects', 'tasks', 'messages', 'files'},
    'support_agent' => supportFeatures,
    _ => viewOnly,
  };

  final canUse = editable.contains(feature) || viewOnly.contains(feature);
  return RolePermission(
    role: role,
    feature: feature,
    canView: canUse,
    canCreate: editable.contains(feature) && role != 'team_member',
    canEdit: editable.contains(feature),
    canDelete:
        role == 'project_manager' && {'tasks', 'files'}.contains(feature),
  );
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
