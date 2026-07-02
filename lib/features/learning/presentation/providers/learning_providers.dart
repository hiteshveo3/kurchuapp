import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/learning_repository.dart';
import '../../domain/learning_models.dart';

final learningRepositoryProvider = Provider<LearningRepository>((ref) {
  return LearningRepository();
});

final learningGuidesProvider = FutureProvider<List<LearningGuide>>((ref) {
  return ref.watch(learningRepositoryProvider).getGuides();
});

final learningGuideProvider = FutureProvider.family<LearningGuide?, String>((
  ref,
  id,
) {
  return ref.watch(learningRepositoryProvider).getGuide(id);
});

final relatedLearningGuidesProvider =
    FutureProvider.family<List<LearningGuide>, LearningGuide>((ref, guide) {
      return ref.watch(learningRepositoryProvider).getRelatedGuides(guide);
    });
