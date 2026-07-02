import '../../../core/services/supabase_service.dart';
import '../domain/learning_models.dart';

class LearningRepository {
  Future<List<LearningGuide>> getGuides() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final rows = await client
            .from('learning_guides')
            .select()
            .eq('is_published', true)
            .order('sort_order', ascending: true)
            .order('created_at', ascending: false);
        return rows
            .map((row) => LearningGuide.fromMap(Map<String, dynamic>.from(row)))
            .where((guide) => guide.id.isNotEmpty)
            .toList();
      } catch (_) {}
    }

    return const [];
  }

  Future<LearningGuide?> getGuide(String id) async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final row = await client
            .from('learning_guides')
            .select()
            .eq('id', id)
            .eq('is_published', true)
            .maybeSingle();
        if (row != null) {
          return LearningGuide.fromMap(Map<String, dynamic>.from(row));
        }
      } catch (_) {}
    }

    return null;
  }

  Future<List<LearningGuide>> getRelatedGuides(LearningGuide guide) async {
    final guides = await getGuides();
    return guides
        .where((item) => item.id != guide.id && item.category == guide.category)
        .take(6)
        .toList();
  }

  Future<void> submitFeedback({
    required String guideId,
    required bool isHelpful,
  }) async {
    final client = SupabaseService.client;
    if (client == null) return;

    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      await client.from('learning_feedback').upsert({
        'guide_id': guideId,
        'profile_id': userId,
        'is_helpful': isHelpful,
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'guide_id,profile_id');
    } catch (_) {}
  }
}
