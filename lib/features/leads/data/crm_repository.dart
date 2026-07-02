import '../../../core/services/in_app_notification_service.dart';
import '../../../core/services/supabase_service.dart';
import '../domain/crm_models.dart';

class CrmRepository {
  static const _timeout = Duration(seconds: 8);

  Future<List<CrmLead>> getLeads() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    final rows = await client
        .from('leads')
        .select()
        .order('created_at', ascending: false)
        .timeout(_timeout);
    return rows
        .map((row) => CrmLead.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<CrmLead?> getLead(String id) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    final row = await client
        .from('leads')
        .select()
        .eq('id', id)
        .maybeSingle()
        .timeout(_timeout);
    if (row == null) return null;
    return CrmLead.fromMap(Map<String, dynamic>.from(row));
  }

  Future<CrmLead> createLead(LeadDraft draft) async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      throw StateError('Please log in before saving a lead.');
    }

    final companyId = await client.rpc('current_company_id').timeout(_timeout);
    final row = await client
        .from('leads')
        .insert({
          'company_id': companyId,
          'assigned_to': user.id,
          'name': draft.name.trim(),
          'company_name': _emptyToNull(draft.companyName),
          'email': _emptyToNull(draft.email),
          'phone': _emptyToNull(draft.phone),
          'country': _emptyToNull(draft.country),
          'source': 'manual',
          'service_type': draft.serviceType.trim(),
          'budget': draft.budget,
          'currency': 'USD',
          'status': draft.status,
          'internal_notes': _emptyToNull(draft.notes),
        })
        .select()
        .single()
        .timeout(_timeout);
    final lead = CrmLead.fromMap(Map<String, dynamic>.from(row));
    await InAppNotificationService.notifyRoles(
      type: 'new_lead',
      title: 'New lead saved',
      body: '${lead.name} is ready for follow-up.',
      route: '/leads/${lead.id}',
      roles: const ['admin', 'sales_agent'],
    );
    return lead;
  }

  Future<void> scheduleFollowUp({
    required String leadId,
    required DateTime followUpAt,
    String? note,
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    await client
        .from('leads')
        .update({
          'next_follow_up_at': followUpAt.toIso8601String(),
          'status': 'follow_up',
          if (note != null && note.trim().isNotEmpty)
            'internal_notes': note.trim(),
        })
        .eq('id', leadId)
        .timeout(_timeout);
  }

  Future<List<CrmClient>> getClients() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    final rows = await client
        .from('clients')
        .select()
        .order('created_at', ascending: false)
        .timeout(_timeout);
    return rows
        .map((row) => CrmClient.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<CrmClient?> getClient(String id) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    final row = await client
        .from('clients')
        .select()
        .eq('id', id)
        .maybeSingle()
        .timeout(_timeout);
    if (row == null) return null;
    return CrmClient.fromMap(Map<String, dynamic>.from(row));
  }

  Future<CrmClient> updateClient({
    required String clientId,
    required ClientDraft draft,
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw StateError('Please log in before saving this customer.');
    }

    final row = await client
        .from('clients')
        .update({
          'name': draft.name.trim(),
          'company_name': _emptyToNull(draft.companyName),
          'email': _emptyToNull(draft.email),
          'phone': _emptyToNull(draft.phone),
          'country': _emptyToNull(draft.country),
          'status': draft.status,
          'notes': _emptyToNull(draft.notes),
        })
        .eq('id', clientId)
        .select()
        .single()
        .timeout(_timeout);
    return CrmClient.fromMap(Map<String, dynamic>.from(row));
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
