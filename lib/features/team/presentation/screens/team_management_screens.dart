import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../../../app/router/route_guards.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_avatar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../../../core/widgets/k_text_field.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../domain/team_models.dart';
import '../providers/team_providers.dart';

class TeamMembersScreen extends ConsumerWidget {
  const TeamMembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(teamMembersProvider);
    final role = ref.watch(authControllerProvider).state.user?.role;
    final isAdmin = role == UserRole.admin;

    return Scaffold(
      appBar: KAppBar(
        title: 'Team',
        actions: [
          if (isAdmin)
            IconButton(
              tooltip: 'Roles',
              icon: const Icon(Iconsax.shield, size: 20),
              color: AppColors.mediumGray,
              onPressed: () => context.push('/team-management/roles'),
            ),
          if (isAdmin)
            IconButton(
              tooltip: 'Add Team Member',
              icon: const Icon(Iconsax.profile_add, size: 20),
              color: AppColors.mediumGray,
              onPressed: () => context.push('/team-management/new'),
            ),
        ],
      ),
      body: members.when(
        data: (items) {
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(teamMembersProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (items.isEmpty)
                  KEmptyState(
                    icon: Iconsax.profile_2user,
                    title: 'No team members found',
                    subtitle:
                        'Invite your internal team to start collaborating.',
                    actionLabel: isAdmin ? 'Add Team Member' : null,
                    onAction: isAdmin
                        ? () => context.push('/team-management/new')
                        : null,
                  )
                else
                  for (final member in items) ...[
                    _TeamMemberCard(member: member),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _TeamLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Team could not load',
          onRetry: () => ref.invalidate(teamMembersProvider),
        ),
      ),
    );
  }
}

class TeamMemberDetailScreen extends ConsumerWidget {
  const TeamMemberDetailScreen({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(teamMemberProvider(memberId));

    return Scaffold(
      appBar: const KAppBar(title: 'Team Member', showBack: true),
      body: member.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.profile_2user,
              title: 'Team member not found',
              subtitle: 'This user may have been removed.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _MemberProfileCard(member: item),
              const SizedBox(height: AppSpacing.md),
              _MemberStats(member: item),
              const SizedBox(height: AppSpacing.md),
              if (item.isInvite)
                _InviteActivity(member: item)
              else ...[
                _SectionHeader(title: 'Assigned Projects', icon: Iconsax.box),
                const SizedBox(height: AppSpacing.sm),
                if (item.projects.isEmpty)
                  const _InlineEmpty(
                    icon: Iconsax.box,
                    title: 'No assigned projects',
                    subtitle: 'Project assignments will appear here.',
                  )
                else
                  for (final project in item.projects) ...[
                    _ProjectRow(project: project),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                const SizedBox(height: AppSpacing.md),
                _SectionHeader(
                  title: 'Assigned Tasks',
                  icon: Iconsax.task_square,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (item.tasks.isEmpty)
                  const _InlineEmpty(
                    icon: Iconsax.task_square,
                    title: 'No assigned tasks',
                    subtitle: 'Task assignments will appear here.',
                  )
                else
                  for (final task in item.tasks.take(8)) ...[
                    _TaskRow(task: task),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                const SizedBox(height: AppSpacing.md),
                _ActivityCard(member: item),
              ],
            ],
          );
        },
        loading: () => const _TeamLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Team member could not load',
          onRetry: () => ref.invalidate(teamMemberProvider(memberId)),
        ),
      ),
    );
  }
}

class AddTeamMemberScreen extends ConsumerStatefulWidget {
  const AddTeamMemberScreen({super.key});

  @override
  ConsumerState<AddTeamMemberScreen> createState() =>
      _AddTeamMemberScreenState();
}

