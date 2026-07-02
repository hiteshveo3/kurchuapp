import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/router/route_guards.dart';
import '../../../../core/services/file_service.dart';
import '../../../../core/services/storage_service.dart';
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
import '../../domain/message_models.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../providers/messages_providers.dart';

class MessagesInboxScreen extends ConsumerStatefulWidget {
  const MessagesInboxScreen({super.key});

  @override
  ConsumerState<MessagesInboxScreen> createState() =>
      _MessagesInboxScreenState();
}

class _MessagesInboxScreenState extends ConsumerState<MessagesInboxScreen> {
  var _query = '';
  var _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final conversations = ref.watch(conversationsProvider);
    final role = ref.watch(authControllerProvider).state.user?.role;
    final canUseTeamChat = role?.isInternal == true;

    return Scaffold(
      appBar: KAppBar(
        title: 'Messages',
        actions: [
          IconButton(
            tooltip: 'New Conversation',
            icon: const Icon(Iconsax.message_add, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/messages/new'),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(Iconsax.more, size: 20),
            onSelected: (value) {
              if (value == 'team') _openTeamChat();
              if (value == 'refresh') ref.invalidate(conversationsProvider);
            },
            itemBuilder: (context) => [
              if (canUseTeamChat)
                const PopupMenuItem(value: 'team', child: Text('Team chat')),
              const PopupMenuItem(value: 'refresh', child: Text('Refresh')),
            ],
          ),
        ],
      ),
      body: conversations.when(
        data: (items) {
          final filtered = _filterConversations(items);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(conversationsProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KSearchBar(
                  hint: 'Search conversations',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: AppSpacing.sm),
                _ConversationFilter(
                  value: _filter,
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  KEmptyState(
                    icon: Iconsax.messages,
                    title: 'No conversations found',
                    subtitle: 'Start a customer or team conversation.',
                    actionLabel: 'New Conversation',
                    onAction: () => context.push('/messages/new'),
                  )
                else
                  for (final conversation in filtered) ...[
                    _ConversationCard(conversation: conversation),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _MessagesLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Messages could not load',
          onRetry: () => ref.invalidate(conversationsProvider),
        ),
      ),
    );
  }

  List<KConversation> _filterConversations(List<KConversation> conversations) {
    final normalizedQuery = _query.trim().toLowerCase();
    return conversations.where((conversation) {
      final filterMatches = switch (_filter) {
        'client' => conversation.type == 'client',
        'team' => conversation.isTeam || conversation.type == 'project',
        'unread' => conversation.isUnread,
        _ => true,
      };
      final queryMatches =
          normalizedQuery.isEmpty ||
          conversation.title.toLowerCase().contains(normalizedQuery) ||
          conversation.preview.toLowerCase().contains(normalizedQuery);
      return filterMatches && queryMatches;
    }).toList();
  }

  Future<void> _openTeamChat() async {
    final current = ref
        .read(conversationsProvider)
        .maybeWhen(
          data: (items) => items,
          orElse: () => const <KConversation>[],
        );
    final existing = current.where((item) => item.isTeam).firstOrNull;
    if (existing != null) {
      if (!mounted) return;
      context.push('/messages/team/${existing.id}');
      return;
    }

    try {
      final conversation = await ref
          .read(messagesRepositoryProvider)
          .createConversation(
            const ConversationDraft(name: 'Team General', type: 'team'),
          );
      ref.invalidate(conversationsProvider);
      if (!mounted) return;
      context.push('/messages/team/${conversation.id}');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Team chat could not be opened')),
      );
    }
  }
}

class NewConversationScreen extends ConsumerStatefulWidget {
  const NewConversationScreen({super.key});

  @override
  ConsumerState<NewConversationScreen> createState() =>
      _NewConversationScreenState();
}

class _NewConversationScreenState extends ConsumerState<NewConversationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _messageController = TextEditingController();
  var _type = 'client';
  var _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authControllerProvider).state.user?.role;
    final isClient = role == UserRole.client;

