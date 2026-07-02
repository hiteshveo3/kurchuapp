import '../../../core/services/offline_sync_service.dart';
import '../../../core/services/supabase_service.dart';
import '../domain/service_models.dart';

class ServiceRepository {
  static const _timeout = Duration(seconds: 8);

  Future<List<ServiceOffering>> getServices() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    final rows = await client
        .from('services')
        .select('*, service_packages(*)')
        .eq('is_active', true)
        .order('sort_order', ascending: true)
        .timeout(_timeout);
    return rows
        .map((row) => ServiceOffering.fromMap(Map<String, dynamic>.from(row)))
        .where((service) => service.id.isNotEmpty)
        .toList();
  }

  Future<ServiceOffering?> getService(String id) async {
    final services = await getServices();
    return services.where((service) => service.id == id).firstOrNull;
  }

  Future<RequirementResult> submitRequirements(RequirementDraft draft) async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      throw StateError('Please log in before submitting requirements.');
    }

    try {
      final companyId = await client
          .rpc('current_company_id')
          .timeout(_timeout);
      final row = await client
          .from('leads')
          .insert({
            'company_id': companyId,
            'name': draft.businessName.trim(),
            'company_name': draft.businessName.trim(),
            'country': _emptyToNull(draft.country),
            'source': 'service_catalog',
            'service_type': draft.serviceName,
            'budget': draft.budget,
            'currency': 'USD',
            'status': 'new',
            'internal_notes': _requirementNotes(draft),
          })
          .select('id')
          .single()
          .timeout(_timeout);
      return RequirementResult(leadId: row['id']?.toString() ?? '');
    } catch (_) {
      final task = await OfflineSyncService.instance.enqueue(
        type: 'service_requirement',
        payload: _offlinePayload(draft),
      );
      return RequirementResult(leadId: task.id);
    }
  }

  String _requirementNotes(RequirementDraft draft) {
    final lines = [
      'Business type: ${draft.businessType}',
      if (draft.website.trim().isNotEmpty) 'Website: ${draft.website.trim()}',
      'Timeline: ${draft.timeline}',
      'Preferred contact: ${draft.preferredContact}',
      if (draft.packageName != null) 'Selected package: ${draft.packageName}',
      'Description: ${draft.description.trim()}',
      if (draft.notes.trim().isNotEmpty) 'Notes: ${draft.notes.trim()}',
    ];
    return lines.join('\n');
  }

  Map<String, dynamic> _offlinePayload(RequirementDraft draft) {
    return {
      'service_id': draft.serviceId,
      'service_name': draft.serviceName,
      'package_id': draft.packageId,
      'package_name': draft.packageName,
      'business_name': draft.businessName.trim(),
      'business_type': draft.businessType,
      'country': draft.country,
      'website': draft.website.trim(),
      'budget': draft.budget,
      'timeline': draft.timeline,
      'description': draft.description.trim(),
      'preferred_contact': draft.preferredContact,
      'notes': draft.notes.trim(),
    };
  }

  String? _emptyToNull(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return trimmed;
  }
}
