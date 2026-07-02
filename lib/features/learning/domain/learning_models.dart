import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';

const learningCategories = {
  'getting_started': 'Getting Started',
  'app_usage': 'App Usage',
  'project_process': 'Project Process',
  'payment_guides': 'Payment Guides',
  'marketing': 'Marketing',
  'faqs': 'FAQs',
};

String learningCategoryLabel(String value) {
  return learningCategories[value] ?? value.replaceAll('_', ' ');
}

IconData learningCategoryIcon(String value) {
  return switch (value) {
    'getting_started' => Iconsax.flag,
    'app_usage' => Iconsax.mobile,
    'project_process' => Iconsax.diagram,
    'payment_guides' => Iconsax.receipt_2,
    'marketing' => Iconsax.chart,
    'faqs' => Iconsax.message_question,
    _ => Iconsax.book,
  };
}

class LearningGuide {
  const LearningGuide({
    required this.id,
    required this.category,
    required this.type,
    required this.title,
    required this.isFeatured,
    required this.isPublished,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    this.companyId,
    this.description,
    this.contentMarkdown,
    this.videoUrl,
    this.thumbnailUrl,
    this.durationText,
    this.createdBy,
  });

  final String id;
  final String? companyId;
  final String category;
  final String type;
  final String title;
  final String? description;
  final String? contentMarkdown;
  final String? videoUrl;
  final String? thumbnailUrl;
  final String? durationText;
  final bool isFeatured;
  final bool isPublished;
  final int sortOrder;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isVideo => type == 'video';

  bool get isArticle => type == 'article';

  String get route {
    return isVideo ? '/learning/videos/$id' : '/learning/articles/$id';
  }

  String get categoryLabel => learningCategoryLabel(category);

  IconData get icon => isVideo ? Iconsax.video_play : Iconsax.book;

  String get summary {
    final text = description?.trim();
    if (text != null && text.isNotEmpty) return text;
    final content = contentMarkdown?.replaceAll(RegExp(r'[#*_`\[\]()]'), '');
    if (content == null || content.trim().isEmpty) return 'Learning guide';
    return content.trim();
  }

  factory LearningGuide.fromMap(Map<String, dynamic> map) {
    return LearningGuide(
      id: map['id']?.toString() ?? '',
      companyId: map['company_id']?.toString(),
      category: map['category']?.toString() ?? 'getting_started',
      type: map['type']?.toString() ?? 'article',
      title: map['title']?.toString() ?? 'Learning guide',
      description: map['description']?.toString(),
      contentMarkdown: map['content_markdown']?.toString(),
      videoUrl: map['video_url']?.toString(),
      thumbnailUrl: map['thumbnail_url']?.toString(),
      durationText: map['duration_text']?.toString(),
      isFeatured: map['is_featured'] == true,
      isPublished: map['is_published'] != false,
      sortOrder: _intOrDefault(map['sort_order'], 0),
      createdBy: map['created_by']?.toString(),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
      updatedAt:
          _dateOrNull(map['updated_at']) ??
          _dateOrNull(map['created_at']) ??
          DateTime.now(),
    );
  }
}

int _intOrDefault(dynamic value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

DateTime? _dateOrNull(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}
