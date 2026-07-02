import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../domain/ai_center_models.dart';
import '../providers/ai_center_providers.dart';

class AiDashboardScreen extends ConsumerWidget {
  const AiDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(aiDashboardProvider);

    return Scaffold(
      appBar: KAppBar(
        title: 'AI Center',
        actions: [
          IconButton(
            tooltip: 'AI Assistant',
            icon: const Icon(Iconsax.messages, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/ai/assistant'),
          ),
          IconButton(
            tooltip: 'Automations',
            icon: const Icon(Iconsax.setting_2, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/ai/automations'),
          ),
        ],
      ),
      body: dashboard.when(
        data: (data) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(aiDashboardProvider),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              if (!ApiConstants.aiEnabled) ...[
                const _AiComingSoonCard(),
                const SizedBox(height: AppSpacing.md),
              ],
              _AiSummaryCard(data: data),
              const SizedBox(height: AppSpacing.md),
              _SectionHeader(title: 'Lead Insights', icon: Iconsax.chart),
              const SizedBox(height: AppSpacing.sm),
              if (data.leadInsights.isEmpty)
                const _InlineEmpty(
                  icon: Iconsax.chart,
                  title: 'No lead insights yet',
                  subtitle: 'AI summaries from CRM leads will appear here.',
                )
              else
                for (final insight in data.leadInsights.take(5)) ...[
                  _LeadInsightCard(insight: insight),
                  const SizedBox(height: AppSpacing.sm),
                ],
              const SizedBox(height: AppSpacing.md),
              _SectionHeader(
                title: 'Pending AI Drafts',
                icon: Iconsax.document_text,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (data.pendingDrafts.isEmpty)
                const _InlineEmpty(
                  icon: Iconsax.document_text,
                  title: 'No drafts waiting',
                  subtitle: 'AI proposal and ticket drafts will queue here.',
                )
              else
                for (final draft in data.pendingDrafts) ...[
                  _PendingDraftCard(draft: draft),
                  const SizedBox(height: AppSpacing.sm),
                ],
              const SizedBox(height: AppSpacing.md),
              _SectionHeader(
                title: 'Automation Logs',
                icon: Iconsax.timer_start,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (data.automationLogs.isEmpty)
                const _InlineEmpty(
                  icon: Iconsax.timer_start,
                  title: 'No automation logs',
                  subtitle: 'Triggered AI automation history will appear here.',
                )
              else
                for (final log in data.automationLogs) ...[
                  _AutomationLogCard(log: log),
                  const SizedBox(height: AppSpacing.sm),
                ],
            ],
          ),
        ),
        loading: () => const _AiLoadingList(),
        error: (_, _) => KErrorState(
          message: 'AI Center could not load',
          onRetry: () => ref.invalidate(aiDashboardProvider),
        ),
      ),
    );
  }
}

