import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import 'k_app_bar.dart';
import 'k_badge.dart';
import 'k_button.dart';
import 'k_card.dart';
import 'k_empty_state.dart';

class ModulePlaceholderScreen extends StatelessWidget {
  const ModulePlaceholderScreen({
    super.key,
    required this.title,
    required this.module,
    required this.icon,
    this.primaryActionLabel,
    this.primaryActionRoute,
    this.badgeLabel = 'Scaffold',
    this.showBack = true,
  });

  final String title;
  final String module;
  final IconData icon;
  final String? primaryActionLabel;
  final String? primaryActionRoute;
  final String badgeLabel;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: KAppBar(title: title, showBack: showBack),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          KCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.lightBlue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: AppColors.primaryBlue, size: 24),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(module, style: AppTypography.subtitle),
                          const SizedBox(height: 2),
                          Text(
                            title,
                            style: AppTypography.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    KBadge(label: badgeLabel, type: KBadgeType.draft),
                  ],
                ),
                if (primaryActionLabel != null &&
                    primaryActionRoute != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  KButton(
                    label: primaryActionLabel!,
                    icon: Iconsax.add_circle,
                    onTap: () => context.push(primaryActionRoute!),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          KEmptyState(
            icon: icon,
            title: '$module module',
            subtitle:
                'This screen is routed and ready for the next build layer.',
          ),
        ],
      ),
    );
  }
}