    return Scaffold(
      appBar: const KAppBar(title: 'New Conversation', showBack: true),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (!isClient) ...[
              _KDropdown(
                label: 'Conversation Type',
                value: _type,
                values: conversationTypeValues,
                labelFor: conversationTypeLabel,
                onChanged: (value) => setState(() => _type = value),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            KTextField(
              label: isClient ? 'Subject' : 'Name',
              hint: isClient
                  ? 'How can Kurchu help?'
                  : _type == 'team'
                  ? 'Team General'
                  : 'Customer or project name',
              controller: _nameController,
              leadingIcon: Iconsax.message,
              validator: (value) =>
                  Validators.required(value, label: 'Conversation name'),
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'First Message',
              hint: 'Write the opening message',
              controller: _messageController,
              leadingIcon: Iconsax.sms,
              maxLines: 4,
            ),
            const SizedBox(height: AppSpacing.xl),
            KButton(
              label: 'Start Chat',
              icon: Iconsax.send_2,
              isLoading: _isSaving,
              onTap: _isSaving ? null : _createConversation,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createConversation() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    try {
      final conversation = await ref
          .read(messagesRepositoryProvider)
          .createConversation(
            ConversationDraft(
              name: _nameController.text,
              type: _type,
              firstMessage: _messageController.text,
            ),
          );

      ref.invalidate(conversationsProvider);
      if (!mounted) return;
      final route = conversation.isTeam
          ? '/messages/team/${conversation.id}'
          : '/messages/${conversation.id}';
      context.go(route);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Conversation could not be started')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversationId,
    this.isTeamChannel = false,
  });

  final String conversationId;
  final bool isTeamChannel;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final _recorder = AudioRecorder();
  final List<KMessage> _localMessages = [];
  var _isSending = false;
  var _isRecording = false;
  var _recordingElapsed = Duration.zero;
  DateTime? _recordingStartedAt;
  String? _recordingPath;
  Timer? _recordingTimer;

  @override
  void dispose() {
    _recordingTimer?.cancel();
    unawaited(_recorder.dispose());
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final conversationAsync = ref.watch(
      conversationProvider(widget.conversationId),
    );

    return conversationAsync.when(
      data: (conversation) {
        if (conversation == null) {
          return Scaffold(
            appBar: const KAppBar(title: 'Chat', showBack: true),
            body: KEmptyState(
              icon: Iconsax.message,
              title: 'Conversation not found',
              subtitle: 'This conversation is no longer available.',
              actionLabel: 'Messages',
              onAction: () => context.go('/messages'),
            ),
          );
        }
        return Scaffold(
          appBar: KAppBar(
            title: conversation.title,
            showBack: true,
            actions: [
              PopupMenuButton<String>(
                tooltip: 'More',
                icon: const Icon(Iconsax.more, size: 20),
                onSelected: (value) {
                  if (value == 'refresh') {
                    ref.invalidate(conversationProvider(widget.conversationId));
                    ref.invalidate(
                      conversationMessagesProvider(widget.conversationId),
                    );
                  }
                  if (value == 'details') _showChatDetails(conversation);
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'details', child: Text('Chat details')),
                  PopupMenuItem(value: 'refresh', child: Text('Refresh')),
                ],
              ),
            ],
          ),
          body: Column(
            children: [
              _ThreadHeader(conversation: conversation),
              Expanded(child: _threadBody(conversation: conversation)),
              _Composer(
                controller: _messageController,
                isSending: _isSending,
                isRecording: _isRecording,
                recordingElapsed: _recordingElapsed,
                onChanged: () => setState(() {}),
                onAttach: _attachFile,
                onVoiceTap: _toggleVoiceNote,
                onSend: _sendText,
              ),
            ],
          ),
        );
      },
      loading: () => const Scaffold(
        appBar: KAppBar(title: 'Chat', showBack: true),
        body: _MessagesLoadingList(),
      ),
      error: (_, _) => Scaffold(
        appBar: const KAppBar(title: 'Chat', showBack: true),
        body: KErrorState(
          message: 'Chat could not load',
          onRetry: () =>
              ref.invalidate(conversationProvider(widget.conversationId)),
        ),
      ),
    );
  }

  Widget _threadBody({required KConversation conversation}) {
    final messages = ref.watch(
      conversationMessagesProvider(widget.conversationId),
    );

    return messages.when(
      data: (items) {
        final allMessages = _mergeMessages(items, _localMessages);
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

        if (allMessages.isEmpty) {
          return const KEmptyState(
            icon: Iconsax.message,
            title: 'No messages yet',
            subtitle: 'Send the first update to begin the thread.',
          );
        }

        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          itemCount: allMessages.length,
          itemBuilder: (context, index) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == allMessages.length - 1 ? 0 : AppSpacing.sm,
              ),
              child: _MessageBubble(
                message: allMessages[index],
                showAuthor:
                    conversation.isTeam || conversation.type == 'project',
              ),
            );
          },
        );
      },
      loading: () => const _MessagesLoadingList(),
      error: (_, _) => KErrorState(
        message: 'Thread could not load',
        onRetry: () =>
            ref.invalidate(conversationMessagesProvider(widget.conversationId)),
      ),
    );
  }

  List<KMessage> _mergeMessages(List<KMessage> remote, List<KMessage> local) {
    final ids = remote.map((message) => message.id).toSet();
    return [
      ...remote,
      for (final message in local)
        if (!ids.contains(message.id)) message,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<void> _sendText() async {
    final content = _messageController.text.trim();
    if (content.isEmpty || _isSending) return;

    _messageController.clear();
    setState(() => _isSending = true);
    await _sendDraft(() {
      return ref
          .read(messagesRepositoryProvider)
          .sendText(conversationId: widget.conversationId, content: content);
    });
  }

  Future<void> _attachFile() async {
    if (_isSending) return;

    final result = await FilePicker.pickFiles(withData: false);
    if (result == null || result.files.isEmpty) return;

    final file = result.files.single;
    if (file.path == null) {
      _showSnack('This file could not be opened from the picker.');
      return;
    }
    if (file.size > FileService.maxUploadBytes) {
      _showSnack('File is larger than the 50 MB upload limit.');
      return;
    }

    setState(() => _isSending = true);
    try {
      final bytes = await File(file.path!).readAsBytes();
      final upload = await StorageService.uploadChatAttachment(
        conversationId: widget.conversationId,
        fileName: file.name,
        bytes: bytes,
      );
      await _sendDraft(() {
        return ref
            .read(messagesRepositoryProvider)
            .sendAttachment(
              conversationId: widget.conversationId,
              fileName: file.name,
              fileSize: file.size,
              fileUrl: upload.path,
            );
      });
    } catch (_) {
      if (!mounted) return;
      _showSnack('File could not be uploaded');
      setState(() => _isSending = false);
    }
  }

  Future<void> _toggleVoiceNote() async {
    if (_isSending) return;

    if (!_isRecording) {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        _showSnack('Microphone permission is required for voice notes.');
        return;
      }
      final path =
          '${Directory.systemTemp.path}${Platform.pathSeparator}kurchu_voice_${DateTime.now().microsecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
          numChannels: 1,
          noiseSuppress: true,
        ),
        path: path,
      );
      setState(() {
        _isRecording = true;
        _recordingPath = path;
        _recordingElapsed = Duration.zero;
        _recordingStartedAt = DateTime.now();
      });
      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || !_isRecording) return;
        final startedAt = _recordingStartedAt ?? DateTime.now();
        final elapsed = DateTime.now().difference(startedAt);
        setState(() => _recordingElapsed = elapsed);
        if (elapsed.inSeconds >= FileService.maxVoiceNoteSeconds) {
          unawaited(_toggleVoiceNote());
        }
      });
      return;
    }

    final startedAt = _recordingStartedAt ?? DateTime.now();
    final elapsed = DateTime.now().difference(startedAt).inSeconds;
    final duration = elapsed.clamp(1, FileService.maxVoiceNoteSeconds).toInt();
    final stoppedPath = await _recorder.stop();
    _recordingTimer?.cancel();
    final path = stoppedPath ?? _recordingPath;

    setState(() {
      _isRecording = false;
      _recordingStartedAt = null;
      _recordingPath = null;
      _recordingElapsed = Duration.zero;
      _isSending = true;
    });

    if (path == null) {
      _showSnack('Voice note could not be saved.');
      if (mounted) setState(() => _isSending = false);
      return;
    }

    try {
      final source = File(path);
      final upload = await StorageService.uploadVoiceNote(
        conversationId: widget.conversationId,
        bytes: await source.readAsBytes(),
      );
      await _sendDraft(() {
        return ref
            .read(messagesRepositoryProvider)
            .sendVoiceNote(
              conversationId: widget.conversationId,
              durationSeconds: duration,
              fileUrl: upload.path,
            );
      });
      unawaited(source.delete().then<void>((_) {}).catchError((_) {}));
    } catch (_) {
      if (!mounted) return;
      _showSnack('Voice note could not be uploaded');
      setState(() => _isSending = false);
    }
  }

  Future<void> _sendDraft(Future<KMessage> Function() send) async {
    try {
      final message = await send();
      _localMessages.add(message);
      ref.invalidate(conversationsProvider);
      ref.invalidate(conversationProvider(widget.conversationId));
      ref.invalidate(conversationMessagesProvider(widget.conversationId));
    } catch (_) {
      if (!mounted) return;
      _showSnack('Message could not be sent');
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
        _scrollToBottom();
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

  void _showChatDetails(KConversation conversation) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final lastSeen = conversation.lastMessageAt ?? conversation.createdAt;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    KAvatar(
                      initials: conversation.initials,
                      imageUrl: conversation.avatarUrl,
                      size: KAvatarSize.large,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(conversation.title, style: AppTypography.title),
                          Text(
                            conversationTypeLabel(conversation.type),
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                _DetailLine(
                  icon: Iconsax.profile_2user,
                  label: 'Members',
                  value: '${conversation.memberCount}',
                ),
                _DetailLine(
                  icon: Iconsax.clock,
                  label: 'Last activity',
                  value: DateFormat('MMM d, h:mm a').format(lastSeen),
                ),
                _DetailLine(
                  icon: Iconsax.message,
                  label: 'Latest',
                  value: conversation.preview,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class InternalChatScreen extends StatelessWidget {
  const InternalChatScreen({super.key, required this.channelId});

  final String channelId;

  @override
  Widget build(BuildContext context) {
    return ChatScreen(conversationId: channelId, isTeamChannel: true);
  }
}

class _ConversationCard extends StatelessWidget {
  const _ConversationCard({required this.conversation});

  final KConversation conversation;

  @override
  Widget build(BuildContext context) {
    final route = conversation.isTeam
        ? '/messages/team/${conversation.id}'
        : '/messages/${conversation.id}';

    return KCard(
      onTap: () => context.push(route),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KAvatar(
            initials: conversation.initials,
            imageUrl: conversation.avatarUrl,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        conversation.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.subtitle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    KBadge(
                      label: conversationTypeLabel(conversation.type),
                      type: conversation.typeBadge,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  conversation.preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(
                    color: AppColors.mediumGray,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    const Icon(
                      Iconsax.profile_2user,
                      size: 14,
                      color: AppColors.mediumGray,
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Text(
                      '${conversation.memberCount} members',
                      style: AppTypography.micro,
                    ),
                    const Spacer(),
                    Text(
                      _formatConversationTime(conversation),
                      style: AppTypography.micro,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            children: [
              if (conversation.unreadCount > 0)
                _UnreadCount(count: conversation.unreadCount)
              else
                const Icon(
                  Iconsax.arrow_right_3,
                  size: 18,
                  color: AppColors.mediumGray,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThreadHeader extends StatelessWidget {
  const _ThreadHeader({required this.conversation});

  final KConversation conversation;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.borderGray)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            KAvatar(
              initials: conversation.initials,
              imageUrl: conversation.avatarUrl,
              size: KAvatarSize.small,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    conversation.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    '${conversation.memberCount} members',
                    style: AppTypography.micro,
                  ),
                ],
              ),
            ),
            KBadge(
              label: conversationTypeLabel(conversation.type),
              type: conversation.typeBadge,
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTypography.caption),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.showAuthor});

  final KMessage message;
  final bool showAuthor;

  @override
  Widget build(BuildContext context) {
    final isMine = message.isMine;
    final bubbleColor = isMine ? AppColors.primaryBlue : AppColors.white;
    final textColor = isMine ? AppColors.white : AppColors.darkNavy;
    final captionColor = isMine
        ? AppColors.white.withValues(alpha: 0.78)
        : AppColors.mediumGray;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.78),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(AppSpacing.cardRadius),
                  topRight: const Radius.circular(AppSpacing.cardRadius),
                  bottomLeft: Radius.circular(
                    isMine ? AppSpacing.cardRadius : AppSpacing.xxs,
                  ),
                  bottomRight: Radius.circular(
                    isMine ? AppSpacing.xxs : AppSpacing.cardRadius,
                  ),
                ),
                border: isMine ? null : Border.all(color: AppColors.borderGray),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isMine && showAuthor) ...[
                      Text(
                        message.authorLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.micro.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                    ],
                    _MessageContent(message: message, color: textColor),
                    const SizedBox(height: AppSpacing.xs),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        DateFormat.jm().format(message.createdAt),
                        style: AppTypography.micro.copyWith(
                          color: captionColor,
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

class _MessageContent extends StatelessWidget {
  const _MessageContent({required this.message, required this.color});

  final KMessage message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (message.isVoiceNote) {
      return _VoiceNoteContent(message: message, color: color);
    }

    if (message.isAttachment) {
      return _AttachmentContent(message: message, color: color);
    }

    return Text(
      message.content,
      style: AppTypography.body.copyWith(color: color),
    );
  }
}

class _VoiceNoteContent extends StatefulWidget {
  const _VoiceNoteContent({required this.message, required this.color});

  final KMessage message;
  final Color color;

  @override
  State<_VoiceNoteContent> createState() => _VoiceNoteContentState();
}

class _VoiceNoteContentState extends State<_VoiceNoteContent> {
  final _player = AudioPlayer();
  StreamSubscription<PlayerState>? _playerSub;
  var _isBusy = false;
  var _isPlaying = false;
  String? _loadedUrl;

  @override
  void initState() {
    super.initState();
    _playerSub = _player.playerStateStream.listen((state) {
      if (!mounted) return;
      setState(() {
        _isPlaying = state.playing;
        _isBusy =
            state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering;
      });
      if (state.processingState == ProcessingState.completed) {
        unawaited(_player.seek(Duration.zero));
        unawaited(_player.pause());
      }
    });
  }

  @override
  void dispose() {
    unawaited(_playerSub?.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: _togglePlayback,
      borderRadius: BorderRadius.circular(999),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isBusy)
            SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: widget.color,
              ),
            )
          else
            Icon(
              _isPlaying ? Iconsax.pause_circle : Iconsax.play_circle,
              color: widget.color,
              size: 22,
            ),
          const SizedBox(width: AppSpacing.xs),
          _WaveBars(color: widget.color),
          const SizedBox(width: AppSpacing.xs),
          Text(
            widget.message.durationLabel ?? '0:00',
            style: AppTypography.body.copyWith(color: widget.color),
          ),
        ],
      ),
    );
  }

  Future<void> _togglePlayback() async {
    final url = widget.message.fileUrl;
    if (url == null || url.isEmpty) {
      _showLocalSnack('Voice file is not available yet.');
      return;
    }

    try {
      if (_isPlaying) {
        await _player.pause();
        return;
      }
      if (_loadedUrl != url) {
        setState(() => _isBusy = true);
        await _player.setUrl(url);
        _loadedUrl = url;
      }
      await _player.play();
    } catch (_) {
      _showLocalSnack('Voice note could not be played.');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showLocalSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _AttachmentContent extends StatelessWidget {
  const _AttachmentContent({required this.message, required this.color});

  final KMessage message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _openAttachment(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Iconsax.document_text, color: color, size: 20),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.fileName ?? message.content,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(color: color),
                ),
                if (message.fileSize != null)
                  Text(
                    _formatFileSize(message.fileSize!),
                    style: AppTypography.micro.copyWith(
                      color: color.withValues(alpha: 0.78),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAttachment(BuildContext context) async {
    final url = message.fileUrl;
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File is not available yet.')),
      );
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('File link is invalid.')));
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File could not be opened.')),
      );
    }
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.isSending,
    required this.isRecording,
    required this.recordingElapsed,
    required this.onChanged,
    required this.onAttach,
    required this.onVoiceTap,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isSending;
  final bool isRecording;
  final Duration recordingElapsed;
  final VoidCallback onChanged;
  final VoidCallback onAttach;
  final VoidCallback onVoiceTap;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final canSend = controller.text.trim().isNotEmpty && !isSending;

    return Container(
      decoration: const BoxDecoration(color: AppColors.white),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isRecording) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.errorBackground,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.controlRadius,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Iconsax.microphone_2,
                        size: 16,
                        color: AppColors.errorRed,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'Recording voice note',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.errorText,
                          ),
                        ),
                      ),
                      Text(
                        '${_formatDuration(recordingElapsed)} - Tap stop',
                        style: AppTypography.micro.copyWith(
                          color: AppColors.errorText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.borderGray),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkNavy.withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    AppSpacing.xs,
                    AppSpacing.xs,
                    AppSpacing.xs,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: controller,
                        minLines: 1,
                        maxLines: 4,
                        onChanged: (_) => onChanged(),
                        style: AppTypography.body,
                        decoration: const InputDecoration(
                          hintText: 'Write a message',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: AppSpacing.xs,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          _ComposerIconButton(
                            tooltip: 'Attach File',
                            icon: Iconsax.paperclip_2,
                            onTap: isSending ? null : onAttach,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          _ComposerIconButton(
                            tooltip: 'Camera',
                            icon: Iconsax.camera,
                            onTap: isSending ? null : onAttach,
                          ),
                          const Spacer(),
                          _ComposerIconButton(
                            tooltip: isRecording
                                ? 'Stop Recording'
                                : 'Voice Note',
                            icon: isRecording
                                ? Iconsax.stop_circle
                                : Iconsax.microphone_2,
                            color: isRecording ? AppColors.errorRed : null,
                            onTap: isSending ? null : onVoiceTap,
                            isPrimary: !canSend,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          _ComposerIconButton(
                            tooltip: 'Send',
                            icon: Iconsax.send_2,
                            color: canSend
                                ? AppColors.white
                                : AppColors.mediumGray,
                            onTap: canSend ? onSend : null,
                            isLoading: isSending,
                            isPrimary: canSend,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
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
    this.isPrimary = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;
  final bool isLoading;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 42,
      child: IconButton(
        tooltip: tooltip,
        onPressed: isLoading ? null : onTap,
        style: IconButton.styleFrom(
          backgroundColor: isPrimary ? AppColors.darkNavy : AppColors.lightGray,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(isPrimary ? 999 : 14),
          ),
        ),
        icon: isLoading
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                icon,
                size: 19,
                color:
                    color ??
                    (isPrimary ? AppColors.white : AppColors.mediumGray),
              ),
      ),
    );
  }
}

class _ConversationFilter extends StatelessWidget {
  const _ConversationFilter({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in conversationFilterOptions.entries) ...[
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

class _KDropdown extends StatelessWidget {
  const _KDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.labelFor,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> values;
  final String Function(String value) labelFor;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          initialValue: value,
          items: [
            for (final item in values)
              DropdownMenuItem(value: item, child: Text(labelFor(item))),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
        ),
      ],
    );
  }
}

class _UnreadCount extends StatelessWidget {
  const _UnreadCount({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.primaryBlue,
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(
        dimension: 24,
        child: Center(
          child: Text(
            count > 9 ? '9+' : '$count',
            style: AppTypography.micro.copyWith(color: AppColors.white),
          ),
        ),
      ),
    );
  }
}

class _WaveBars extends StatelessWidget {
  const _WaveBars({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    const heights = [10.0, 16.0, 12.0, 20.0, 14.0, 18.0];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final height in heights) ...[
          Container(
            width: 3,
            height: height,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 3),
        ],
      ],
    );
  }
}

class _MessagesLoadingList extends StatelessWidget {
  const _MessagesLoadingList();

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

String _formatConversationTime(KConversation conversation) {
  final date = conversation.lastMessageAt ?? conversation.createdAt;
  final now = DateTime.now();
  final isToday =
      date.year == now.year && date.month == now.month && date.day == now.day;
  if (isToday) return DateFormat.jm().format(date);
  return DateFormat('MMM d').format(date);
}

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(1)} MB';
}

String _formatDuration(Duration duration) {
  final seconds = duration.inSeconds;
  final minutes = seconds ~/ 60;
  final remainder = seconds % 60;
  return '$minutes:${remainder.toString().padLeft(2, '0')}';
}