class AiAssistantScreen extends ConsumerStatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  ConsumerState<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends ConsumerState<AiAssistantScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  var _isSending = false;

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(aiChatMessagesProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'AI Assistant', showBack: true),
      body: Column(
        children: [
          Expanded(
            child: messages.when(
              data: (items) {
                if (items.isEmpty) {
                  return KEmptyState(
                    icon: Iconsax.cpu,
                    title: ApiConstants.aiEnabled
                        ? 'Ask the AI Assistant'
                        : 'AI Assistant coming soon',
                    subtitle: ApiConstants.aiEnabled
                        ? 'Summarize clients, draft replies, create proposal notes, or explain business data.'
                        : 'Connect an AI key to unlock summaries, drafts, replies, and suggestions.',
                  );
                }

                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _scrollEnd(),
                );
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    return _AiMessageBubble(
                      message: items[index],
                      onCreateTask: () =>
                          _snack('Task creation handoff is ready.'),
                      onSendToClient: () =>
                          _snack('Client send handoff is ready.'),
                    );
                  },
                );
              },
              loading: () => const _AiLoadingList(),
              error: (_, _) => KErrorState(
                message: 'AI chat could not load',
                onRetry: () => ref.invalidate(aiChatMessagesProvider),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: _AssistantInputBar(
              controller: _controller,
              isSending: _isSending,
              onSend: _send,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;

    _controller.clear();
    setState(() => _isSending = true);
    try {
      await ref.read(aiCenterRepositoryProvider).sendAssistantMessage(text);
      ref.invalidate(aiChatMessagesProvider);
      ref.invalidate(aiDashboardProvider);
    } catch (error) {
      _snack(error.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _scrollEnd() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _AiComingSoonCard extends StatelessWidget {
  const _AiComingSoonCard();

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.infoPurple,
      child: Row(
        children: [
          const Icon(Iconsax.cpu, color: AppColors.infoPurple),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AI coming soon', style: AppTypography.subtitle),
                const SizedBox(height: 2),
                Text(
                  'Live AI actions will unlock after a Gemini or OpenAI key is connected.',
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

class AiAutomationsScreen extends ConsumerWidget {
  const AiAutomationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(aiAutomationRulesProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'AI Automations', showBack: true),
      body: rules.when(
        data: (items) {
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(aiAutomationRulesProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KButton(
                  label: 'Add New Rule',
                  icon: Iconsax.add_circle,
                  onTap: () => _showPresetSheet(context, ref),
                ),
                const SizedBox(height: AppSpacing.md),
                if (items.isEmpty)
                  KEmptyState(
                    icon: Iconsax.setting_2,
                    title: 'No automation rules',
                    subtitle:
                        'Add a preset rule to start AI-assisted operations.',
                    actionLabel: 'Add Rule',
                    onAction: () => _showPresetSheet(context, ref),
                  )
                else
                  for (final rule in items) ...[
                    _AutomationRuleCard(rule: rule),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _AiLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Automation rules could not load',
          onRetry: () => ref.invalidate(aiAutomationRulesProvider),
        ),
      ),
    );
  }

  void _showPresetSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Text('Preset Rules', style: AppTypography.subtitle),
              const SizedBox(height: AppSpacing.sm),
              for (final preset in aiAutomationPresets) ...[
                ListTile(
                  leading: Icon(preset.icon, color: AppColors.primaryBlue),
                  title: Text(preset.title, style: AppTypography.body),
                  subtitle: Text(
                    '${preset.triggerText} -> ${preset.actionText}',
                    style: AppTypography.caption,
                  ),
                  onTap: () async {
                    Navigator.of(context).pop();
                    await ref
                        .read(aiCenterRepositoryProvider)
                        .createRuleFromPreset(preset);
                    ref.invalidate(aiAutomationRulesProvider);
                    ref.invalidate(aiDashboardProvider);
                  },
                ),
                const Divider(height: 1),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _AiSummaryCard extends StatelessWidget {
  const _AiSummaryCard({required this.data});

  final AiCenterDashboardData data;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.infoPurple,
      child: Row(
        children: [
          const Icon(Iconsax.cpu, size: 32, color: AppColors.infoPurple),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AI Activity', style: AppTypography.subtitle),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${NumberFormat.compact().format(data.tokensUsedThisMonth)} tokens this month',
                  style: AppTypography.body,
                ),
                Text(
                  '${data.actionsThisMonth} AI actions taken',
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

class _LeadInsightCard extends StatelessWidget {
  const _LeadInsightCard({required this.insight});

  final AiLeadInsight insight;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/leads/${insight.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  insight.leadName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.subtitle,
                ),
              ),
              KBadge(label: 'Score ${insight.score}', type: KBadgeType.ai),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            insight.summary,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.body,
          ),
          const SizedBox(height: AppSpacing.sm),
          KButton(
            label: insight.suggestedAction,
            icon: Iconsax.magic_star,
            type: KButtonType.ghost,
            isFullWidth: false,
            onTap: () => context.push('/leads/${insight.id}'),
          ),
        ],
      ),
    );
  }
}

class _PendingDraftCard extends StatelessWidget {
  const _PendingDraftCard({required this.draft});

  final AiPendingDraft draft;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: draft.route == null ? null : () => context.push(draft.route!),
      accentColor: AppColors.infoPurple,
      child: Row(
        children: [
          const Icon(Iconsax.document_text, color: AppColors.infoPurple),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  draft.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  timeago.format(draft.createdAt),
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          KBadge(label: draft.type.replaceAll('_', ' '), type: draft.badgeType),
        ],
      ),
    );
  }
}

class _AutomationLogCard extends StatelessWidget {
  const _AutomationLogCard({required this.log});

  final AiAutomationLog log;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          const Icon(Iconsax.timer_start, color: AppColors.primaryBlue),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log.type,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  log.triggerText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption,
                ),
                Text(timeago.format(log.createdAt), style: AppTypography.micro),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          KBadge(label: log.status, type: log.statusBadge),
        ],
      ),
    );
  }
}

class _AutomationRuleCard extends ConsumerWidget {
  const _AutomationRuleCard({required this.rule});

  final AiAutomationRule rule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return KCard(
      accentColor: rule.isEnabled
          ? AppColors.successGreen
          : AppColors.mediumGray,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            rule.isEnabled ? Iconsax.tick_circle : Iconsax.close_circle,
            color: rule.isEnabled
                ? AppColors.successGreen
                : AppColors.mediumGray,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rule.title, style: AppTypography.subtitle),
                const SizedBox(height: AppSpacing.xs),
                Text(rule.triggerText, style: AppTypography.body),
                const SizedBox(height: AppSpacing.xxs),
                Text(rule.actionText, style: AppTypography.caption),
              ],
            ),
          ),
          Switch(
            value: rule.isEnabled,
            onChanged: (value) async {
              await ref
                  .read(aiCenterRepositoryProvider)
                  .toggleRule(rule.id, value);
              ref.invalidate(aiAutomationRulesProvider);
            },
          ),
        ],
      ),
    );
  }
}

