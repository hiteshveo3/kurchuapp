import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

class KShimmer extends StatelessWidget {
  const KShimmer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.borderGray,
      highlightColor: AppColors.lightGray,
      child: child,
    );
  }

  static Widget leadCard() => const _SkeletonCard(lines: 4);

  static Widget projectCard() => const _SkeletonCard(lines: 5);

  static Widget invoiceCard() => const _SkeletonCard(lines: 3);

  static Widget messageCard() =>
      const _SkeletonCard(lines: 2, leadingCircle: true);
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.lines, this.leadingCircle = false});

  final int lines;
  final bool leadingCircle;

  @override
  Widget build(BuildContext context) {
    return KShimmer(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          border: Border.all(color: AppColors.borderGray),
        ),
        child: Row(
          children: [
            if (leadingCircle) ...[
              const _SkeletonBlock(width: 40, height: 40, radius: 20),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(lines, (index) {
                  return Padding(
                    padding: EdgeInsets.only(
                      top: index == 0 ? 0 : AppSpacing.xs,
                    ),
                    child: _SkeletonBlock(
                      width: index == lines - 1 ? 120 : double.infinity,
                      height: index == 0 ? 16 : 12,
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonBlock extends StatelessWidget {
  const _SkeletonBlock({
    required this.width,
    required this.height,
    this.radius = 8,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
