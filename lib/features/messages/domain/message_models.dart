import '../../../core/widgets/k_badge.dart';

const conversationFilterOptions = {
  'all': 'All',
  'client': 'Customers',
  'team': 'Team',
  'unread': 'Unread',
};

const conversationTypeValues = ['client', 'project', 'team'];

String conversationTypeLabel(String type) {
  return switch (type) {
    'client' => 'Customer',
    'project' => 'Project',
    'team' || 'internal' => 'Team',
    _ => type.replaceAll('_', ' '),
  };
}

class KConversation {
  const KConversation({
    required this.id,
    required this.type,
    required this.name,
    required this.createdAt,
    this.projectId,
    this.createdBy,
    this.isArchived = false,
    this.lastMessage,
    this.lastMessageType = 'text',
    this.lastMessageAt,
    this.unreadCount = 0,
    this.memberCount = 2,
    this.avatarUrl,
  });

  final String id;
  final String type;
  final String name;
  final String? projectId;
  final String? createdBy;
  final bool isArchived;
  final String? lastMessage;
  final String lastMessageType;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final int memberCount;
  final String? avatarUrl;
  final DateTime createdAt;

  String get title => name.trim().isEmpty ? 'Conversation' : name.trim();

  String get initials {
    final words = title.split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) return 'CH';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return '${words.first[0]}${words.last[0]}'.toUpperCase();
  }

  bool get isTeam => type == 'team' || type == 'internal';
  bool get isUnread => unreadCount > 0;

  String get preview {
    if (lastMessage != null && lastMessage!.trim().isNotEmpty) {
      return lastMessage!.trim();
    }

    return switch (lastMessageType) {
      'file' || 'image' => 'File shared',
      'voice_note' => 'Voice note',
      _ => 'No messages yet',
    };
  }

  KBadgeType get typeBadge {
    return switch (type) {
      'client' => KBadgeType.info,
      'project' => KBadgeType.ai,
      'team' || 'internal' => KBadgeType.success,
      _ => KBadgeType.draft,
    };
  }

  KConversation copyWith({
    String? id,
    String? type,
    String? name,
    String? projectId,
    String? createdBy,
    bool? isArchived,
    String? lastMessage,
    String? lastMessageType,
    DateTime? lastMessageAt,
    int? unreadCount,
    int? memberCount,
    String? avatarUrl,
    DateTime? createdAt,
  }) {
    return KConversation(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      projectId: projectId ?? this.projectId,
      createdBy: createdBy ?? this.createdBy,
      isArchived: isArchived ?? this.isArchived,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageType: lastMessageType ?? this.lastMessageType,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
      memberCount: memberCount ?? this.memberCount,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory KConversation.fromMap(Map<String, dynamic> map) {
    final rawMessages = map['messages'];
    final rawParticipants = map['conversation_participants'];
    final latestMessage = rawMessages is List && rawMessages.isNotEmpty
        ? Map<String, dynamic>.from(rawMessages.first as Map)
        : null;

    return KConversation(
      id: map['id']?.toString() ?? '',
      type: map['type']?.toString() ?? 'client',
      name: (map['name'] ?? map['title'])?.toString() ?? 'Conversation',
      projectId: map['project_id']?.toString(),
      createdBy: map['created_by']?.toString(),
      isArchived: map['is_archived'] == true,
      lastMessage:
          (map['last_message'] ??
                  latestMessage?['content'] ??
                  latestMessage?['body'])
              ?.toString(),
      lastMessageType:
          (map['last_message_type'] ??
                  latestMessage?['type'] ??
                  latestMessage?['message_type'])
              ?.toString() ??
          'text',
      lastMessageAt:
          _dateOrNull(map['last_message_at'] ?? latestMessage?['created_at']) ??
          _dateOrNull(map['updated_at']) ??
          _dateOrNull(map['created_at']),
      unreadCount: _intOrDefault(map['unread_count'], 0),
      memberCount: rawParticipants is List
          ? rawParticipants.length
          : _intOrDefault(map['member_count'], 1),
      avatarUrl: map['avatar_url']?.toString(),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class KMessage {
  const KMessage({
    required this.id,
    required this.conversationId,
    required this.type,
    required this.content,
    required this.createdAt,
    this.senderId,
    this.senderName,
    this.senderRole,
    this.fileUrl,
    this.fileName,
    this.fileSize,
    this.durationSeconds,
    this.isRead = true,
    this.isMine = false,
    this.deletedAt,
  });

  final String id;
  final String conversationId;
  final String? senderId;
  final String? senderName;
  final String? senderRole;
  final String type;
  final String content;
  final String? fileUrl;
  final String? fileName;
  final int? fileSize;
  final int? durationSeconds;
  final bool isRead;
  final bool isMine;
  final DateTime createdAt;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;
  bool get isAttachment => type == 'file' || type == 'image';
  bool get isVoiceNote => type == 'voice_note';

  String get authorLabel {
    if (senderName == null || senderName!.trim().isEmpty) return 'Kurchu';
    return senderName!.trim();
  }

  String get preview {
    if (isDeleted) return 'Message deleted';
    if (isVoiceNote) return 'Voice note ${durationLabel ?? ''}'.trim();
    if (isAttachment) return fileName ?? 'File shared';
    return content.trim();
  }

  String? get durationLabel {
    final seconds = durationSeconds;
    if (seconds == null) return null;
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    return '$minutes:${remainder.toString().padLeft(2, '0')}';
  }

  KMessage copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? senderName,
    String? senderRole,
    String? type,
    String? content,
    String? fileUrl,
    String? fileName,
    int? fileSize,
    int? durationSeconds,
    bool? isRead,
    bool? isMine,
    DateTime? createdAt,
    DateTime? deletedAt,
  }) {
    return KMessage(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderRole: senderRole ?? this.senderRole,
      type: type ?? this.type,
      content: content ?? this.content,
      fileUrl: fileUrl ?? this.fileUrl,
      fileName: fileName ?? this.fileName,
      fileSize: fileSize ?? this.fileSize,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      isRead: isRead ?? this.isRead,
      isMine: isMine ?? this.isMine,
      createdAt: createdAt ?? this.createdAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  factory KMessage.fromMap(Map<String, dynamic> map, {String? currentUserId}) {
    final profile = map['profiles'] ?? map['users'];
    final sender = profile is Map ? profile : null;
    final senderId = map['sender_id']?.toString();

    return KMessage(
      id: map['id']?.toString() ?? '',
      conversationId: map['conversation_id']?.toString() ?? '',
      senderId: senderId,
      senderName: (sender?['full_name'] ?? sender?['name'])?.toString(),
      senderRole: sender?['role']?.toString(),
      type: (map['type'] ?? map['message_type'])?.toString() ?? 'text',
      content: (map['content'] ?? map['body'])?.toString() ?? '',
      fileUrl: (map['file_url'] ?? map['attachment_url'])?.toString(),
      fileName: map['file_name']?.toString(),
      fileSize: _intOrNull(map['file_size']),
      durationSeconds: _intOrNull(map['duration_seconds']),
      isRead: map['is_read'] != false,
      isMine:
          map['is_mine'] == true ||
          (currentUserId != null &&
              senderId != null &&
              senderId == currentUserId),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
      deletedAt: _dateOrNull(map['deleted_at']),
    );
  }
}

class ConversationDraft {
  const ConversationDraft({
    required this.name,
    required this.type,
    this.firstMessage,
    this.projectId,
  });

  final String name;
  final String type;
  final String? firstMessage;
  final String? projectId;
}

class MessageDraft {
  const MessageDraft({
    required this.conversationId,
    required this.type,
    required this.content,
    this.fileUrl,
    this.fileName,
    this.fileSize,
    this.durationSeconds,
  });

  final String conversationId;
  final String type;
  final String content;
  final String? fileUrl;
  final String? fileName;
  final int? fileSize;
  final int? durationSeconds;
}

int _intOrDefault(dynamic value, int fallback) {
  return _intOrNull(value) ?? fallback;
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
