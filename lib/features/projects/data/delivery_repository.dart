import 'package:kurchu_app/core/services/in_app_notification_service.dart';
import 'package:kurchu_app/core/services/supabase_service.dart';
import '../domain/delivery_models.dart';

class DeliveryRepository {
  static const _timeout = Duration(seconds: 8);

  Future<List<DeliveryProject>> getProjects() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    final rows = await client
        .from('projects')
        .select(
          '*, clients(name), '
          'profiles:profiles!projects_manager_id_fkey(full_name)',
        )
        .order('created_at', ascending: false)
        .timeout(_timeout);
    return rows
        .map((row) => DeliveryProject.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<DeliveryProject?> getProject(String id) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    final row = await client
        .from('projects')
        .select(
          '*, clients(name), '
          'profiles:profiles!projects_manager_id_fkey(full_name)',
        )
        .eq('id', id)
        .maybeSingle()
        .timeout(_timeout);
    if (row == null) return null;
    return DeliveryProject.fromMap(Map<String, dynamic>.from(row));
  }

  Future<DeliveryBundle?> getProjectBundle(String id) async {
    final project = await getProject(id);
    if (project == null) return null;

    return DeliveryBundle(
      project: project,
      milestones: await getMilestones(project.id),
      tasks: await getTasks(projectId: project.id),
    );
  }

  Future<List<DeliveryMilestone>> getMilestones(String projectId) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    final rows = await client
        .from('milestones')
        .select()
        .eq('project_id', projectId)
        .order('sort_order', ascending: true)
        .timeout(_timeout);
    return rows
        .map((row) => DeliveryMilestone.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<List<DeliveryTask>> getTasks({String? projectId}) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    var query = client
        .from('tasks')
        .select(
          '*, projects(name), milestones(title), '
          'profiles:profiles!tasks_assigned_to_fkey(full_name)',
        );
    if (projectId != null) query = query.eq('project_id', projectId);
    final rows = await query
        .order('created_at', ascending: false)
        .timeout(_timeout);
    return rows
        .map((row) => DeliveryTask.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<DeliveryTask?> getTask(String id) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    final row = await client
        .from('tasks')
        .select(
          '*, projects(name), milestones(title), '
          'profiles:profiles!tasks_assigned_to_fkey(full_name)',
        )
        .eq('id', id)
        .maybeSingle()
        .timeout(_timeout);
    if (row == null) return null;
    return DeliveryTask.fromMap(Map<String, dynamic>.from(row));
  }

  Future<List<ClientOption>> getClientOptions() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    final rows = await client
        .from('clients')
        .select('id, name, company_name')
        .order('name', ascending: true)
        .timeout(_timeout);
    return rows
        .map(
          (row) => ClientOption(
            id: row['id']?.toString() ?? '',
            name:
                (row['company_name'] ?? row['name'])?.toString() ?? 'Customer',
          ),
        )
        .where((option) => option.id.isNotEmpty)
        .toList();
  }

  Future<DeliveryProject> createProject(ProjectDraft draft) async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      throw StateError('Please log in before creating a project.');
    }
    if (draft.clientId.trim().isEmpty) {
      throw StateError('Select a customer before creating a project.');
    }

    final results = await Future.wait<dynamic>([
      client.rpc('current_company_id').timeout(_timeout),
      client.rpc('current_role').timeout(_timeout),
    ]);
    final companyId = results[0];
    final role = results[1]?.toString();
    final isClient = role == 'client';
    final row = await client
        .from('projects')
        .insert({
          'company_id': companyId,
          'client_id': draft.clientId,
          'manager_id': isClient ? null : user.id,
          'name': draft.name.trim(),
          'description': _emptyToNull(draft.description),
          'status': isClient ? 'planning' : draft.status,
          'progress': isClient ? 0 : draft.progress,
          'start_date': _dateOnly(draft.startDate),
          'due_date': _dateOnly(draft.dueDate),
        })
        .select(
          '*, clients(name), '
          'profiles:profiles!projects_manager_id_fkey(full_name)',
        )
        .single()
        .timeout(_timeout);
    final project = DeliveryProject.fromMap(Map<String, dynamic>.from(row));

    if (draft.autoMilestones && !isClient) {
      await _createDefaultMilestones(project.id, draft.dueDate);
    }

    final clientProfileId = await InAppNotificationService.profileIdForClient(
      project.clientId ?? draft.clientId,
    );
    if (clientProfileId != null) {
      await InAppNotificationService.notifyUser(
        profileId: clientProfileId,
        type: 'project_update',
        title: 'Project created',
        body: '${project.name} is now available in your workspace.',
        route: '/projects/${project.id}',
      );
    }
    await InAppNotificationService.notifyRoles(
      type: 'project_update',
      title: 'Project created',
      body: '${project.name} has been added to delivery.',
      route: '/projects/${project.id}',
      roles: const ['admin', 'project_manager', 'support_agent'],
    );

    return project;
  }

  Future<DeliveryTask> createTask(TaskDraft draft) async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      throw StateError('Please log in before creating a task.');
    }

    final companyId = await client.rpc('current_company_id').timeout(_timeout);
    final row = await client
        .from('tasks')
        .insert({
          'company_id': companyId,
          'project_id': _emptyToNull(draft.projectId),
          'milestone_id': _emptyToNull(draft.milestoneId),
          'created_by': user.id,
          'title': draft.title.trim(),
          'description': _emptyToNull(draft.description),
          'status': draft.status,
          'priority': draft.priority,
          'due_at': draft.dueAt?.toIso8601String(),
        })
        .select(
          '*, projects(name), milestones(title), '
          'profiles:profiles!tasks_assigned_to_fkey(full_name)',
        )
        .single()
        .timeout(_timeout);
    return DeliveryTask.fromMap(Map<String, dynamic>.from(row));
  }

  Future<void> updateTaskStatus({
    required String taskId,
    required String status,
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    await client
        .from('tasks')
        .update({'status': status})
        .eq('id', taskId)
        .timeout(_timeout);
  }

  Future<void> updateMilestoneStatus({
    required String milestoneId,
    required String status,
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    await client
        .from('milestones')
        .update({'status': status})
        .eq('id', milestoneId)
        .timeout(_timeout);
  }

  Future<void> _createDefaultMilestones(
    String projectId,
    DateTime? dueDate,
  ) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    final now = DateTime.now();
    final templates = [
      ('Discovery & Requirements', 'Confirm scope, goals, and access.', 0, 7),
      ('Design & Content', 'Prepare UX, UI, copy, and approval assets.', 1, 14),
      ('Development Sprint', 'Build the agreed project deliverables.', 2, 24),
      ('QA & Launch', 'Test, polish, handover, and launch.', 3, 30),
    ];

    await client
        .from('milestones')
        .insert([
          for (final item in templates)
            {
              'project_id': projectId,
              'title': item.$1,
              'description': item.$2,
              'status': item.$3 == 0 ? 'in_progress' : 'pending',
              'sort_order': item.$3,
              'due_date': _dateOnly(
                item.$3 == 3 ? dueDate : now.add(Duration(days: item.$4)),
              ),
            },
        ])
        .timeout(_timeout);
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  String? _dateOnly(DateTime? value) {
    if (value == null) return null;
    return value.toIso8601String().split('T').first;
  }
}
