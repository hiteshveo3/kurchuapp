import '../../../core/services/supabase_service.dart';
import '../domain/team_models.dart';

class TeamRepository {
  final List<TeamMember> _localInvites = [];
  final Map<String, List<RolePermission>> _localPermissions = {
    for (final role in teamManageableRoles)
      role: defaultPermissionsForRole(role),
  };

  Future<List<TeamMember>> getMembers() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final profiles = await client
            .from('profiles')
            .select()
            .order('full_name', ascending: true);
        final profileRows = profiles
            .map((row) => Map<String, dynamic>.from(row))
            .where(
              (row) => teamManageableRoles.contains(row['role']?.toString()),
            )
            .toList();

        final projects = await _projectRows();
        final memberships = await _membershipRows();
        final tasks = await _taskRows();
        final invites = await _inviteRows();

        final members = [
          for (final profile in profileRows)
            _memberFromProfile(
              profile: profile,
              projects: projects,
              memberships: memberships,
              tasks: tasks,
            ),
          for (final invite in invites) TeamMember.fromInviteMap(invite),
        ];

        return members..sort((a, b) {
          if (a.isInvite != b.isInvite) return a.isInvite ? 1 : -1;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      } catch (_) {}
    }

    return List.of(_localInvites)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<TeamMember?> getMember(String id) async {
    final members = await getMembers();
    return members.where((member) => member.id == id).firstOrNull;
  }