class _AddTeamMemberScreenState extends ConsumerState<AddTeamMemberScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  var _role = 'team_member';
  late List<RolePermission> _permissions;
  var _isSaving = false;

  @override
  void initState() {
    super.initState();
    _permissions = defaultPermissionsForRole(_role);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const KAppBar(title: 'Add Team Member', showBack: true),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            KTextField(
              label: 'Name',
              hint: 'Full name',
              controller: _nameController,
              leadingIcon: Iconsax.user,
              validator: (value) => Validators.required(value, label: 'Name'),
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Email',
              hint: 'member@company.com',
              controller: _emailController,
              leadingIcon: Iconsax.sms,
              keyboardType: TextInputType.emailAddress,
              validator: Validators.email,
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Phone',
              hint: '+1 555 000 0000',
              controller: _phoneController,
              leadingIcon: Iconsax.call,
            ),
            const SizedBox(height: AppSpacing.md),
            _RoleDropdown(
              value: _role,
              onChanged: (value) => setState(() {
                _role = value;
                _permissions = defaultPermissionsForRole(value);
              }),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Permissions', style: AppTypography.subtitle),
            const SizedBox(height: AppSpacing.sm),
            _PermissionEditor(
              permissions: _permissions,
              onChanged: (permission) => setState(() {
                final index = _permissions.indexWhere(
                  (item) => item.feature == permission.feature,
                );
                if (index != -1) _permissions[index] = permission;
              }),
            ),
            const SizedBox(height: AppSpacing.xl),
            KButton(
              label: 'Send Invite',
              icon: Iconsax.send_2,
              isLoading: _isSaving,
              onTap: _isSaving ? null : _sendInvite,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendInvite() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await ref
          .read(teamRepositoryProvider)
          .inviteMember(
            TeamMemberDraft(
              name: _nameController.text,
              email: _emailController.text,
              phone: _phoneController.text,
              role: _role,
              permissions: _permissions,
            ),
          );
      ref.invalidate(teamMembersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Team invite saved')));
      context.go('/team-management');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Team invite could not be saved')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class RolesPermissionsScreen extends ConsumerStatefulWidget {
  const RolesPermissionsScreen({super.key});

  @override
  ConsumerState<RolesPermissionsScreen> createState() =>
      _RolesPermissionsScreenState();
}

class _RolesPermissionsScreenState
    extends ConsumerState<RolesPermissionsScreen> {
  var _role = 'admin';

  @override
  Widget build(BuildContext context) {
    final permissions = ref.watch(rolePermissionsProvider(_role));

    return Scaffold(
      appBar: const KAppBar(title: 'Roles & Permissions', showBack: true),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _RoleChips(
            value: _role,
            onChanged: (value) => setState(() => _role = value),
          ),
          const SizedBox(height: AppSpacing.md),
          permissions.when(
            data: (items) => _PermissionMatrix(
              permissions: items,
              onChanged: _updatePermission,
            ),
            loading: () => const _TeamLoadingList(shrinkWrap: true),
            error: (_, _) => KErrorState(
              message: 'Permissions could not load',
              onRetry: () => ref.invalidate(rolePermissionsProvider(_role)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _updatePermission(RolePermission permission) async {
    await ref.read(teamRepositoryProvider).updateRolePermission(permission);
    ref.invalidate(rolePermissionsProvider(_role));
  }
}

class _TeamMemberCard extends StatelessWidget {
  const _TeamMemberCard({required this.member});

  final TeamMember member;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/team-management/${member.id}'),
      accentColor: member.isInvite
          ? AppColors.warningAmber
          : member.isActive
          ? AppColors.successGreen
          : AppColors.mediumGray,
      child: Row(
        children: [
          KAvatar(initials: _initials(member.name)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        member.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.subtitle,
                      ),
                    ),
                    _StatusDot(
                      color: member.isInvite
                          ? AppColors.warningAmber
                          : member.isActive
                          ? AppColors.successGreen
                          : AppColors.mediumGray,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    KBadge(label: member.roleLabel, type: member.roleBadge),
                    KBadge(label: member.statusLabel, type: KBadgeType.draft),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${member.activeProjects} active projects • ${member.activeTasks} active tasks',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberProfileCard extends StatelessWidget {
  const _MemberProfileCard({required this.member});

  final TeamMember member;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        children: [
          Row(
            children: [
              KAvatar(
                initials: _initials(member.name),
                size: KAvatarSize.large,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(member.name, style: AppTypography.title),
                    Text(member.email, style: AppTypography.caption),
                    if (member.phone != null && member.phone!.isNotEmpty)
                      Text(member.phone!, style: AppTypography.caption),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              KBadge(label: member.roleLabel, type: member.roleBadge),
              const SizedBox(width: AppSpacing.xs),
              KBadge(label: member.statusLabel, type: KBadgeType.info),
            ],
          ),
        ],
      ),
    );
  }
}

class _MemberStats extends StatelessWidget {
  const _MemberStats({required this.member});

  final TeamMember member;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            label: 'Projects',
            value: member.activeProjects.toString(),
            icon: Iconsax.box,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _StatTile(
            label: 'Tasks',
            value: member.activeTasks.toString(),
            icon: Iconsax.task_square,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _StatTile(
            label: 'Done',
            value: member.completedTasksThisMonth.toString(),
            icon: Iconsax.tick_circle,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return KCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primaryBlue),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: AppTypography.subtitle),
          Text(label, style: AppTypography.micro),
        ],
      ),
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({required this.project});

  final TeamProject project;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          const Icon(Iconsax.box, color: AppColors.primaryBlue, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(project.name, style: AppTypography.body),
                Text(
                  '${project.progress}% complete',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          KBadge(label: project.status, type: KBadgeType.info),
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task});

  final TeamTask task;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          const Icon(
            Iconsax.task_square,
            color: AppColors.primaryBlue,
            size: 20,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, style: AppTypography.body),
                Text(
                  task.projectName ?? 'No project',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          KBadge(label: task.status, type: KBadgeType.draft),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.member});

  final TeamMember member;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          const Icon(Iconsax.timer, color: AppColors.mediumGray, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Last active ${timeago.format(member.updatedAt)}',
              style: AppTypography.body,
            ),
          ),
        ],
      ),
    );
  }
}

