import '../../../core/widgets/k_badge.dart';

const contractFilterOptions = {
  'all': 'All',
  'draft': 'Draft',
  'sent': 'Sent',
  'signed': 'Signed',
  'expired': 'Expired',
};

String contractStatusLabel(String value) {
  return switch (value) {
    'draft' => 'Draft',
    'sent' => 'Sent',
    'signed' => 'Signed',
    'expired' => 'Expired',
    _ => value.replaceAll('_', ' '),
  };
}

class Contract {
  const Contract({
    required this.id,
    required this.title,
    required this.content,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.companyId,
    this.clientId,
    this.clientName,
    this.projectId,
    this.projectName,
    this.sentAt,
    this.expiresAt,
    this.signedAt,
    this.signedDocumentUrl,
    this.signedDocumentBucket,
    this.signedDocumentPath,
    this.createdBy,
  });

  final String id;
  final String? companyId;
  final String? clientId;
  final String? clientName;
  final String? projectId;
  final String? projectName;
  final String title;
  final String content;
  final String status;
  final DateTime? sentAt;
  final DateTime? expiresAt;
  final DateTime? signedAt;
  final String? signedDocumentUrl;
  final String? signedDocumentBucket;
  final String? signedDocumentPath;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get clientLabel => clientName ?? 'Client';

  String get projectLabel => projectName ?? 'No project linked';

  String get effectiveStatus {
    final expiry = expiresAt;
    if (status != 'signed' && expiry != null) {
      final today = DateTime.now();
      final endOfExpiry = DateTime(
        expiry.year,
        expiry.month,
        expiry.day,
        23,
        59,
      );
      if (endOfExpiry.isBefore(today)) return 'expired';
    }
    return status;
  }

  bool get hasSignedDocument {
    return (signedDocumentUrl != null && signedDocumentUrl!.isNotEmpty) ||
        (signedDocumentBucket != null &&
            signedDocumentBucket!.isNotEmpty &&
            signedDocumentPath != null &&
            signedDocumentPath!.isNotEmpty);
  }

  KBadgeType get statusBadge {
    return switch (effectiveStatus) {
      'signed' => KBadgeType.success,
      'expired' => KBadgeType.error,
      'sent' => KBadgeType.info,
      _ => KBadgeType.draft,
    };
  }

  Contract copyWith({
    String? status,
    DateTime? signedAt,
    String? signedDocumentUrl,
    String? signedDocumentBucket,
    String? signedDocumentPath,
    DateTime? updatedAt,
  }) {
    return Contract(
      id: id,
      companyId: companyId,
      clientId: clientId,
      clientName: clientName,
      projectId: projectId,
      projectName: projectName,
      title: title,
      content: content,
      status: status ?? this.status,
      sentAt: sentAt,
      expiresAt: expiresAt,
      signedAt: signedAt ?? this.signedAt,
      signedDocumentUrl: signedDocumentUrl ?? this.signedDocumentUrl,
      signedDocumentBucket: signedDocumentBucket ?? this.signedDocumentBucket,
      signedDocumentPath: signedDocumentPath ?? this.signedDocumentPath,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Contract.fromMap(Map<String, dynamic> map) {
    final client = map['clients'];
    final project = map['projects'];

    return Contract(
      id: map['id']?.toString() ?? '',
      companyId: map['company_id']?.toString(),
      clientId: map['client_id']?.toString(),
      clientName: client is Map
          ? (client['company_name'] ?? client['name'])?.toString()
          : null,
      projectId: map['project_id']?.toString(),
      projectName: project is Map ? project['name']?.toString() : null,
      title: map['title']?.toString() ?? 'Contract',
      content: map['content']?.toString() ?? '',
      status: map['status']?.toString() ?? 'draft',
      sentAt: _dateOrNull(map['sent_at']),
      expiresAt: _dateOrNull(map['expires_at']),
      signedAt: _dateOrNull(map['signed_at']),
      signedDocumentUrl: map['signed_document_url']?.toString(),
      signedDocumentBucket: map['signed_document_bucket']?.toString(),
      signedDocumentPath: map['signed_document_path']?.toString(),
      createdBy: map['created_by']?.toString(),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
      updatedAt:
          _dateOrNull(map['updated_at']) ??
          _dateOrNull(map['created_at']) ??
          DateTime.now(),
    );
  }
}

DateTime? _dateOrNull(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}
