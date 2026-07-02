import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';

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
import '../../../projects/domain/delivery_models.dart';
import '../../../projects/presentation/providers/delivery_providers.dart';

class TasksListScreen extends ConsumerStatefulWidget {
  const TasksListScreen({super.key});

  @override
  ConsumerState<TasksListScreen> createState() => _TasksListScreenState();
}

class _TasksListScreenState extends ConsumerState<TasksListScreen> {
  var _query = '';
  var _status = 'all';

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider);

    return Scaffold(
      appBar: KAppBar(
        title: 'Tasks',
        actions: [
          IconButton(
            tooltip: 'Create Task',
            icon: const Icon(Iconsax.add_circle, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/tasks/new'),
          ),
        ],
      ),
      body: tasks.when(
        data: (items) {
          final filtered = _filterTasks(items);
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              KSearchBar(
                hint: 'Search tasks',
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: AppSpacing.sm),
              _StatusFilter(
                value: _status,
                options: taskFilterOptions,
                onChanged: (value) => setState(() => _status = value),
              ),
              const SizedBox(height: AppSpacing.md),
              if (filtered.isEmpty)
                KEmptyState(
                  icon: Iconsax.tick_square,
                  title: 'No tasks found',
                  subtitle: 'Create a task or clear the active filter.',
                  actionLabel: 'Create Task',
                  onAction: () => context.push('/tasks/new'),
                )
              else
                for (final task in filtered) ...[
                  _TaskCard(task: task),
                  const SizedBox(height: AppSpacing.sm),
                ],
            ],
          );
        },
        loading: () => const _TasksLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Tasks could not load',
          onRetry: () => ref.invalidate(tasksProvider),
        ),
      ),
    );
  }

  List<DeliveryTask> _filterTasks(List<DeliveryTask> tasks) {
    final normalizedQuery = _query.trim().toLowerCase();
    return tasks.where((task) {
      final statusMatches = _status == 'all' || task.status == _status;
      final queryMatches =
          normalizedQuery.isEmpty ||
          task.title.toLowerCase().contains(normalizedQuery) ||
          (task.projectName ?? '').toLowerCase().contains(normalizedQuery) ||
          (task.assigneeName ?? '').toLowerCase().contains(normalizedQuery);
      return statusMatches && queryMatches;
    }).toList();
  }
}

class CreateTaskScreen extends ConsumerStatefulWidget {
  const CreateTaskScreen({super.key, this.initialProjectId});

  final String? initialProjectId;

  @override
  ConsumerState<CreateTaskScreen> createState() => _CreateTaskScreenState();
}

