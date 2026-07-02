import '../../../core/services/supabase_service.dart';
import '../domain/proposal_models.dart';

class ProposalRepository {
  final List<Proposal> _localProposals = [];

  Future<List<Proposal>> getProposals() async {
    final client = SupabaseService.client;
    if (client != null) {
      if (client.auth.currentUser == null) return const [];
      try {
        final rows = await client
            .from('proposals')
            .select(_proposalSelect)
            .order('created_at', ascending: false);
        return rows
            .map((row) => Proposal.fromMap(Map<String, dynamic>.from(row)))
            .toList();
      } catch (error) {
        throw StateError('Proposals could not load: $error');
      }
    }

    return List.of(_localProposals)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<Proposal?> getProposal(String id) async {
    final client = SupabaseService.client;
    if (client != null) {
      if (client.auth.currentUser == null) return null;
      try {
        final row = await client
            .from('proposals')
            .select(_proposalSelect)
            .eq('id', id)
            .maybeSingle();
        if (row != null) {
          return Proposal.fromMap(Map<String, dynamic>.from(row));
        }
      } catch (error) {
        throw StateError('Proposal could not load: $error');
      }
    }

    return _localProposals.where((proposal) => proposal.id == id).firstOrNull;
  }

  Future<List<ProposalPartyOption>> getPartyOptions() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    final options = <ProposalPartyOption>[];

    try {
      final leads = await client
          .from('leads')
          .select('id, name, company_name, service_type')
          .order('created_at', ascending: false);
      options.addAll(
        leads
            .map(
              (row) => ProposalPartyOption(
                id: row['id']?.toString() ?? '',
                name:
                    (row['company_name'] ?? row['name'])?.toString() ?? 'Lead',
                type: 'lead',
                serviceInterest: row['service_type']?.toString(),
              ),
            )
            .where((option) => option.id.isNotEmpty),
      );
    } catch (_) {}

    try {
      final clients = await client
          .from('clients')
          .select('id, name, company_name')
          .order('created_at', ascending: false);
      options.addAll(
        clients
            .map(
              (row) => ProposalPartyOption(
                id: row['id']?.toString() ?? '',
                name:
                    (row['company_name'] ?? row['name'])?.toString() ??
                    'Client',
                type: 'client',
              ),
            )
            .where((option) => option.id.isNotEmpty),
      );
    } catch (_) {}

    return options;
  }

  Future<Proposal> createProposal(ProposalDraft draft) async {
    final client = SupabaseService.client;
    if (client != null) {
      if (client.auth.currentUser == null) {
        throw StateError('Please log in before saving a proposal.');
      }
      try {
        final companyId = await client.rpc('current_company_id');
        final userId = client.auth.currentUser?.id;
        final row = await client
            .from('proposals')
            .insert(_payloadFor(draft, companyId: companyId, userId: userId))
            .select(_proposalSelect)
            .single();
        return Proposal.fromMap(Map<String, dynamic>.from(row));
      } catch (error) {
        throw StateError('Proposal could not be saved: $error');
      }
    }

    return _createLocalProposal(draft);
  }

  Future<Proposal?> updateStatus({
    required String proposalId,
    required String status,
  }) async {
    final now = DateTime.now();
    final client = SupabaseService.client;
    if (client != null) {
      if (client.auth.currentUser == null) {
        throw StateError('Please log in before updating a proposal.');
      }
      try {
        final row = await client
            .from('proposals')
            .update({
              'status': status,
              'updated_at': now.toIso8601String(),
              if (status == 'sent') 'sent_at': now.toIso8601String(),
            })
            .eq('id', proposalId)
            .select(_proposalSelect)
            .single();
        return Proposal.fromMap(Map<String, dynamic>.from(row));
      } catch (error) {
        throw StateError('Proposal status could not update: $error');
      }
    }

    final index = _localProposals.indexWhere(
      (proposal) => proposal.id == proposalId,
    );
    if (index == -1) return null;

    final updated = _localProposals[index].copyWith(
      status: status,
      sentAt: status == 'sent' ? now : _localProposals[index].sentAt,
      updatedAt: now,
    );
    _localProposals[index] = updated;
    return updated;
  }

