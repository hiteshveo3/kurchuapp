import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../app/router/route_guards.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_search_bar.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../../../core/widgets/k_text_field.dart';
import '../../domain/delivery_models.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../providers/delivery_providers.dart';

class ProjectsListScreen extends ConsumerStatefulWidget {
  const ProjectsListScreen({super.key});

  @override
  ConsumerState<ProjectsListScreen> createState() => _ProjectsListScreenState();
}

class _ProjectsListScreenState extends ConsumerState<ProjectsListScreen> {
  var _query = '';
  var _status = 'all';

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(projectsProvider);
    final role = ref.watch(authControllerProvider).state.user?.role;
    final canCreateProject =
        role == UserRole.admin ||
        role == UserRole.projectManager ||
        role == UserRole.client;

    return Scaffold(
      appBar: KAppBar(
        title: 'Projects',
        actions: [
          if (canCreateProject)
            IconButton(
              tooltip: role == UserRole.client
                  ? 'Start Project'
                  : 'Create Project',
              icon: const Icon(Iconsax.add_circle, size: 20),
              color: AppColors.mediumGray,
              onPressed: () => context.push('/projects/new'),
            ),
        ],
      ),
      body: projects.when(
        data: (items) {
          final filtered = _filterProjects(items);
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              KSearchBar(
                hint: 'Search projects',
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: AppSpacing.sm),
              _StatusFilter(
                value: _status,
                options: projectFilterOptions,
                onChanged: (value) => setState(() => _status = value),
              ),
              const SizedBox(height: AppSpacing.md),
              if (filtered.isEmpty)
                KEmptyState(
                  icon: Iconsax.task_square,
                  title: 'No projects found',
                  subtitle: canCreateProject
                      ? 'Create a project or clear the active filter.'
                      : 'Your projects will appear after a service is booked.',
                  actionLabel: canCreateProject
                      ? 'Create Project'
                      : 'Book Service',
                  onAction: () => context.push(
                    canCreateProject ? '/projects/new' : '/services',
                  ),
                )
              else
                for (final project in filtered) ...[
                  _ProjectCard(project: project),
                  const SizedBox(height: AppSpacing.sm),
                ],
            ],
          );
        },
        loading: () => const _DeliveryLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Projects could not load',
          onRetry: () => ref.invalidate(projectsProvider),
        ),
      ),
    );
  }

  List<DeliveryProject> _filterProjects(List<DeliveryProject> projects) {
    final normalizedQuery = _query.trim().toLowerCase();
    return projects.where((project) {
      final statusMatches = _status == 'all' || project.status == _status;
      final queryMatches =
          normalizedQuery.isEmpty ||
          project.name.toLowerCase().contains(normalizedQuery) ||
          (project.clientName ?? '').toLowerCase().contains(normalizedQuery);
      return statusMatches && queryMatches;
    }).toList();
  }
}

class CreateProjectScreen extends ConsumerStatefulWidget {
  const CreateProjectScreen({super.key});

  @override
  ConsumerState<CreateProjectScreen> createState() =>
      _CreateProjectScreenState();
}

