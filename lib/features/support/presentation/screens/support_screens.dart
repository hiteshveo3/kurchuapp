import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';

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
import '../../../../core/widgets/k_search_bar.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../../../core/widgets/k_text_field.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../domain/support_models.dart';
import '../providers/support_providers.dart';

class SupportTicketsListScreen extends ConsumerStatefulWidget {
  const SupportTicketsListScreen({super.key});

  @override
  ConsumerState<SupportTicketsListScreen> createState() =>
      _SupportTicketsListScreenState();
}

class _SupportTicketsListScreenState
    extends ConsumerState<SupportTicketsListScreen> {
  var _filter = 'all';
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final tickets = ref.watch(supportTicketsProvider);
    final role = ref.watch(authControllerProvider).state.user?.role;
    final canCreate = role == UserRole.client || role == UserRole.admin;

    return Scaffold(
      appBar: KAppBar(
        title: 'Support',
        actions: [
          IconButton(
            tooltip: 'Knowledge Base',
            icon: const Icon(Iconsax.book, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/support/knowledge'),
          ),
          if (canCreate)
            IconButton(
              tooltip: 'Create Ticket',
              icon: const Icon(Iconsax.add_circle, size: 20),
              color: AppColors.mediumGray,
              onPressed: () => context.push('/support/new'),
            )
          else
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Iconsax.refresh, size: 20),
              color: AppColors.mediumGray,
              onPressed: () => ref.invalidate(supportTicketsProvider),
            ),
        ],
      ),
      body: tickets.when(
        data: (items) {
          final filtered = _filterTickets(items);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(supportTicketsProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _SupportSummary(tickets: items),
                const SizedBox(height: AppSpacing.md),
                KSearchBar(
                  hint: 'Search tickets',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: AppSpacing.sm),
                _TicketFilter(
                  value: _filter,
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  KEmptyState(
                    icon: Iconsax.message_question,
                    title: 'No tickets found',
                    subtitle: 'Create a ticket or clear the active filter.',
                    actionLabel: canCreate ? 'Create Ticket' : null,
                    onAction: canCreate
                        ? () => context.push('/support/new')
                        : null,
                  )
                else
                  for (final ticket in filtered) ...[
                    _TicketCard(ticket: ticket),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _SupportLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Support tickets could not load',
          onRetry: () => ref.invalidate(supportTicketsProvider),
        ),
      ),
    );
  }

  List<SupportTicket> _filterTickets(List<SupportTicket> tickets) {
    final normalizedQuery = _query.trim().toLowerCase();
    return tickets.where((ticket) {
      final filterMatches = switch (_filter) {
        'open' => ticket.status == 'open',
        'in_progress' => ticket.status == 'in_progress',
        'resolved' => ticket.status == 'resolved',
        'urgent' => ticket.priority == 'urgent',
        _ => true,
      };
      final queryMatches =
          normalizedQuery.isEmpty ||
          ticket.subject.toLowerCase().contains(normalizedQuery) ||
          ticket.displayClient.toLowerCase().contains(normalizedQuery) ||
          ticket.displayProject.toLowerCase().contains(normalizedQuery);
      return filterMatches && queryMatches;
    }).toList();
  }
}

class CreateTicketScreen extends ConsumerStatefulWidget {
  const CreateTicketScreen({super.key});

  @override
  ConsumerState<CreateTicketScreen> createState() => _CreateTicketScreenState();
}

class _CreateTicketScreenState extends ConsumerState<CreateTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _descriptionController = TextEditingController();
  var _category = 'technical';
  var _priority = 'medium';
  String? _projectId;
  String? _attachmentName;
  var _isSaving = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(supportProjectOptionsProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Create Ticket', showBack: true),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Text('Category', style: AppTypography.caption),
            const SizedBox(height: AppSpacing.xs),
            _CategorySelector(
              value: _category,
              onChanged: (value) => setState(() => _category = value),
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Subject',
              hint: 'Short summary of the issue',
              controller: _subjectController,
              leadingIcon: Iconsax.message_question,
              validator: (value) =>
                  Validators.required(value, label: 'Subject'),
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Description',
              hint: 'Please describe your issue in detail',
              controller: _descriptionController,
              leadingIcon: Iconsax.document_text,
              maxLines: 5,
              validator: (value) =>
                  Validators.required(value, label: 'Description'),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Priority', style: AppTypography.caption),
            const SizedBox(height: AppSpacing.xs),
            _PrioritySelector(
              value: _priority,
              onChanged: (value) => setState(() => _priority = value),
            ),
            const SizedBox(height: AppSpacing.md),
            projects.when(
              data: (options) => _ProjectDropdown(
                value: _projectId,
                options: options,
                onChanged: (value) => setState(() => _projectId = value),
              ),
              loading: () => KShimmer.messageCard(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            const SizedBox(height: AppSpacing.md),
            _AttachmentPicker(
              attachmentName: _attachmentName,
              onPick: _pickAttachment,
              onClear: () => setState(() => _attachmentName = null),
            ),
            const SizedBox(height: AppSpacing.xl),
            KButton(
              label: 'Submit Ticket',
              icon: Iconsax.send_2,
              isLoading: _isSaving,
              onTap: _isSaving ? null : _submitTicket,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAttachment() async {
    final result = await FilePicker.pickFiles(withData: false);
    if (result == null || result.files.isEmpty) return;
    setState(() => _attachmentName = result.files.single.name);
  }

  Future<void> _submitTicket() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final ticket = await ref
          .read(supportRepositoryProvider)
          .createTicket(
            SupportTicketDraft(
              category: _category,
              subject: _subjectController.text,
              description: _descriptionController.text,
              priority: _priority,
              projectId: _projectId,
              attachmentName: _attachmentName,
            ),
          );
      ref.invalidate(supportTicketsProvider);
      if (!mounted) return;
      context.go('/support/${ticket.id}');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ticket could not be created')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class TicketDetailScreen extends ConsumerStatefulWidget {
  const TicketDetailScreen({super.key, required this.ticketId});

  final String ticketId;

  @override
  ConsumerState<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends ConsumerState<TicketDetailScreen> {
  final _replyController = TextEditingController();
  final _scrollController = ScrollController();
  final List<TicketMessage> _localMessages = [];
  var _isSending = false;
  var _internalMode = false;
  var _showAiReply = true;
  String? _attachmentName;

  @override
  void dispose() {
    _replyController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ticket = ref.watch(supportTicketProvider(widget.ticketId));
    final role = ref.watch(authControllerProvider).state.user?.role;
    final canUseAgentTools = role?.isInternal ?? false;

    return ticket.when(
      data: (item) {
        if (item == null) {
          return const Scaffold(
            appBar: KAppBar(title: 'Ticket', showBack: true),
            body: KEmptyState(
              icon: Iconsax.message_question,
              title: 'Ticket not found',
              subtitle: 'This ticket may have been removed.',
            ),
          );
        }

        return Scaffold(
          appBar: KAppBar(
            title: item.subject,
            showBack: true,
            actions: [
              if (canUseAgentTools)
                PopupMenuButton<String>(
                  tooltip: 'Ticket Actions',
                  icon: const Icon(Iconsax.filter, size: 20),
                  onSelected: (value) => _handleTicketAction(value),
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'assign',
                      child: Text('Assign to me'),
                    ),
                    const PopupMenuDivider(),
                    for (final status in ticketStatusValues)
                      PopupMenuItem(
                        value: 'status:$status',
                        child: Text(ticketStatusLabel(status)),
                      ),
                  ],
                ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    _TicketDetailHeader(ticket: item),
                    if (canUseAgentTools &&
                        _showAiReply &&
                        item.aiSummary != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _AiReplyCard(
                        ticket: item,
                        onUse: _useAiReply,
                        onEdit: _useAiReply,
                        onDismiss: () => setState(() => _showAiReply = false),
                      ),
                    ],
                    if (canUseAgentTools) ...[
                      const SizedBox(height: AppSpacing.md),
                      _InternalModeSwitch(
                        value: _internalMode,
                        onChanged: (value) =>
                            setState(() => _internalMode = value),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    _TicketThread(
                      ticketId: widget.ticketId,
                      localMessages: _localMessages,
                      canSeeInternal: canUseAgentTools,
                    ),
                  ],
                ),
              ),
              _TicketComposer(
                controller: _replyController,
                isSending: _isSending,
                internalMode: _internalMode && canUseAgentTools,
                attachmentName: _attachmentName,
                onChanged: () => setState(() {}),
                onPickAttachment: _pickReplyAttachment,
                onClearAttachment: () => setState(() => _attachmentName = null),
                onSend: _sendReply,
              ),
            ],
          ),
        );
      },
      loading: () => const Scaffold(
        appBar: KAppBar(title: 'Ticket', showBack: true),
        body: _SupportLoadingList(),
      ),
      error: (_, _) => Scaffold(
        appBar: const KAppBar(title: 'Ticket', showBack: true),
        body: KErrorState(
          message: 'Ticket could not load',
          onRetry: () => ref.invalidate(supportTicketProvider(widget.ticketId)),
        ),
      ),
    );
  }

  Future<void> _handleTicketAction(String action) async {
    final repository = ref.read(supportRepositoryProvider);
    if (action == 'assign') {
      await repository.assignTicketToMe(widget.ticketId);
    } else if (action.startsWith('status:')) {
      await repository.updateTicketStatus(
        ticketId: widget.ticketId,
        status: action.substring('status:'.length),
      );
    }

    ref.invalidate(supportTicketProvider(widget.ticketId));
    ref.invalidate(supportTicketsProvider);
  }

  void _useAiReply() {
    final ticket = ref.read(supportTicketProvider(widget.ticketId)).value;
    final summary = ticket?.aiSummary ?? 'We are checking this now.';
    _replyController.text =
        'Thanks for the details. $summary I will update this ticket once the next check is complete.';
    setState(() {});
  }

  Future<void> _pickReplyAttachment() async {
    final result = await FilePicker.pickFiles(withData: false);
    if (result == null || result.files.isEmpty) return;
    setState(() => _attachmentName = result.files.single.name);
  }

  Future<void> _sendReply() async {
    final content = _replyController.text.trim();
    if ((content.isEmpty && _attachmentName == null) || _isSending) return;
    setState(() => _isSending = true);

    try {
      final message = await ref
          .read(supportRepositoryProvider)
          .sendTicketMessage(
            TicketMessageDraft(
              ticketId: widget.ticketId,
              content: content.isEmpty ? 'Attached file' : content,
              isInternal: _internalMode,
              attachmentName: _attachmentName,
            ),
          );
      _localMessages.add(message);
      _replyController.clear();
      _attachmentName = null;
      ref.invalidate(ticketMessagesProvider(widget.ticketId));
      ref.invalidate(supportTicketProvider(widget.ticketId));
      ref.invalidate(supportTicketsProvider);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Reply could not be sent')));
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      }
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }
}

class KnowledgeBaseScreen extends ConsumerStatefulWidget {
  const KnowledgeBaseScreen({super.key});

  @override
  ConsumerState<KnowledgeBaseScreen> createState() =>
      _KnowledgeBaseScreenState();
}

class _KnowledgeBaseScreenState extends ConsumerState<KnowledgeBaseScreen> {
  var _query = '';
  var _category = 'all';

  @override
  Widget build(BuildContext context) {
    final articles = ref.watch(knowledgeArticlesProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Knowledge Base', showBack: true),
      body: articles.when(
        data: (items) {
          final filtered = _filterArticles(items);
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              KSearchBar(
                hint: 'Search articles',
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: AppSpacing.md),
              _KnowledgeCategories(
                value: _category,
                onChanged: (value) => setState(() => _category = value),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Featured Articles', style: AppTypography.subtitle),
              const SizedBox(height: AppSpacing.sm),
              if (filtered.isEmpty)
                const KEmptyState(
                  icon: Iconsax.book,
                  title: 'No articles found',
                  subtitle: 'Try another search or category.',
                )
              else
                for (final article in filtered) ...[
                  _ArticleCard(article: article),
                  const SizedBox(height: AppSpacing.sm),
                ],
            ],
          );
        },
        loading: () => const _SupportLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Knowledge base could not load',
          onRetry: () => ref.invalidate(knowledgeArticlesProvider),
        ),
      ),
    );
  }

  List<KnowledgeArticle> _filterArticles(List<KnowledgeArticle> articles) {
    final normalizedQuery = _query.trim().toLowerCase();
    return articles.where((article) {
      final categoryMatches =
          _category == 'all' || article.category == _category;
      final queryMatches =
          normalizedQuery.isEmpty ||
          article.title.toLowerCase().contains(normalizedQuery) ||
          article.content.toLowerCase().contains(normalizedQuery) ||
          article.tags.any(
            (tag) => tag.toLowerCase().contains(normalizedQuery),
          );
      return categoryMatches && queryMatches;
    }).toList();
  }
}

class ArticleDetailScreen extends ConsumerWidget {
  const ArticleDetailScreen({super.key, required this.articleId});

  final String articleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final article = ref.watch(knowledgeArticleProvider(articleId));
    final articles = ref.watch(knowledgeArticlesProvider).value ?? const [];

    return article.when(
      data: (item) {
        if (item == null) {
          return const Scaffold(
            appBar: KAppBar(title: 'Article', showBack: true),
            body: KEmptyState(
              icon: Iconsax.book,
              title: 'Article not found',
              subtitle: 'This article may have been removed.',
            ),
          );
        }

        final related = articles
            .where(
              (article) =>
                  article.id != item.id && article.category == item.category,
            )
            .take(3)
            .toList();

        return Scaffold(
          appBar: const KAppBar(title: 'Article', showBack: true),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              KBadge(
                label: ticketCategoryLabel(item.category),
                type: KBadgeType.info,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(item.title, style: AppTypography.title),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${item.viewCount} views • Updated ${DateFormat('MMM d').format(item.updatedAt)}',
                style: AppTypography.caption,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(item.content, style: AppTypography.body),
              if (item.tags.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final tag in item.tags)
                      KBadge(label: tag, type: KBadgeType.draft),
                  ],
                ),
              ],
              if (related.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                Text('Related Articles', style: AppTypography.subtitle),
                const SizedBox(height: AppSpacing.sm),
                for (final relatedArticle in related) ...[
                  _ArticleCard(article: relatedArticle),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ],
          ),
        );
      },
      loading: () => const Scaffold(
        appBar: KAppBar(title: 'Article', showBack: true),
        body: _SupportLoadingList(),
      ),
      error: (_, _) => Scaffold(
        appBar: const KAppBar(title: 'Article', showBack: true),
        body: KErrorState(
          message: 'Article could not load',
          onRetry: () => ref.invalidate(knowledgeArticleProvider(articleId)),
        ),
      ),
    );
  }
}