  Future<TeamMember> inviteMember(TeamMemberDraft draft) async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client.functions.invoke(
          'invite-team-member',
          body: _inviteBody(draft),
        );
      } catch (_) {}

      try {
        final companyId = await client.rpc('current_company_id');
        final row = await client
            .from('team_invites')
            .upsert({
              'company_id': companyId,
              'full_name': draft.name.trim(),
              'email': draft.email.trim().toLowerCase(),
              'phone': _emptyToNull(draft.phone),
              'role': draft.role,
              'permissions': {
                for (final permission in draft.permissions)
                  permission.feature: permission.toJson(),
              },
              'status': 'pending',
              'invited_by': client.auth.currentUser?.id,
              'updated_at': DateTime.now().toIso8601String(),
            }, onConflict: 'company_id,email')
            .select()
            .single();
        return TeamMember.fromInviteMap(Map<String, dynamic>.from(row));
      } catch (_) {}
    }

    final now = DateTime.now();
    final invite = TeamMember(
      id: 'invite-${now.microsecondsSinceEpoch}',
      name: draft.name.trim(),
      email: draft.email.trim().toLowerCase(),
      phone: _emptyToNull(draft.phone),
      role: draft.role,
      isActive: false,
      isInvite: true,
      inviteStatus: 'pending',
      activeProjects: 0,
      activeTasks: 0,
      completedTasksThisMonth: 0,
      projects: const [],
      tasks: const [],
      createdAt: now,
      updatedAt: now,
    );
    _localInvites.insert(0, invite);
    return invite;
  }

  Future<List<RolePermission>> getRolePermissions(String role) async {
    final defaults = defaultPermissionsForRole(role);
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final rows = await client
            .from('role_permissions')
            .select()
            .eq('role', role)
            .order('feature', ascending: true);
        final remote = rows
            .map(
              (row) => RolePermission.fromMap(Map<String, dynamic>.from(row)),
            )
            .toList();
        return _mergePermissions(defaults, remote);
      } catch (_) {}
    }

    return _mergePermissions(defaults, _localPermissions[role] ?? const []);
  }

  Future<void> updateRolePermission(RolePermission permission) async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final companyId = await client.rpc('current_company_id');
        await client.from('role_permissions').upsert({
          'company_id': companyId,
          'role': permission.role,
          'feature': permission.feature,
          'can_view': permission.canView,
          'can_create': permission.canCreate,
          'can_edit': permission.canEdit,
          'can_delete': permission.canDelete,
          'updated_at': DateTime.now().toIso8601String(),
        }, onConflict: 'company_id,role,feature');
        return;
      } catch (_) {}
    }

    final rows = List<RolePermission>.of(
      _localPermissions[permission.role] ??
          defaultPermissionsForRole(permission.role),
    );
    final index = rows.indexWhere((row) => row.feature == permission.feature);
    if (index == -1) {
      rows.add(permission);
    } else {
      rows[index] = permission;
    }
    _localPermissions[permission.role] = rows;
  }

  Future<List<Map<String, dynamic>>> _projectRows() async {
    final client = SupabaseService.client;
    if (client == null) return const [];
    try {
      final rows = await client
          .from('projects')
          .select('id, name, status, progress, manager_id');
      return rows.map((row) => Map<String, dynamic>.from(row)).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> _membershipRows() async {
    final client = SupabaseService.client;
    if (client == null) return const [];
    try {
      final rows = await client.from('project_members').select();
      return rows.map((row) => Map<String, dynamic>.from(row)).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> _taskRows() async {
    final client = SupabaseService.client;
    if (client == null) return const [];
    try {
      final rows = await client
          .from('tasks')
          .select('*, projects(name)')
          .order('updated_at', ascending: false);
      return rows.map((row) => Map<String, dynamic>.from(row)).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> _inviteRows() async {
    final client = SupabaseService.client;
    if (client == null) return const [];
    try {
      final rows = await client
          .from('team_invites')
          .select()
          .neq('status', 'accepted')
          .order('created_at', ascending: false);
      return rows.map((row) => Map<String, dynamic>.from(row)).toList();
    } catch (_) {
      return const [];
    }
  }

  TeamMember _memberFromProfile({
    required Map<String, dynamic> profile,
    required List<Map<String, dynamic>> projects,
    required List<Map<String, dynamic>> memberships,
    required List<Map<String, dynamic>> tasks,
  }) {
    final profileId = profile['id']?.toString() ?? '';
    final memberProjectIds = <String>{};

    for (final project in projects) {
      if (project['manager_id']?.toString() == profileId) {
        final id = project['id']?.toString();
        if (id != null) memberProjectIds.add(id);
      }
    }

    for (final membership in memberships) {
      if (membership['profile_id']?.toString() == profileId) {
        final id = membership['project_id']?.toString();
        if (id != null) memberProjectIds.add(id);
      }
    }

    final memberProjects = projects
        .where(
          (project) => memberProjectIds.contains(project['id']?.toString()),
        )
        .map(TeamProject.fromMap)
        .toList();

    final memberTasks = tasks
        .where((task) => task['assigned_to']?.toString() == profileId)
        .map(TeamTask.fromMap)
        .toList();

    final monthStart = DateTime(DateTime.now().year, DateTime.now().month);
    final activeTasks = memberTasks.where((task) {
      return task.status != 'done' &&
          task.status != 'completed' &&
          task.status != 'cancelled';
    }).length;

    final completedThisMonth = memberTasks.where((task) {
      return (task.status == 'done' || task.status == 'completed') &&
          task.updatedAt.isAfter(monthStart);
    }).length;

    return TeamMember.fromProfileMap(
      profile,
      activeProjects: memberProjects
          .where((project) => project.status == 'active')
          .length,
      activeTasks: activeTasks,
      completedTasksThisMonth: completedThisMonth,
      projects: memberProjects,
      tasks: memberTasks,
    );
  }

  List<RolePermission> _mergePermissions(
    List<RolePermission> defaults,
    List<RolePermission> remote,
  ) {
    final byFeature = {for (final item in remote) item.feature: item};
    return [
      for (final permission in defaults)
        byFeature[permission.feature] ?? permission,
    ];
  }

  Map<String, dynamic> _inviteBody(TeamMemberDraft draft) {
    return {
      'name': draft.name.trim(),
      'email': draft.email.trim().toLowerCase(),
      'phone': _emptyToNull(draft.phone),
      'role': draft.role,
      'permissions': {
        for (final permission in draft.permissions)
          permission.feature: permission.toJson(),
      },
    };
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