class _CreateProjectScreenState extends ConsumerState<CreateProjectScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  var _clientId = '';
  var _status = 'planning';
  final _progress = 0;
  var _autoMilestones = true;
  DateTime _startDate = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  var _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clients = ref.watch(clientOptionsProvider);
    final role = ref.watch(authControllerProvider).state.user?.role;
    final isClient = role == UserRole.client;

    return Scaffold(
      appBar: const KAppBar(title: 'Create Project', showBack: true),
      body: clients.when(
        data: (options) {
          if (_clientId.isEmpty && options.isNotEmpty) {
            _clientId = options.first.id;
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KTextField(
                  label: 'Project Name',
                  hint: 'Website Redesign',
                  controller: _nameController,
                  leadingIcon: Iconsax.task_square,
                  validator: (value) =>
                      Validators.required(value, label: 'Project name'),
                ),
                const SizedBox(height: AppSpacing.md),
                if (options.isNotEmpty)
                  _KDropdown(
                    label: 'Client',
                    value: _clientId,
                    values: options.map((option) => option.id).toList(),
                    labelFor: (value) =>
                        options
                            .where((option) => option.id == value)
                            .firstOrNull
                            ?.name ??
                        value,
                    onChanged: (value) => setState(() => _clientId = value),
                  )
                else
                  const KEmptyState(
                    icon: Iconsax.people,
                    title: 'No clients yet',
                    subtitle: 'Create a client before creating a project.',
                  ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Description',
                  hint: 'Scope, goals, and delivery notes',
                  controller: _descriptionController,
                  maxLines: 4,
                  leadingIcon: Iconsax.document_text,
                ),
                const SizedBox(height: AppSpacing.md),
                if (!isClient) ...[
                  _KDropdown(
                    label: 'Status',
                    value: _status,
                    values: projectStatusValues,
                    labelFor: projectStatusLabel,
                    onChanged: (value) => setState(() => _status = value),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                KCard(
                  child: Column(
                    children: [
                      _ActionRow(
                        icon: Iconsax.calendar,
                        label: 'Start Date',
                        value: KDateUtils.shortDate(_startDate),
                        onTap: () => _pickDate(isStart: true),
                      ),
                      const Divider(),
                      _ActionRow(
                        icon: Iconsax.calendar,
                        label: 'Due Date',
                        value: KDateUtils.shortDate(_dueDate),
                        onTap: () => _pickDate(isStart: false),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (!isClient)
                  KCard(
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _autoMilestones,
                      activeThumbColor: AppColors.primaryBlue,
                      title: Text(
                        'Auto-create milestones',
                        style: AppTypography.body,
                      ),
                      subtitle: Text(
                        'Discovery, design, development, QA',
                        style: AppTypography.caption,
                      ),
                      onChanged: (value) =>
                          setState(() => _autoMilestones = value),
                    ),
                  ),
                const SizedBox(height: AppSpacing.xl),
                KButton(
                  label: isClient ? 'Start Project' : 'Create Project',
                  icon: Iconsax.tick_circle,
                  isLoading: _isSaving,
                  onTap: options.isEmpty ? null : _createProject,
                ),
              ],
            ),
          );
        },
        loading: () => const _DeliveryLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Clients could not load',
          onRetry: () => ref.invalidate(clientOptionsProvider),
        ),
      ),
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _dueDate,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_dueDate.isBefore(_startDate)) {
          _dueDate = _startDate.add(const Duration(days: 30));
        }
      } else {
        _dueDate = picked;
      }
    });
  }

  Future<void> _createProject() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final isClient =
        ref.read(authControllerProvider).state.user?.role == UserRole.client;
    setState(() => _isSaving = true);

    try {
      final project = await ref
          .read(deliveryRepositoryProvider)
          .createProject(
            ProjectDraft(
              name: _nameController.text,
              clientId: _clientId,
              description: _descriptionController.text,
              status: _status,
              progress: _progress,
              startDate: _startDate,
              dueDate: _dueDate,
              autoMilestones: !isClient && _autoMilestones,
            ),
          );
      ref.invalidate(projectsProvider);
      ref.invalidate(projectBundleProvider(project.id));

      if (!mounted) return;
      context.go('/projects/${project.id}');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Bad state: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class ProjectDetailScreen extends ConsumerWidget {
  const ProjectDetailScreen({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundle = ref.watch(projectBundleProvider(projectId));

    return Scaffold(
      appBar: KAppBar(
        title: 'Project Detail',
        showBack: true,
        actions: [
          IconButton(
            tooltip: 'Timeline',
            icon: const Icon(Iconsax.calendar, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/projects/$projectId/timeline'),
          ),
          IconButton(
            tooltip: 'Milestones',
            icon: const Icon(Iconsax.task_square, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/projects/$projectId/milestones'),
          ),
        ],
      ),
      body: bundle.when(
        data: (data) {
          if (data == null) {
            return const KEmptyState(
              icon: Iconsax.task_square,
              title: 'Project not found',
              subtitle: 'This project is no longer available.',
            );
          }

          return DefaultTabController(
            length: 4,
            child: Column(
              children: [
                const _DeliveryTabBar(
                  tabs: ['Overview', 'Milestones', 'Tasks', 'Files'],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _ProjectOverviewTab(bundle: data),
                      _MilestonesTab(
                        milestones: data.milestones,
                        projectId: data.project.id,
                      ),
                      _ProjectTasksTab(
                        tasks: data.tasks,
                        projectId: data.project.id,
                      ),
                      _FilesTab(project: data.project),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const _DeliveryLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Project could not load',
          onRetry: () => ref.invalidate(projectBundleProvider(projectId)),
        ),
      ),
    );
  }
}

class MilestonesScreen extends ConsumerWidget {
  const MilestonesScreen({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final milestones = ref.watch(projectMilestonesProvider(projectId));

    return Scaffold(
      appBar: const KAppBar(title: 'Milestones', showBack: true),
      body: milestones.when(
        data: (items) {
          if (items.isEmpty) {
            return const KEmptyState(
              icon: Iconsax.task_square,
              title: 'No milestones',
              subtitle: 'Milestones will appear after project planning.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              for (final milestone in items) ...[
                _MilestoneCard(
                  milestone: milestone,
                  onStatus: (status) async {
                    await ref
                        .read(deliveryRepositoryProvider)
                        .updateMilestoneStatus(
                          milestoneId: milestone.id,
                          status: status,
                        );
                    ref.invalidate(projectMilestonesProvider(projectId));
                    ref.invalidate(projectBundleProvider(projectId));
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          );
        },
        loading: () => const _DeliveryLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Milestones could not load',
          onRetry: () => ref.invalidate(projectMilestonesProvider(projectId)),
        ),
      ),
    );
  }
}

class ProjectTimelineScreen extends ConsumerWidget {
  const ProjectTimelineScreen({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundle = ref.watch(projectBundleProvider(projectId));

    return Scaffold(
      appBar: const KAppBar(title: 'Project Timeline', showBack: true),
      body: bundle.when(
        data: (data) {
          if (data == null) {
            return const KEmptyState(
              icon: Iconsax.calendar,
              title: 'Timeline not found',
              subtitle: 'This project timeline is not available.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              KCard(
                accentColor: AppColors.primaryBlue,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(data.project.name, style: AppTypography.title),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${_dateLabel(data.project.startDate)} to ${_dateLabel(data.project.dueDate)}',
                      style: AppTypography.caption,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: data.project.progress / 100,
                        minHeight: 8,
                        backgroundColor: AppColors.lightGray,
                        valueColor: const AlwaysStoppedAnimation(
                          AppColors.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              for (final milestone in data.milestones) ...[
                _TimelineMilestone(milestone: milestone),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          );
        },
        loading: () => const _DeliveryLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Timeline could not load',
          onRetry: () => ref.invalidate(projectBundleProvider(projectId)),
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project});

  final DeliveryProject project;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/projects/${project.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(project.name, style: AppTypography.subtitle),
              ),
              KBadge(label: project.statusLabel, type: project.statusBadge),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            project.clientName ?? 'No client',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: project.progress / 100,
              minHeight: 8,
              backgroundColor: AppColors.lightGray,
              valueColor: const AlwaysStoppedAnimation(AppColors.primaryBlue),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _InfoLine(
                  icon: Iconsax.calendar,
                  text: 'Due ${_dateLabel(project.dueDate)}',
                ),
              ),
              Text('${project.progress}%', style: AppTypography.caption),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProjectOverviewTab extends StatelessWidget {
  const _ProjectOverviewTab({required this.bundle});

  final DeliveryBundle bundle;

  @override
  Widget build(BuildContext context) {
    final project = bundle.project;
    final completedMilestones = bundle.milestones
        .where((milestone) => milestone.status == 'completed')
        .length;
    final openTasks = bundle.tasks
        .where((task) => task.status != 'done')
        .length;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        KCard(
          accentColor: AppColors.primaryBlue,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(project.name, style: AppTypography.title),
                  ),
                  KBadge(label: project.statusLabel, type: project.statusBadge),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                project.clientName ?? 'No client',
                style: AppTypography.caption,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                project.description ?? 'No project description yet.',
                style: AppTypography.body.copyWith(color: AppColors.mediumGray),
              ),
              const SizedBox(height: AppSpacing.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: project.progress / 100,
                  minHeight: 8,
                  backgroundColor: AppColors.lightGray,
                  valueColor: const AlwaysStoppedAnimation(
                    AppColors.primaryBlue,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${project.progress}% complete',
                style: AppTypography.caption,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                icon: Iconsax.task_square,
                label: 'Milestones',
                value: '$completedMilestones/${bundle.milestones.length}',
                color: AppColors.infoPurple,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricCard(
                icon: Iconsax.tick_square,
                label: 'Open Tasks',
                value: openTasks.toString(),
                color: AppColors.warningAmber,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: KButton(
                label: 'Milestones',
                icon: Iconsax.task_square,
                type: KButtonType.secondary,
                onTap: () => context.push('/projects/${project.id}/milestones'),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: KButton(
                label: 'Timeline',
                icon: Iconsax.calendar,
                type: KButtonType.ghost,
                onTap: () => context.push('/projects/${project.id}/timeline'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MilestonesTab extends StatelessWidget {
  const _MilestonesTab({required this.milestones, required this.projectId});

  final List<DeliveryMilestone> milestones;
  final String projectId;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        for (final milestone in milestones) ...[
          _MilestoneCard(
            milestone: milestone,
            onStatus: (_) => context.push('/projects/$projectId/milestones'),
            isCompact: true,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (milestones.isEmpty)
          const KEmptyState(
            icon: Iconsax.task_square,
            title: 'No milestones',
            subtitle: 'Milestones will appear after project planning.',
          ),
      ],
    );
  }
}

class _ProjectTasksTab extends StatelessWidget {
  const _ProjectTasksTab({required this.tasks, required this.projectId});

  final List<DeliveryTask> tasks;
  final String projectId;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        KButton(
          label: 'Create Task',
          icon: Iconsax.add_circle,
          onTap: () => context.push('/tasks/new?projectId=$projectId'),
        ),
        const SizedBox(height: AppSpacing.md),
        if (tasks.isEmpty)
          const KEmptyState(
            icon: Iconsax.tick_square,
            title: 'No tasks',
            subtitle: 'Create tasks to start tracking delivery work.',
          )
        else
          for (final task in tasks) ...[
            _TaskMiniCard(task: task),
            const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }
}

class _FilesTab extends StatelessWidget {
  const _FilesTab({required this.project});

  final DeliveryProject project;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        KEmptyState(
          icon: Iconsax.folder,
          title: 'Project files',
          subtitle:
              'Files for ${project.name} will appear in the document vault.',
          actionLabel: 'Upload File',
          onAction: () => context.push('/files/upload'),
        ),
      ],
    );
  }
}

class _MilestoneCard extends StatelessWidget {
  const _MilestoneCard({
    required this.milestone,
    required this.onStatus,
    this.isCompact = false,
  });

  final DeliveryMilestone milestone;
  final ValueChanged<String> onStatus;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(milestone.title, style: AppTypography.subtitle),
              ),
              KBadge(label: milestone.statusLabel, type: milestone.statusBadge),
            ],
          ),
          if (milestone.description != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              milestone.description!,
              style: AppTypography.caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          _InfoLine(
            icon: Iconsax.calendar,
            text: 'Due ${_dateLabel(milestone.dueDate)}',
          ),
          if (!isCompact) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: KButton(
                    label: 'Progress',
                    icon: Iconsax.timer_start,
                    type: KButtonType.ghost,
                    onTap: () => onStatus('in_progress'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: KButton(
                    label: 'Complete',
                    icon: Iconsax.tick_circle,
                    type: KButtonType.secondary,
                    onTap: () => onStatus('completed'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TimelineMilestone extends StatelessWidget {
  const _TimelineMilestone({required this.milestone});

  final DeliveryMilestone milestone;

  @override
  Widget build(BuildContext context) {
    final color = switch (milestone.status) {
      'completed' => AppColors.successGreen,
      'blocked' => AppColors.errorRed,
      'in_progress' => AppColors.primaryBlue,
      _ => AppColors.warningAmber,
    };

    return KCard(
      accentColor: color,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Iconsax.task_square, size: 20, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(milestone.title, style: AppTypography.body),
                Text(
                  milestone.description ?? 'No description',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          Text(_dateLabel(milestone.dueDate), style: AppTypography.micro),
        ],
      ),
    );
  }
}

class _TaskMiniCard extends StatelessWidget {
  const _TaskMiniCard({required this.task});

  final DeliveryTask task;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/tasks/${task.id}'),
      child: Row(
        children: [
          const Icon(
            Iconsax.tick_square,
            size: 20,
            color: AppColors.primaryBlue,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, style: AppTypography.body),
                Text(
                  task.assigneeName ?? task.milestoneTitle ?? 'Unassigned',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          KBadge(label: task.statusLabel, type: task.statusBadge),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: AppSpacing.md),
          Text(value, style: AppTypography.title),
          Text(label, style: AppTypography.caption),
        ],
      ),
    );
  }
}

class _StatusFilter extends StatelessWidget {
  const _StatusFilter({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final entry = options.entries.elementAt(index);
          return ChoiceChip(
            label: Text(entry.value),
            selected: value == entry.key,
            onSelected: (_) => onChanged(entry.key),
          );
        },
      ),
    );
  }
}

class _KDropdown extends StatelessWidget {
  const _KDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
    this.labelFor,
  });

  final String label;
  final String value;
  final List<String> values;
  final ValueChanged<String> onChanged;
  final String Function(String value)? labelFor;

  @override
  Widget build(BuildContext context) {
    final effectiveValue = values.contains(value) ? value : values.firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          initialValue: effectiveValue,
          items: [
            for (final item in values)
              DropdownMenuItem(
                value: item,
                child: Text(labelFor?.call(item) ?? item),
              ),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
        ),
      ],
    );
  }
}

class _DeliveryTabBar extends StatelessWidget {
  const _DeliveryTabBar({required this.tabs});

  final List<String> tabs;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.borderGray)),
      ),
      child: TabBar(
        labelColor: AppColors.primaryBlue,
        unselectedLabelColor: AppColors.mediumGray,
        indicatorColor: AppColors.primaryBlue,
        labelStyle: AppTypography.caption.copyWith(fontWeight: FontWeight.w500),
        unselectedLabelStyle: AppTypography.caption,
        tabs: [for (final tab in tabs) Tab(text: tab)],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primaryBlue),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(label, style: AppTypography.body)),
            Text(value, style: AppTypography.caption),
            const SizedBox(width: AppSpacing.xs),
            const Icon(
              Iconsax.arrow_right_3,
              size: 16,
              color: AppColors.mediumGray,
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.mediumGray),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
        ),
      ],
    );
  }
}

class _DeliveryLoadingList extends StatelessWidget {
  const _DeliveryLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        KShimmer.projectCard(),
        const SizedBox(height: AppSpacing.md),
        KShimmer.projectCard(),
        const SizedBox(height: AppSpacing.md),
        KShimmer.projectCard(),
      ],
    );
  }
}

const projectFilterOptions = {
  'all': 'All',
  'planning': 'Planning',
  'active': 'Active',
  'on_hold': 'On Hold',
  'completed': 'Completed',
};

const projectStatusValues = [
  'planning',
  'active',
  'on_hold',
  'completed',
  'delayed',
];

String projectStatusLabel(String value) {
  return switch (value) {
    'planning' => 'Planning',
    'active' => 'Active',
    'on_hold' => 'On Hold',
    'completed' => 'Completed',
    'delayed' => 'Delayed',
    _ => value,
  };
}

String _dateLabel(DateTime? value) {
  if (value == null) return 'Not set';
  return KDateUtils.dayAndMonth(value);
}