class _SupportSummary extends StatelessWidget {
  const _SupportSummary({required this.tickets});

  final List<SupportTicket> tickets;

  @override
  Widget build(BuildContext context) {
    final open = tickets.where((ticket) => !ticket.isResolved).length;
    final urgent = tickets.where((ticket) => ticket.isUrgent).length;
    final overdue = tickets.where((ticket) => ticket.isOverdue).length;

    return Row(
      children: [
        Expanded(
          child: _SummaryTile(
            label: 'Open',
            value: '$open',
            icon: Iconsax.message_question,
            color: AppColors.primaryBlue,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SummaryTile(
            label: 'Urgent',
            value: '$urgent',
            icon: Iconsax.timer,
            color: AppColors.errorRed,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SummaryTile(
            label: 'SLA Risk',
            value: '$overdue',
            icon: Iconsax.clock,
            color: AppColors.warningAmber,
          ),
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.borderGray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: AppTypography.subtitle.copyWith(color: color)),
          Text(label, style: AppTypography.micro),
        ],
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket});

  final SupportTicket ticket;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/support/${ticket.id}'),
      accentColor: ticketPriorityColor(ticket.priority),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: ticketPriorityColor(ticket.priority),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  ticket.subject,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.subtitle,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              KBadge(
                label: ticketStatusLabel(ticket.status),
                type: ticket.statusBadge,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${ticket.displayClient} • ${ticket.displayProject}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              KBadge(
                label: ticketPriorityLabel(ticket.priority),
                type: ticket.priorityBadge,
              ),
              const SizedBox(width: AppSpacing.xs),
              KBadge(
                label: ticketCategoryLabel(ticket.category),
                type: KBadgeType.draft,
              ),
              const Spacer(),
              KAvatar(
                initials: _initials(ticket.displayAgent),
                size: KAvatarSize.small,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(_relativeTime(ticket.updatedAt), style: AppTypography.micro),
            ],
          ),
        ],
      ),
    );
  }
}

