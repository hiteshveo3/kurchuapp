import '../../../core/widgets/k_badge.dart';

const proposalFilterOptions = {
  'all': 'All',
  'draft': 'Draft',
  'sent': 'Sent',
  'accepted': 'Accepted',
  'rejected': 'Rejected',
};

const proposalStatusValues = [
  'draft',
  'sent',
  'viewed',
  'accepted',
  'rejected',
];

const proposalServices = {
  'Website': [
    ProposalPackage(
      name: 'Starter Website',
      scope:
          'Responsive website structure, core pages, contact form, and launch support.',
      timeline: '2-3 weeks',
      price: 1200,
    ),
    ProposalPackage(
      name: 'Growth Website',
      scope:
          'Conversion-focused website, CMS-ready sections, analytics setup, and handover.',
      timeline: '4-6 weeks',
      price: 2400,
    ),
  ],
  'Mobile App': [
    ProposalPackage(
      name: 'MVP App',
      scope:
          'Flutter mobile MVP with authentication, core screens, and backend-ready architecture.',
      timeline: '6-8 weeks',
      price: 6500,
    ),
    ProposalPackage(
      name: 'Scale App',
      scope:
          'Production mobile app with role-based flows, integrations, QA, and release support.',
      timeline: '10-14 weeks',
      price: 12500,
    ),
  ],
  'SEO': [
    ProposalPackage(
      name: 'SEO Foundation',
      scope:
          'Technical audit, keyword map, metadata cleanup, and monthly priority plan.',
      timeline: '3-4 weeks',
      price: 1800,
    ),
  ],
  'Marketing': [
    ProposalPackage(
      name: 'Growth Campaign',
      scope:
          'Landing page funnel, campaign setup, tracking, and weekly optimization reviews.',
      timeline: '4 weeks',
      price: 3000,
    ),
  ],
};

String proposalStatusLabel(String value) {
  return switch (value) {
    'draft' => 'Draft',
    'sent' => 'Sent',
    'viewed' => 'Viewed',
    'accepted' => 'Accepted',
    'rejected' => 'Rejected',
    _ => value.replaceAll('_', ' '),
  };
}

class ProposalPackage {
  const ProposalPackage({
    required this.name,
    required this.scope,
    required this.timeline,
    required this.price,
  });

  final String name;
  final String scope;
  final String timeline;
  final num price;
}

class Proposal {
  const Proposal({
    required this.id,
    required this.title,
    required this.serviceName,
    required this.scope,
    required this.price,
    required this.currency,
    required this.status,
    required this.isAiGenerated,
    required this.createdAt,
    required this.updatedAt,
    this.companyId,
    this.leadId,
    this.leadName,
    this.clientId,
    this.clientName,
    this.packageName,
    this.timeline,
    this.terms,
    this.notes,
    this.pdfUrl,
    this.sentAt,
    this.createdBy,
  });

  final String id;
  final String? companyId;
  final String? leadId;
  final String? leadName;
  final String? clientId;
  final String? clientName;
  final String title;
  final String serviceName;
  final String? packageName;
  final String scope;
  final String? timeline;
  final num price;
  final String currency;
  final String? terms;
  final String? notes;
  final String status;
  final String? pdfUrl;
  final DateTime? sentAt;
  final bool isAiGenerated;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get audienceName => clientName ?? leadName ?? 'Prospect';

  KBadgeType get statusBadge {
    return switch (status) {
      'accepted' => KBadgeType.success,
      'rejected' => KBadgeType.error,
      'sent' || 'viewed' => KBadgeType.info,
      _ => KBadgeType.draft,
    };
  }

  Proposal copyWith({
    String? status,
    DateTime? sentAt,
    String? pdfUrl,
    DateTime? updatedAt,
  }) {
    return Proposal(
      id: id,
      companyId: companyId,
      leadId: leadId,
      leadName: leadName,
      clientId: clientId,
      clientName: clientName,
      title: title,
      serviceName: serviceName,
      packageName: packageName,
      scope: scope,
      timeline: timeline,
      price: price,
      currency: currency,
      terms: terms,
      notes: notes,
      status: status ?? this.status,
      pdfUrl: pdfUrl ?? this.pdfUrl,
      sentAt: sentAt ?? this.sentAt,
      isAiGenerated: isAiGenerated,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Proposal.fromMap(Map<String, dynamic> map) {
    final lead = map['leads'];
    final client = map['clients'];
    return Proposal(
      id: map['id']?.toString() ?? '',
      companyId: map['company_id']?.toString(),
      leadId: map['lead_id']?.toString(),
      leadName: lead is Map
          ? (lead['company_name'] ?? lead['name'])?.toString()
          : null,
      clientId: map['client_id']?.toString(),
      clientName: client is Map
          ? (client['company_name'] ?? client['name'])?.toString()
          : null,
      title: map['title']?.toString() ?? 'Proposal',
      serviceName: map['service_name']?.toString() ?? 'Service',
      packageName: map['package_name']?.toString(),
      scope: map['scope']?.toString() ?? '',
      timeline: map['timeline']?.toString(),
      price: _numOrDefault(map['price'], 0),
      currency: map['currency']?.toString() ?? 'USD',
      terms: map['terms']?.toString(),
      notes: map['notes']?.toString(),
      status: map['status']?.toString() ?? 'draft',
      pdfUrl: map['pdf_url']?.toString(),
      sentAt: _dateOrNull(map['sent_at']),
      isAiGenerated: map['is_ai_generated'] == true,
      createdBy: map['created_by']?.toString(),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
      updatedAt:
          _dateOrNull(map['updated_at']) ??
          _dateOrNull(map['created_at']) ??
          DateTime.now(),
    );
  }
}

class ProposalDraft {
  const ProposalDraft({
    required this.title,
    required this.serviceName,
    required this.packageName,
    required this.scope,
    required this.timeline,
    required this.price,
    required this.currency,
    required this.terms,
    required this.status,
    this.leadId,
    this.clientId,
    this.partyName,
    this.notes,
    this.isAiGenerated = false,
  });

  final String? leadId;
  final String? clientId;
  final String? partyName;
  final String title;
  final String serviceName;
  final String packageName;
  final String scope;
  final String timeline;
  final num price;
  final String currency;
  final String terms;
  final String? notes;
  final String status;
  final bool isAiGenerated;
}

class ProposalDraftSuggestion {
  const ProposalDraftSuggestion({
    required this.title,
    required this.scope,
    required this.timeline,
    required this.terms,
    required this.notes,
    required this.price,
  });

  final String title;
  final String scope;
  final String timeline;
  final String terms;
  final String notes;
  final num price;
}

class ProposalPartyOption {
  const ProposalPartyOption({
    required this.id,
    required this.name,
    required this.type,
    this.serviceInterest,
  });

  final String id;
  final String name;
  final String type;
  final String? serviceInterest;

  String get label => type == 'lead' ? '$name (Lead)' : '$name (Client)';
}

num _numOrDefault(dynamic value, num fallback) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value) ?? fallback;
  return fallback;
}

DateTime? _dateOrNull(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}
