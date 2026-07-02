import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import 'k_button.dart';

class KErrorState extends StatelessWidget {
  const KErrorState({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Iconsax.warning_2, size: 48, color: AppColors.errorRed),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.body.copyWith(color: AppColors.mediumGray),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              KButton(
                label: 'Try Again',
                onTap: onRetry,
                type: KButtonType.secondary,
                isFullWidth: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