class _TicketDetailHeader extends StatelessWidget {
  const _TicketDetailHeader({required this.ticket});

  final SupportTicket ticket;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: ticketPriorityColor(ticket.priority),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(ticket.subject, style: AppTypography.title)),
              const SizedBox(width: AppSpacing.sm),
              KBadge(
                label: ticketStatusLabel(ticket.status),
                type: ticket.statusBadge,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(ticket.description, style: AppTypography.body),
          if (ticket.attachmentName != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _AttachmentChip(name: ticket.attachmentName!, onClear: null),
          ],
          const Divider(height: AppSpacing.xl),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              KBadge(
                label: ticketCategoryLabel(ticket.category),
                type: KBadgeType.info,
              ),
              KBadge(
                label: ticketPriorityLabel(ticket.priority),
                type: ticket.priorityBadge,
              ),
              KBadge(
                label: 'Created ${_relativeTime(ticket.createdAt)}',
                type: KBadgeType.draft,
              ),
              if (ticket.slaDeadline != null)
                KBadge(
                  label: ticket.isOverdue
                      ? 'SLA overdue'
                      : 'SLA ${DateFormat('MMM d, h:mm a').format(ticket.slaDeadline!)}',
                  type: ticket.isOverdue
                      ? KBadgeType.error
                      : KBadgeType.warning,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AiReplyCard extends StatelessWidget {
  const _AiReplyCard({
    required this.ticket,
    required this.onUse,
    required this.onEdit,
    required this.onDismiss,
  });

  final SupportTicket ticket;
  final VoidCallback onUse;
  final VoidCallback onEdit;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.infoPurple,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Iconsax.note, size: 18, color: AppColors.infoPurple),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'AI Suggested Reply',
                  style: AppTypography.subtitle.copyWith(
                    color: AppColors.aiText,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss',
                icon: const Icon(Iconsax.close_circle, size: 18),
                color: AppColors.mediumGray,
                onPressed: onDismiss,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(ticket.aiSummary ?? '', style: AppTypography.body),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: KButton(
                  label: 'Use Reply',
                  icon: Iconsax.tick_circle,
                  isFullWidth: false,
                  onTap: onUse,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              KButton(
                label: 'Edit',
                icon: Iconsax.edit,
                type: KButtonType.ghost,
                isFullWidth: false,
                onTap: onEdit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InternalModeSwitch extends StatelessWidget {
  const _InternalModeSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: value,
        activeThumbColor: AppColors.primaryBlue,
        title: Text('Internal Notes', style: AppTypography.subtitle),
        subtitle: Text(
          value
              ? 'Replies are private to the team.'
              : 'Replies are visible to client.',
          style: AppTypography.caption,
        ),
        onChanged: onChanged,
      ),
    );
  }
}

class _TicketThread extends ConsumerWidget {
  const _TicketThread({
    required this.ticketId,
    required this.localMessages,
    required this.canSeeInternal,
  });

  final String ticketId;
  final List<TicketMessage> localMessages;
  final bool canSeeInternal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(ticketMessagesProvider(ticketId));

    return messages.when(
      data: (items) {
        final visible = _mergeMessages(
          items,
          localMessages,
        ).where((message) => canSeeInternal || !message.isInternal).toList();

        if (visible.isEmpty) {
          return const KEmptyState(
            icon: Iconsax.message_question,
            title: 'No replies yet',
            subtitle: 'Send the first reply on this ticket.',
          );
        }

        return Column(
          children: [
            for (final message in visible) ...[
              _TicketMessageBubble(message: message),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        );
      },
      loading: () => const _SupportLoadingList(),
      error: (_, _) => KErrorState(
        message: 'Ticket replies could not load',
        onRetry: () => ref.invalidate(ticketMessagesProvider(ticketId)),
      ),
    );
  }

  List<TicketMessage> _mergeMessages(
    List<TicketMessage> remote,
    List<TicketMessage> local,
  ) {
    final ids = remote.map((message) => message.id).toSet();
    return [
      ...remote,
      for (final message in local)
        if (!ids.contains(message.id)) message,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }
}

class _TicketMessageBubble extends StatelessWidget {
  const _TicketMessageBubble({required this.message});

  final TicketMessage message;

  @override
  Widget build(BuildContext context) {
    final isMine = message.isMine;
    final background = message.isInternal
        ? AppColors.aiBackground
        : isMine
        ? AppColors.primaryBlue
        : AppColors.white;
    final textColor = message.isInternal
        ? AppColors.aiText
        : isMine
        ? AppColors.white
        : AppColors.darkNavy;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.82),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                border: Border.all(
                  color: message.isInternal
                      ? AppColors.infoPurple
                      : isMine
                      ? AppColors.primaryBlue
                      : AppColors.borderGray,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            message.displayAuthor,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.micro.copyWith(
                              color: textColor.withValues(alpha: 0.8),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (message.isInternal) ...[
                          const SizedBox(width: AppSpacing.xs),
                          const KBadge(label: 'Internal', type: KBadgeType.ai),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      message.content,
                      style: AppTypography.body.copyWith(color: textColor),
                    ),
                    if (message.attachmentName != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Iconsax.paperclip_2, size: 15, color: textColor),
                          const SizedBox(width: AppSpacing.xxs),
                          Flexible(
                            child: Text(
                              message.attachmentName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.micro.copyWith(
                                color: textColor.withValues(alpha: 0.85),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        DateFormat.jm().format(message.createdAt),
                        style: AppTypography.micro.copyWith(
                          color: textColor.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TicketComposer extends StatelessWidget {
  const _TicketComposer({
    required this.controller,
    required this.isSending,
    required this.internalMode,
    required this.attachmentName,
    required this.onChanged,
    required this.onPickAttachment,
    required this.onClearAttachment,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isSending;
  final bool internalMode;
  final String? attachmentName;
  final VoidCallback onChanged;
  final VoidCallback onPickAttachment;
  final VoidCallback onClearAttachment;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final canSend =
        (controller.text.trim().isNotEmpty || attachmentName != null) &&
        !isSending;

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.borderGray)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (internalMode) ...[
                Row(
                  children: [
                    const Icon(
                      Iconsax.note,
                      size: 16,
                      color: AppColors.infoPurple,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Internal note mode',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.aiText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              if (attachmentName != null) ...[
                _AttachmentChip(
                  name: attachmentName!,
                  onClear: onClearAttachment,
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _ComposerIconButton(
                    tooltip: 'Attach File',
                    icon: Iconsax.paperclip_2,
                    onTap: isSending ? null : onPickAttachment,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      minLines: 1,
                      maxLines: 4,
                      onChanged: (_) => onChanged(),
                      style: AppTypography.body,
                      decoration: const InputDecoration(
                        hintText: 'Write a reply',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.sm,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  _ComposerIconButton(
                    tooltip: 'Send Reply',
                    icon: Iconsax.send_2,
                    color: canSend
                        ? AppColors.primaryBlue
                        : AppColors.mediumGray,
                    onTap: canSend ? onSend : null,
                    isLoading: isSending,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComposerIconButton extends StatelessWidget {
  const _ComposerIconButton({
    required this.tooltip,
    required this.icon,
    this.onTap,
    this.color,
    this.isLoading = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 42,
      child: IconButton(
        tooltip: tooltip,
        onPressed: isLoading ? null : onTap,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.lightGray,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
          ),
        ),
        icon: isLoading
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, size: 19, color: color ?? AppColors.mediumGray),
      ),
    );
  }
}

class _AttachmentPicker extends StatelessWidget {
  const _AttachmentPicker({
    required this.attachmentName,
    required this.onPick,
    required this.onClear,
  });

  final String? attachmentName;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: attachmentName == null
          ? Row(
              children: [
                const Icon(
                  Iconsax.paperclip_2,
                  size: 20,
                  color: AppColors.mediumGray,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text('Attachment', style: AppTypography.body)),
                KButton(
                  label: 'Pick File',
                  type: KButtonType.ghost,
                  isFullWidth: false,
                  onTap: onPick,
                ),
              ],
            )
          : _AttachmentChip(name: attachmentName!, onClear: onClear),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({required this.name, required this.onClear});

  final String name;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.lightGray,
        borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Iconsax.paperclip_2,
            size: 15,
            color: AppColors.mediumGray,
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption,
            ),
          ),
          if (onClear != null) ...[
            const SizedBox(width: AppSpacing.xs),
            InkWell(
              onTap: onClear,
              child: const Icon(
                Iconsax.close_circle,
                size: 16,
                color: AppColors.mediumGray,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategorySelector extends StatelessWidget {
  const _CategorySelector({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final category in ticketCategoryValues)
          _CategoryCard(
            category: category,
            isSelected: value == category,
            onTap: () => onChanged(category),
          ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.isSelected,
    required this.onTap,
  });

  final String category;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      child: Container(
        width: 152,
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.lightBlue : AppColors.white,
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          border: Border.all(
            color: isSelected ? AppColors.primaryBlue : AppColors.borderGray,
          ),
        ),
        child: Row(
          children: [
            Icon(
              _categoryIcon(category),
              size: 18,
              color: isSelected ? AppColors.primaryBlue : AppColors.mediumGray,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                ticketCategoryLabel(category),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  color: isSelected
                      ? AppColors.primaryDark
                      : AppColors.darkNavy,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrioritySelector extends StatelessWidget {
  const _PrioritySelector({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final priority in ticketPriorityValues)
          ChoiceChip(
            selected: value == priority,
            label: Text(ticketPriorityLabel(priority)),
            onSelected: (_) => onChanged(priority),
          ),
      ],
    );
  }
}

class _TicketFilter extends StatelessWidget {
  const _TicketFilter({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in ticketFilterOptions.entries) ...[
            ChoiceChip(
              selected: value == entry.key,
              label: Text(entry.value),
              onSelected: (_) => onChanged(entry.key),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _ProjectDropdown extends StatelessWidget {
  const _ProjectDropdown({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String? value;
  final List<SupportProjectOption> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Related Project', style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          initialValue: value,
          hint: const Text('Optional'),
          items: [
            const DropdownMenuItem(value: '', child: Text('No project')),
            for (final option in options)
              DropdownMenuItem(value: option.id, child: Text(option.name)),
          ],
          onChanged: (value) => onChanged(value == '' ? null : value),
        ),
      ],
    );
  }
}

class _KnowledgeCategories extends StatelessWidget {
  const _KnowledgeCategories({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final categories = ['all', ...knowledgeCategories];
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final category in categories)
          ChoiceChip(
            selected: value == category,
            label: Text(
              category == 'all' ? 'All' : ticketCategoryLabel(category),
            ),
            onSelected: (_) => onChanged(category),
          ),
      ],
    );
  }
}

class _ArticleCard extends StatelessWidget {
  const _ArticleCard({required this.article});

  final KnowledgeArticle article;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/support/knowledge/articles/${article.id}'),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
            ),
            child: const Icon(Iconsax.book, color: AppColors.primaryBlue),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  article.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.subtitle,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  ticketCategoryLabel(article.category),
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const Icon(
            Iconsax.arrow_right_3,
            size: 18,
            color: AppColors.mediumGray,
          ),
        ],
      ),
    );
  }
}

class _SupportLoadingList extends StatelessWidget {
  const _SupportLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemBuilder: (_, _) => KShimmer.messageCard(),
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemCount: 5,
    );
  }
}

IconData _categoryIcon(String category) {
  return switch (category) {
    'technical' => Iconsax.setting_2,
    'billing' => Iconsax.receipt_2,
    'feature_request' => Iconsax.note,
    'project_issue' => Iconsax.task_square,
    'getting_started' => Iconsax.book,
    _ => Iconsax.message_question,
  };
}

String _relativeTime(DateTime value) {
  final diff = DateTime.now().difference(value);
  if (diff.inMinutes < 1) return 'now';
  if (diff.inHours < 1) return '${diff.inMinutes}m';
  if (diff.inDays < 1) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  return DateFormat('MMM d').format(value);
}

String _initials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.isEmpty || words.first.isEmpty) return 'SP';
  if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
  return '${words.first[0]}${words.last[0]}'.toUpperCase();
}