class _CreateTaskScreenState extends ConsumerState<CreateTaskScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  var _projectId = '';
  var _milestoneId = '';
  var _status = 'todo';
  var _priority = 'normal';
  DateTime _dueDate = DateTime.now().add(const Duration(days: 3));
  TimeOfDay _dueTime = const TimeOfDay(hour: 17, minute: 0);
  var _isSaving = false;

  @override
  void initState() {
    super.initState();
    _projectId = widget.initialProjectId ?? '';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(projectsProvider);
    final milestones = _projectId.isEmpty
        ? null
        : ref.watch(projectMilestonesProvider(_projectId));

    return Scaffold(
      appBar: const KAppBar(title: 'Create Task', showBack: true),
      body: projects.when(
        data: (projectItems) {
          if (_projectId.isEmpty && projectItems.isNotEmpty) {
            _projectId = projectItems.first.id;
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KTextField(
                  label: 'Task Title',
                  hint: 'Review homepage responsive states',
                  controller: _titleController,
                  leadingIcon: Iconsax.tick_square,
                  validator: (value) =>
                      Validators.required(value, label: 'Task title'),
                ),
                const SizedBox(height: AppSpacing.md),
                if (projectItems.isNotEmpty)
                  _KDropdown(
                    label: 'Project',
                    value: _projectId,
                    values: projectItems.map((project) => project.id).toList(),
                    labelFor: (value) =>
                        projectItems
                            .where((project) => project.id == value)
                            .firstOrNull
                            ?.name ??
                        value,
                    onChanged: (value) {
                      setState(() {
                        _projectId = value;
                        _milestoneId = '';
                      });
                    },
                  )
                else
                  const KEmptyState(
                    icon: Iconsax.task_square,
                    title: 'No projects yet',
                    subtitle: 'Create a project before assigning tasks.',
                  ),
                const SizedBox(height: AppSpacing.md),
                if (milestones != null)
                  milestones.when(
                    data: (items) {
                      if (_milestoneId.isEmpty && items.isNotEmpty) {
                        _milestoneId = items.first.id;
                      }
                      if (items.isEmpty) return const SizedBox.shrink();
                      return _KDropdown(
                        label: 'Milestone',
                        value: _milestoneId,
                        values: items.map((item) => item.id).toList(),
                        labelFor: (value) =>
                            items
                                .where((item) => item.id == value)
                                .firstOrNull
                                ?.title ??
                            value,
                        onChanged: (value) =>
                            setState(() => _milestoneId = value),
                      );
                    },
                    loading: () => KShimmer.leadCard(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Description',
                  hint: 'Task details and acceptance criteria',
                  controller: _descriptionController,
                  maxLines: 4,
                  leadingIcon: Iconsax.document_text,
                ),
                const SizedBox(height: AppSpacing.md),
                _KDropdown(
                  label: 'Priority',
                  value: _priority,
                  values: taskPriorityValues,
                  labelFor: taskPriorityLabel,
                  onChanged: (value) => setState(() => _priority = value),
                ),
                const SizedBox(height: AppSpacing.md),
                _KDropdown(
                  label: 'Status',
                  value: _status,
                  values: taskStatusValues,
                  labelFor: taskStatusLabel,
                  onChanged: (value) => setState(() => _status = value),
                ),
                const SizedBox(height: AppSpacing.md),
                KCard(
                  child: Column(
                    children: [
                      _ActionRow(
                        icon: Iconsax.calendar,
                        label: 'Due Date',
                        value: KDateUtils.shortDate(_dueDate),
                        onTap: _pickDate,
                      ),
                      const Divider(),
                      _ActionRow(
                        icon: Iconsax.clock,
                        label: 'Due Time',
                        value: _dueTime.format(context),
                        onTap: _pickTime,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                KButton(
                  label: 'Create Task',
                  icon: Iconsax.tick_circle,
                  isLoading: _isSaving,
                  onTap: projectItems.isEmpty ? null : _createTask,
                ),
              ],
            ),
          );
        },
        loading: () => const _TasksLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Projects could not load',
          onRetry: () => ref.invalidate(projectsProvider),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _dueTime,
    );
    if (picked != null) setState(() => _dueTime = picked);
  }

  Future<void> _createTask() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);

    final dueAt = DateTime(
      _dueDate.year,
      _dueDate.month,
      _dueDate.day,
      _dueTime.hour,
      _dueTime.minute,
    );

    final task = await ref
        .read(deliveryRepositoryProvider)
        .createTask(
          TaskDraft(
            title: _titleController.text,
            projectId: _projectId,
            milestoneId: _milestoneId,
            description: _descriptionController.text,
            status: _status,
            priority: _priority,
            dueAt: dueAt,
          ),
        );
    ref.invalidate(tasksProvider);
    ref.invalidate(projectTasksProvider(_projectId));
    ref.invalidate(projectBundleProvider(_projectId));

    if (!mounted) return;
    setState(() => _isSaving = false);
    context.go('/tasks/${task.id}');
  }
}

class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = ref.watch(taskProvider(taskId));

    return Scaffold(
      appBar: const KAppBar(title: 'Task Detail', showBack: true),
      body: task.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.tick_square,
              title: 'Task not found',
              subtitle: 'This task is no longer available.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              KCard(
                accentColor: _priorityColor(item.priority),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(item.title, style: AppTypography.title),
                        ),
                        KBadge(label: item.statusLabel, type: item.statusBadge),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      item.projectName ?? 'No project',
                      style: AppTypography.caption,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      item.description ?? 'No task description yet.',
                      style: AppTypography.body.copyWith(
                        color: AppColors.mediumGray,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _DetailRow(
                      icon: Iconsax.flag,
                      label: 'Priority',
                      value: item.priorityLabel,
                    ),
                    _DetailRow(
                      icon: Iconsax.user,
                      label: 'Assignee',
                      value: item.assigneeName ?? 'Unassigned',
                    ),
                    _DetailRow(
                      icon: Iconsax.task_square,
                      label: 'Milestone',
                      value: item.milestoneTitle ?? 'Not set',
                    ),
                    _DetailRow(
                      icon: Iconsax.clock,
                      label: 'Due',
                      value: item.dueAt == null
                          ? 'Not set'
                          : KDateUtils.shortDate(item.dueAt!),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: KButton(
                      label: 'Progress',
                      icon: Iconsax.timer_start,
                      type: KButtonType.ghost,
                      onTap: () => _updateStatus(ref, item, 'in_progress'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: KButton(
                      label: 'Done',
                      icon: Iconsax.tick_circle,
                      type: KButtonType.secondary,
                      onTap: () => _updateStatus(ref, item, 'done'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              KButton(
                label: 'Open Project',
                icon: Iconsax.task_square,
                onTap: item.projectId == null
                    ? null
                    : () => context.push('/projects/${item.projectId}'),
              ),
            ],
          );
        },
        loading: () => const _TasksLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Task could not load',
          onRetry: () => ref.invalidate(taskProvider(taskId)),
        ),
      ),
    );
  }

  Future<void> _updateStatus(
    WidgetRef ref,
    DeliveryTask task,
    String status,
  ) async {
    await ref
        .read(deliveryRepositoryProvider)
        .updateTaskStatus(taskId: task.id, status: status);
    ref.invalidate(taskProvider(task.id));
    ref.invalidate(tasksProvider);
    if (task.projectId != null) {
      ref.invalidate(projectTasksProvider(task.projectId!));
      ref.invalidate(projectBundleProvider(task.projectId!));
    }
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task});

  final DeliveryTask task;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/tasks/${task.id}'),
      accentColor: _priorityColor(task.priority),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(task.title, style: AppTypography.subtitle)),
              KBadge(label: task.statusLabel, type: task.statusBadge),
            ],
          ),
          const SizedBox(height: 2),
          Text(task.projectName ?? 'No project', style: AppTypography.caption),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              KBadge(label: task.priorityLabel, type: task.priorityBadge),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  task.assigneeName ?? task.milestoneTitle ?? 'Unassigned',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption,
                ),
              ),
              Text(
                task.dueAt == null
                    ? 'No due date'
                    : KDateUtils.dayAndMonth(task.dueAt!),
                style: AppTypography.micro,
              ),
            ],
          ),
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primaryBlue),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(label, style: AppTypography.caption)),
          Expanded(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTypography.body,
            ),
          ),
        ],
      ),
    );
  }
}

class _TasksLoadingList extends StatelessWidget {
  const _TasksLoadingList();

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

const taskFilterOptions = {
  'all': 'All',
  'todo': 'To Do',
  'in_progress': 'Progress',
  'blocked': 'Blocked',
  'done': 'Done',
};

const taskStatusValues = ['todo', 'in_progress', 'blocked', 'done'];
const taskPriorityValues = ['low', 'normal', 'medium', 'high', 'urgent'];

String taskStatusLabel(String value) {
  return switch (value) {
    'todo' => 'To Do',
    'in_progress' => 'In Progress',
    'blocked' => 'Blocked',
    'done' => 'Done',
    _ => value,
  };
}

String taskPriorityLabel(String value) {
  return switch (value) {
    'low' => 'Low',
    'normal' => 'Normal',
    'medium' => 'Medium',
    'high' => 'High',
    'urgent' => 'Urgent',
    _ => value,
  };
}

Color _priorityColor(String priority) {
  return switch (priority) {
    'urgent' || 'high' => AppColors.errorRed,
    'medium' => AppColors.warningAmber,
    _ => AppColors.primaryBlue,
  };
}
