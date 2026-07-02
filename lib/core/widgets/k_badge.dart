import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';

enum KBadgeType { success, warning, error, info, ai, draft }

class KBadge extends StatelessWidget {
  const KBadge({super.key, required this.label, this.type = KBadgeType.info});

  final String label;
  final KBadgeType type;

  @override
  Widget build(BuildContext context) {
    final colors = _BadgeColors.fromType(type);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.micro.copyWith(color: colors.foreground),
        ),
      ),
    );
  }
}

class _BadgeColors {
  const _BadgeColors({required this.background, required this.foreground});

  final Color background;
  final Color foreground;

  factory _BadgeColors.fromType(KBadgeType type) {
    return switch (type) {
      KBadgeType.success => const _BadgeColors(
        background: AppColors.successBackground,
        foreground: AppColors.successText,
      ),
      KBadgeType.warning => const _BadgeColors(
        background: AppColors.warningBackground,
        foreground: AppColors.warningText,
      ),
      KBadgeType.error => const _BadgeColors(
        background: AppColors.errorBackground,
        foreground: AppColors.errorText,
      ),
      KBadgeType.info => const _BadgeColors(
        background: AppColors.lightBlue,
        foreground: AppColors.infoText,
      ),
      KBadgeType.ai => const _BadgeColors(
        background: AppColors.aiBackground,
        foreground: AppColors.aiText,
      ),
      KBadgeType.draft => const _BadgeColors(
        background: AppColors.lightGray,
        foreground: AppColors.mediumGray,
      ),
    };
  }
}
