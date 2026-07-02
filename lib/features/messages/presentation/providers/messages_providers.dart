import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/messages_repository.dart';
import '../../domain/message_models.dart';

final messagesRepositoryProvider = Provider<MessagesRepository>((ref) {
  return MessagesRepository();
});

final conversationsProvider = FutureProvider<List<KConversation>>((ref) {
  return ref.watch(messagesRepositoryProvider).getConversations();
});

final conversationProvider = FutureProvider.family<KConversation?, String>((
  ref,
  id,
) {
  return ref.watch(messagesRepositoryProvider).getConversation(id);
});

final conversationMessagesProvider =
    FutureProvider.family<List<KMessage>, String>((ref, conversationId) {
      return ref.watch(messagesRepositoryProvider).getMessages(conversationId);
    });
