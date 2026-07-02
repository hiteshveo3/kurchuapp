import '../../../core/widgets/k_badge.dart';

const fileFilterOptions = {
  'all': 'All',
  'client': 'Client Files',
  'project': 'Project Files',
  'contract': 'Contracts',
  'invoice': 'Invoices',
  'deliverable': 'Deliverables',
};

const fileTypeValues = [
  'document',
  'pdf',
  'image',
  'video',
  'design',
  'deliverable',
  'contract',
  'invoice',
];

const fileVisibilityValues = ['internal', 'client', 'partner'];

String fileTypeLabel(String value) {
  return switch (value) {
    'pdf' => 'PDF',
    'image' => 'Image',
    'video' => 'Video',
    'design' => 'Design',
    'deliverable' => 'Deliverable',
    'contract' => 'Contract',
    'invoice' => 'Invoice',
    _ => 'Document',
  };
}

String fileVisibilityLabel(String value) {
  return switch (value) {
    'client' => 'Client Visible',
    'partner' => 'Partner Visible',
    _ => 'Internal',
  };
}

class VaultFile {
  const VaultFile({
    required this.id,
    required this.name,
    required this.bucket,
    required this.path,
    required this.visibility,
    required this.createdAt,
    this.companyId,
    this.projectId,
    this.projectName,
    this.clientId,
    this.clientName,
    this.uploadedBy,
    this.uploadedByName,
    this.mimeType,
    this.sizeBytes,
    this.localPath,
  });

  final String id;
  final String? companyId;
  final String? projectId;
  final String? projectName;
  final String? clientId;
  final String? clientName;
  final String? uploadedBy;
  final String? uploadedByName;
  final String name;
  final String bucket;
  final String path;
  final String? mimeType;
  final int? sizeBytes;
  final String visibility;
  final String? localPath;
  final DateTime createdAt;

  String get type => inferFileType(name: name, mimeType: mimeType);
  String get displayUploader => uploadedByName ?? 'Kurchu';
  String get displaySize => formatFileSize(sizeBytes ?? 0);
  bool get isImage => type == 'image';
  bool get isPdf => type == 'pdf';
  bool get isVideo => type == 'video';

  KBadgeType get visibilityBadge {
    return switch (visibility) {
      'client' => KBadgeType.info,
      'partner' => KBadgeType.ai,
      _ => KBadgeType.draft,
    };
  }

  KBadgeType get typeBadge {
    return switch (type) {
      'invoice' || 'contract' => KBadgeType.warning,
      'deliverable' => KBadgeType.success,
      'image' || 'video' => KBadgeType.info,
      _ => KBadgeType.draft,
    };
  }

  factory VaultFile.fromMap(Map<String, dynamic> map) {
    final project = map['projects'];
    final client = map['clients'];
    final profile = map['profiles'];

    return VaultFile(
      id: map['id']?.toString() ?? '',
      companyId: map['company_id']?.toString(),
      projectId: map['project_id']?.toString(),
      projectName: project is Map ? project['name']?.toString() : null,
      clientId: map['client_id']?.toString(),
      clientName: client is Map
          ? (client['company_name'] ?? client['name'])?.toString()
          : null,
      uploadedBy: map['uploaded_by']?.toString(),
      uploadedByName: profile is Map ? profile['full_name']?.toString() : null,
      name: map['name']?.toString() ?? 'Untitled file',
      bucket: map['bucket']?.toString() ?? 'documents',
      path: map['path']?.toString() ?? '',
      mimeType: map['mime_type']?.toString(),
      sizeBytes: _intOrNull(map['size_bytes']),
      visibility: map['visibility']?.toString() ?? 'internal',
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class FileUploadDraft {
  const FileUploadDraft({
    required this.name,
    required this.localPath,
    required this.sizeBytes,
    required this.type,
    required this.visibility,
    this.clientId,
    this.projectId,
    this.mimeType,
  });

  final String name;
  final String localPath;
  final int sizeBytes;
  final String type;
  final String visibility;
  final String? clientId;
  final String? projectId;
  final String? mimeType;
}

class FileClientOption {
  const FileClientOption({required this.id, required this.name});

  final String id;
  final String name;
}

class FileProjectOption {
  const FileProjectOption({
    required this.id,
    required this.name,
    required this.clientId,
  });

  final String id;
  final String name;
  final String clientId;
}

String inferFileType({required String name, String? mimeType}) {
  final lowerName = name.toLowerCase();
  final lowerMime = mimeType?.toLowerCase() ?? '';

  if (lowerMime.contains('pdf') || lowerName.endsWith('.pdf')) return 'pdf';
  if (lowerMime.startsWith('image/') ||
      lowerName.endsWith('.png') ||
      lowerName.endsWith('.jpg') ||
      lowerName.endsWith('.jpeg') ||
      lowerName.endsWith('.webp')) {
    return 'image';
  }
  if (lowerMime.startsWith('video/') ||
      lowerName.endsWith('.mp4') ||
      lowerName.endsWith('.mov')) {
    return 'video';
  }
  if (lowerName.contains('invoice')) return 'invoice';
  if (lowerName.contains('contract')) return 'contract';
  if (lowerName.contains('deliverable')) return 'deliverable';
  if (lowerName.endsWith('.fig') ||
      lowerName.endsWith('.sketch') ||
      lowerName.endsWith('.xd')) {
    return 'design';
  }
  return 'document';
}

String formatFileSize(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
  final gb = mb / 1024;
  return '${gb.toStringAsFixed(1)} GB';
}

int? _intOrNull(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

DateTime? _dateOrNull(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}