class _InviteActivity extends StatelessWidget {
  const _InviteActivity({required this.member});

  final TeamMember member;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.warningAmber,
      child: Row(
        children: [
          const Icon(Iconsax.sms, color: AppColors.warningAmber, size: 22),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Invite sent ${timeago.format(member.createdAt)}. Account remains inactive until registration is completed.',
              style: AppTypography.body,
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleDropdown extends StatelessWidget {
  const _RoleDropdown({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Role', style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          initialValue: value,
          items: [
            for (final role in teamManageableRoles)
              DropdownMenuItem(value: role, child: Text(teamRoleLabel(role))),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
          decoration: const InputDecoration(prefixIcon: Icon(Iconsax.shield)),
        ),
      ],
    );
  }
}

class _RoleChips extends StatelessWidget {
  const _RoleChips({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final role in teamManageableRoles) ...[
            ChoiceChip(
              avatar: Icon(teamRoleIcon(role), size: 16),
              label: Text(teamRoleLabel(role)),
              selected: value == role,
              onSelected: (_) => onChanged(role),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _PermissionEditor extends StatelessWidget {
  const _PermissionEditor({required this.permissions, required this.onChanged});

  final List<RolePermission> permissions;
  final ValueChanged<RolePermission> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final permission in permissions) ...[
          _PermissionRow(permission: permission, onChanged: onChanged),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _PermissionMatrix extends StatelessWidget {
  const _PermissionMatrix({required this.permissions, required this.onChanged});

  final List<RolePermission> permissions;
  final ValueChanged<RolePermission> onChanged;

  @override
  Widget build(BuildContext context) {
    return _PermissionEditor(permissions: permissions, onChanged: onChanged);
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({required this.permission, required this.onChanged});

  final RolePermission permission;
  final ValueChanged<RolePermission> onChanged;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(permission.featureLabel, style: AppTypography.body),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              _PermissionToggle(
                label: 'View',
                value: permission.canView,
                onChanged: (value) =>
                    onChanged(permission.copyWith(canView: value)),
              ),
              _PermissionToggle(
                label: 'Create',
                value: permission.canCreate,
                onChanged: (value) =>
                    onChanged(permission.copyWith(canCreate: value)),
              ),
              _PermissionToggle(
                label: 'Edit',
                value: permission.canEdit,
                onChanged: (value) =>
                    onChanged(permission.copyWith(canEdit: value)),
              ),
              _PermissionToggle(
                label: 'Delete',
                value: permission.canDelete,
                onChanged: (value) =>
                    onChanged(permission.copyWith(canDelete: value)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PermissionToggle extends StatelessWidget {
  const _PermissionToggle({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: value,
      onSelected: onChanged,
      avatar: Icon(
        value ? Iconsax.tick_circle : Iconsax.close_circle,
        size: 16,
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primaryBlue),
        const SizedBox(width: AppSpacing.xs),
        Text(title, style: AppTypography.subtitle),
      ],
    );
  }
}

class _InlineEmpty extends StatelessWidget {
  const _InlineEmpty({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          Icon(icon, size: 22, color: AppColors.mediumGray),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.body),
                Text(subtitle, style: AppTypography.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: const SizedBox(width: 10, height: 10),
    );
  }
}

class _TeamLoadingList extends StatelessWidget {
  const _TeamLoadingList({this.shrinkWrap = false});

  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: shrinkWrap
          ? EdgeInsets.zero
          : const EdgeInsets.all(AppSpacing.md),
      children: const [
        KShimmer(child: SizedBox(height: 96, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 96, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 96, width: double.infinity)),
      ],
    );
  }
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'TM';
  if (parts.length == 1) return parts.first.characters.first.toUpperCase();
  return '${parts.first.characters.first}${parts.last.characters.first}'
      .toUpperCase();
}
