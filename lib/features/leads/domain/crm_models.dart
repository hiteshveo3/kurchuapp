import '../../../core/widgets/k_badge.dart';

class CrmLead {
  const CrmLead({
    required this.id,
    required this.name,
    required this.status,
    required this.createdAt,
    this.companyName,
    this.email,
    this.phone,
    this.country,
    this.source = 'manual',
    this.serviceType,
    this.budget,
    this.currency = 'USD',
    this.leadScore,
    this.aiSummary,
    this.nextFollowUpAt,
    this.internalNotes,
  });

  final String id;
  final String name;
  final String? companyName;
  final String? email;
  final String? phone;
  final String? country;
  final String source;
  final String? serviceType;
  final num? budget;
  final String currency;
  final String status;
  final int? leadScore;
  final String? aiSummary;
  final DateTime? nextFollowUpAt;
  final String? internalNotes;
  final DateTime createdAt;

  String get displayCompany =>
      companyName == null || companyName!.isEmpty ? 'Individual' : companyName!;

  String get scoreLabel => leadScore == null ? 'No score' : 'Score $leadScore';

  KBadgeType get statusBadge {
    return switch (status) {
      'won' => KBadgeType.success,
      'qualified' || 'proposal' => KBadgeType.info,
      'follow_up' || 'contacted' => KBadgeType.warning,
      'lost' => KBadgeType.error,
      _ => KBadgeType.draft,
    };
  }

  String get statusLabel {
    return switch (status) {
      'new' => 'New',
      'contacted' => 'Contacted',
      'qualified' => 'Qualified',
      'proposal' => 'Proposal',
      'follow_up' => 'Follow-Up',
      'won' => 'Won',
      'lost' => 'Lost',
      _ => status.replaceAll('_', ' '),
    };
  }

  factory CrmLead.fromMap(Map<String, dynamic> map) {
    return CrmLead(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? 'Unnamed lead',
      companyName: map['company_name']?.toString(),
      email: map['email']?.toString(),
      phone: map['phone']?.toString(),
      country: map['country']?.toString(),
      source: map['source']?.toString() ?? 'manual',
      serviceType: map['service_type']?.toString(),
      budget: _numOrNull(map['budget']),
      currency: map['currency']?.toString() ?? 'USD',
      status: map['status']?.toString() ?? 'new',
      leadScore: _intOrNull(map['lead_score']),
      aiSummary: map['ai_summary']?.toString(),
      nextFollowUpAt: _dateOrNull(map['next_follow_up_at']),
      internalNotes: map['internal_notes']?.toString(),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class CrmClient {
  const CrmClient({
    required this.id,
    required this.name,
    required this.status,
    required this.createdAt,
    this.companyName,
    this.email,
    this.phone,
    this.country,
    this.notes,
  });

  final String id;
  final String name;
  final String? companyName;
  final String? email;
  final String? phone;
  final String? country;
  final String status;
  final String? notes;
  final DateTime createdAt;

  String get displayCompany =>
      companyName == null || companyName!.isEmpty ? 'No company' : companyName!;

  KBadgeType get statusBadge {
    return switch (status) {
      'active' => KBadgeType.success,
      'paused' => KBadgeType.warning,
      'inactive' => KBadgeType.draft,
      _ => KBadgeType.info,
    };
  }

  String get statusLabel {
    return switch (status) {
      'active' => 'Active',
      'paused' => 'Paused',
      'inactive' => 'Inactive',
      _ => status,
    };
  }

  factory CrmClient.fromMap(Map<String, dynamic> map) {
    return CrmClient(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? 'Unnamed client',
      companyName: map['company_name']?.toString(),
      email: map['email']?.toString(),
      phone: map['phone']?.toString(),
      country: map['country']?.toString(),
      status: map['status']?.toString() ?? 'active',
      notes: map['notes']?.toString(),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class LeadDraft {
  const LeadDraft({
    required this.name,
    required this.email,
    required this.phone,
    required this.serviceType,
    required this.status,
    this.companyName,
    this.country,
    this.budget,
    this.notes,
  });

  final String name;
  final String email;
  final String phone;
  final String serviceType;
  final String status;
  final String? companyName;
  final String? country;
  final num? budget;
  final String? notes;
}

class ClientDraft {
  const ClientDraft({
    required this.name,
    required this.email,
    required this.phone,
    required this.status,
    this.companyName,
    this.country,
    this.notes,
  });

  final String name;
  final String email;
  final String phone;
  final String status;
  final String? companyName;
  final String? country;
  final String? notes;
}

int? _intOrNull(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

num? _numOrNull(dynamic value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value);
  return null;
}

DateTime? _dateOrNull(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}
