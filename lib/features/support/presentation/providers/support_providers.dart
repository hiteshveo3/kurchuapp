import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/support_repository.dart';
import '../../domain/support_models.dart';

final supportRepositoryProvider = Provider<SupportRepository>((ref) {
  return SupportRepository();
});

final supportTicketsProvider = FutureProvider<List<SupportTicket>>((ref) {
  return ref.watch(supportRepositoryProvider).getTickets();
});

final supportTicketProvider = FutureProvider.family<SupportTicket?, String>((
  ref,
  id,
) {
  return ref.watch(supportRepositoryProvider).getTicket(id);
});

final supportTicketBundleProvider =
    FutureProvider.family<SupportTicketBundle?, String>((ref, id) {
      return ref.watch(supportRepositoryProvider).getTicketBundle(id);
    });

final ticketMessagesProvider =
    FutureProvider.family<List<TicketMessage>, String>((ref, ticketId) {
      return ref.watch(supportRepositoryProvider).getTicketMessages(ticketId);
    });

final knowledgeArticlesProvider = FutureProvider<List<KnowledgeArticle>>((ref) {
  return ref.watch(supportRepositoryProvider).getKnowledgeArticles();
});

final knowledgeArticleProvider =
    FutureProvider.family<KnowledgeArticle?, String>((ref, id) {
      return ref.watch(supportRepositoryProvider).getKnowledgeArticle(id);
    });

final supportProjectOptionsProvider =
    FutureProvider<List<SupportProjectOption>>((ref) {
      return ref.watch(supportRepositoryProvider).getProjectOptions();
    });
