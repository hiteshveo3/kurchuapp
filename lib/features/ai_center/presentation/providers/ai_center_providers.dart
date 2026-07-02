import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ai_center_repository.dart';
import '../../domain/ai_center_models.dart';

final aiCenterRepositoryProvider = Provider<AiCenterRepository>((ref) {
  return AiCenterRepository();
});

final aiDashboardProvider = FutureProvider<AiCenterDashboardData>((ref) {
  return ref.watch(aiCenterRepositoryProvider).getDashboardData();
});

final aiAutomationRulesProvider = FutureProvider<List<AiAutomationRule>>((ref) {
  return ref.watch(aiCenterRepositoryProvider).getAutomationRules();
});

final aiChatMessagesProvider = FutureProvider<List<AiChatMessage>>((ref) {
  return ref.watch(aiCenterRepositoryProvider).getChatMessages();
});