class _AiMessageBubble extends StatelessWidget {
  const _AiMessageBubble({
    required this.message,
    required this.onCreateTask,
    required this.onSendToClient,
  });

  final AiChatMessage message;
  final VoidCallback onCreateTask;
  final VoidCallback onSendToClient;

  @override
  Widget build(BuildContext context) {
    final isAi = message.isAssistant;
    return Align(
      alignment: isAi ? Alignment.centerLeft : Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isAi ? AppColors.white : AppColors.primaryBlue,
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              border: isAi ? Border.all(color: AppColors.borderGray) : null,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isAi) ...[
                    const KBadge(label: 'AI', type: KBadgeType.ai),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  Text(
                    message.content,
                    style: AppTypography.body.copyWith(
                      color: isAi ? AppColors.darkNavy : AppColors.white,
                    ),
                  ),
                  if (isAi) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        KButton(
                          label: 'Create Task',
                          icon: Iconsax.task_square,
                          type: KButtonType.ghost,
                          isFullWidth: false,
                          onTap: onCreateTask,
                        ),
                        KButton(
                          label: 'Send to Client',
                          icon: Iconsax.send_2,
                          type: KButtonType.ghost,
                          isFullWidth: false,
                          onTap: onSendToClient,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AssistantInputBar extends StatelessWidget {
  const _AssistantInputBar({
    required this.controller,
    required this.isSending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isSending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.borderGray)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: const InputDecoration(
                  hintText: 'Ask AI about clients, proposals, tasks...',
                  prefixIcon: Icon(Iconsax.cpu),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton.filled(
              tooltip: 'Send',
              onPressed: isSending ? null : onSend,
              icon: isSending
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Iconsax.send_2),
            ),
          ],
        ),
      ),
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
          Icon(icon, size: 24, color: AppColors.mediumGray),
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

class _AiLoadingList extends StatelessWidget {
  const _AiLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        KShimmer(child: SizedBox(height: 96, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 112, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 112, width: double.infinity)),
      ],
    );
  }
}