  Future<ProposalDraftSuggestion> generateAiDraft({
    required String serviceName,
    required ProposalPackage package,
    ProposalPartyOption? party,
  }) async {
    final client = SupabaseService.client;
    if (client != null) {
      if (client.auth.currentUser == null) {
        throw StateError('Please log in before generating a PDF.');
      }
      try {
        final response = await client.functions.invoke(
          'generate-proposal-draft',
          body: {
            'service_name': serviceName,
            'package_name': package.name,
            'party_name': party?.name,
            'party_type': party?.type,
            'service_interest': party?.serviceInterest,
          },
        );
        final data = response.data;
        if (data is Map) {
          final map = Map<String, dynamic>.from(data);
          return ProposalDraftSuggestion(
            title:
                map['title']?.toString() ?? _fallbackTitle(serviceName, party),
            scope: map['scope']?.toString() ?? package.scope,
            timeline: map['timeline']?.toString() ?? package.timeline,
            terms: map['terms']?.toString() ?? _defaultTerms,
            notes: map['notes']?.toString() ?? _defaultNotes,
            price: _numOrDefault(map['price'], package.price),
          );
        }
      } catch (_) {}
    }

    return ProposalDraftSuggestion(
      title: _fallbackTitle(serviceName, party),
      scope:
          '${package.scope}\n\nRecommended focus: kickoff alignment, weekly progress updates, and a clean handover for the ${party?.name ?? 'client'} team.',
      timeline: package.timeline,
      terms: _defaultTerms,
      notes: _defaultNotes,
      price: package.price,
    );
  }

  Future<Proposal?> generatePdf(String proposalId) async {
    final now = DateTime.now();
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final response = await client.functions.invoke(
          'generate-proposal-pdf',
          body: {'proposal_id': proposalId},
        );
        final data = response.data;
        final pdfUrl = data is Map ? data['pdf_url']?.toString() : null;
        if (pdfUrl != null && pdfUrl.isNotEmpty) {
          final row = await client
              .from('proposals')
              .update({'pdf_url': pdfUrl, 'updated_at': now.toIso8601String()})
              .eq('id', proposalId)
              .select(_proposalSelect)
              .single();
          return Proposal.fromMap(Map<String, dynamic>.from(row));
        }
      } catch (error) {
        throw StateError('Proposal PDF could not be generated: $error');
      }
    }

    final index = _localProposals.indexWhere(
      (proposal) => proposal.id == proposalId,
    );
    if (index == -1) return null;

    final updated = _localProposals[index].copyWith(
      pdfUrl: 'local-proposal://$proposalId.pdf',
      updatedAt: now,
    );
    _localProposals[index] = updated;
    return updated;
  }

  Map<String, dynamic> _payloadFor(
    ProposalDraft draft, {
    required dynamic companyId,
    required String? userId,
  }) {
    final sentAt = draft.status == 'sent' ? DateTime.now() : null;
    return {
      'company_id': companyId,
      'lead_id': _emptyToNull(draft.leadId),
      'client_id': _emptyToNull(draft.clientId),
      'title': draft.title.trim(),
      'service_name': draft.serviceName.trim(),
      'package_name': _emptyToNull(draft.packageName),
      'scope': draft.scope.trim(),
      'timeline': _emptyToNull(draft.timeline),
      'price': draft.price,
      'currency': draft.currency,
      'terms': _emptyToNull(draft.terms),
      'notes': _emptyToNull(draft.notes),
      'status': draft.status,
      'sent_at': sentAt?.toIso8601String(),
      'is_ai_generated': draft.isAiGenerated,
      'created_by': userId,
    };
  }

  Proposal _createLocalProposal(ProposalDraft draft) {
    final now = DateTime.now();
    final proposal = Proposal(
      id: 'proposal-${now.microsecondsSinceEpoch}',
      leadId: draft.leadId,
      leadName: draft.clientId == null ? draft.partyName : null,
      clientId: draft.clientId,
      clientName: draft.clientId != null ? draft.partyName : null,
      title: draft.title.trim(),
      serviceName: draft.serviceName.trim(),
      packageName: _emptyToNull(draft.packageName),
      scope: draft.scope.trim(),
      timeline: _emptyToNull(draft.timeline),
      price: draft.price,
      currency: draft.currency,
      terms: _emptyToNull(draft.terms),
      notes: _emptyToNull(draft.notes),
      status: draft.status,
      sentAt: draft.status == 'sent' ? now : null,
      isAiGenerated: draft.isAiGenerated,
      createdBy: 'local-user',
      createdAt: now,
      updatedAt: now,
    );

    _localProposals.insert(0, proposal);
    return proposal;
  }

  String _fallbackTitle(String serviceName, ProposalPartyOption? party) {
    final audience = party?.name ?? 'Client';
    return '$serviceName Proposal for $audience';
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  num _numOrDefault(dynamic value, num fallback) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value) ?? fallback;
    return fallback;
  }
}

const _proposalSelect =
    '*, leads(name, company_name, service_type), clients(name, company_name)';

const _defaultTerms =
    '50% deposit to begin work. Remaining balance is due before final launch or handover.';

const _defaultNotes =
    'Proposal includes collaborative review cycles, clear milestone updates, and handover support.';
