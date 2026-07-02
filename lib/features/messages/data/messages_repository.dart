import '../../../core/services/in_app_notification_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/services/storage_service.dart';
import '../domain/message_models.dart';

class MessagesRepository {
  static const _timeout = Duration(seconds: 8);

  Future<List<KConversation>> getConversations() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    final rows = await client
        .from('conversations')
        .select(
          '*, messages(body, message_type, created_at), conversation_participants(profile_id)',
        )
        .eq('is_archived', false)
        .order('updated_at', ascending: false)
        .timeout(_timeout);
    return rows
        .map((row) => KConversation.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<KConversation?> getConversation(String id) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    final row = await client
        .from('conversations')
        .select(
          '*, messages(body, message_type, created_at), conversation_participants(profile_id)',
        )
        .eq('id', id)
        .maybeSingle()
        .timeout(_timeout);
    if (row == null) return null;
    return KConversation.fromMap(Map<String, dynamic>.from(row));
  }

  Future<List<KMessage>> getMessages(String conversationId) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    final currentUserId = client.auth.currentUser?.id;
    final rows = await client
        .from('messages')
        .select('*, profiles(full_name, role)')
        .eq('conversation_id', conversationId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: true)
        .timeout(_timeout);
    final messages = <KMessage>[];
    for (final row in rows) {
      messages.add(
        await _messageFromRow(
          Map<String, dynamic>.from(row),
          currentUserId: currentUserId,
        ),
      );
    }
    return messages;
  }

  Future<KConversation> createConversation(ConversationDraft draft) async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      throw StateError('Please log in before starting a conversation.');
    }

    final conversationId = await client
        .rpc(
          'kurchu_start_conversation',
          params: {
            'requested_type': draft.type,
            'requested_title': draft.name.trim(),
            'requested_project_id': _emptyToNull(draft.projectId),
          },
        )
        .timeout(_timeout);
    final conversation = await getConversation(conversationId.toString());
    if (conversation == null) {
      throw StateError('Conversation could not be loaded after creation.');
    }

    final firstMessage = _emptyToNull(draft.firstMessage);
    if (firstMessage != null) {
      await sendMessage(
        MessageDraft(
          conversationId: conversation.id,
          type: 'text',
          content: firstMessage,
        ),
      );
    }

    return conversation;
  }

  Future<KMessage> sendMessage(MessageDraft draft) async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      throw StateError('Please log in before sending a message.');
    }

    final row = await client
        .from('messages')
        .insert({
          'conversation_id': draft.conversationId,
          'sender_id': user.id,
          'message_type': draft.type,
          'body': draft.content.trim(),
          'attachment_url': _emptyToNull(draft.fileUrl),
          'file_name': _emptyToNull(draft.fileName),
          'file_size': draft.fileSize,
          'duration_seconds': draft.durationSeconds,
          'is_read': true,
        })
        .select('*, profiles(full_name, role)')
        .single()
        .timeout(_timeout);

    await client
        .from('conversations')
        .update({
          'last_message': _messagePreview(draft),
          'last_message_type': draft.type,
          'last_message_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', draft.conversationId)
        .timeout(_timeout);

    await InAppNotificationService.notifyConversationParticipants(
      conversationId: draft.conversationId,
      title: 'New message',
      body: _messagePreview(draft),
    );

    return _messageFromRow(
      Map<String, dynamic>.from(row),
      currentUserId: user.id,
    );
  }

  Future<KMessage> sendText({
    required String conversationId,
    required String content,
  }) {
    return sendMessage(
      MessageDraft(
        conversationId: conversationId,
        type: 'text',
        content: content,
      ),
    );
  }

  Future<KMessage> sendAttachment({
    required String conversationId,
    required String fileName,
    int? fileSize,
    String? fileUrl,
  }) {
    return sendMessage(
      MessageDraft(
        conversationId: conversationId,
        type: 'file',
        content: fileName,
        fileName: fileName,
        fileSize: fileSize,
        fileUrl: fileUrl,
      ),
    );
  }

  Future<KMessage> sendVoiceNote({
    required String conversationId,
    required int durationSeconds,
    String? fileUrl,
  }) {
    return sendMessage(
      MessageDraft(
        conversationId: conversationId,
        type: 'voice_note',
        content: 'Voice note',
        durationSeconds: durationSeconds,
        fileUrl: fileUrl,
      ),
    );
  }

  String _messagePreview(MessageDraft draft) {
    if (draft.type == 'voice_note') return 'Voice note';
    if (draft.type == 'file' || draft.type == 'image') {
      return draft.fileName ?? draft.content.trim();
    }
    return draft.content.trim();
  }

  Future<KMessage> _messageFromRow(
    Map<String, dynamic> row, {
    String? currentUserId,
  }) async {
    final type = (row['type'] ?? row['message_type'])?.toString() ?? 'text';
    final rawUrl = (row['file_url'] ?? row['attachment_url'])?.toString();
    if (rawUrl != null && rawUrl.isNotEmpty && !rawUrl.startsWith('http')) {
      try {
        row['attachment_url'] = await StorageService.signedUrl(
          bucket: type == 'voice_note'
              ? StorageService.voiceNotesBucket
              : StorageService.chatAttachmentBucket,
          path: rawUrl,
        );
      } catch (_) {}
    }

    return KMessage.fromMap(row, currentUserId: currentUserId);
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
