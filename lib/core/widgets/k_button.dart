import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';

enum KButtonType { primary, secondary, ghost, destructive }

class KButton extends StatelessWidget {
  const KButton({
    super.key,
    required this.label,
    this.onTap,
    this.type = KButtonType.primary,
    this.isLoading = false,
    this.icon,
    this.isFullWidth = true,
  });

  final String label;
  final VoidCallback? onTap;
  final KButtonType type;
  final bool isLoading;
  final IconData? icon;
  final bool isFullWidth;

  bool get _isDisabled => onTap == null || isLoading;

  @override
  Widget build(BuildContext context) {
    final colors = _ButtonColors.fromType(type);
    final contentColor = _isDisabled
        ? colors.foreground.withValues(alpha: 0.5)
        : colors.foreground;

    final child = AnimatedOpacity(
      duration: const Duration(milliseconds: 140),
      opacity: _isDisabled ? 0.5 : 1,
      child: InkWell(
        onTap: _isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
        child: Ink(
          decoration: BoxDecoration(
            color: colors.background,
            borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
            border: colors.border == null
                ? null
                : Border.all(color: colors.border!, width: 1.5),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: type == KButtonType.ghost ? 16 : 20,
              vertical: type == KButtonType.ghost ? 10 : 14,
            ),
            child: Center(
              widthFactor: isFullWidth ? null : 1,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 140),
                child: isLoading
                    ? SizedBox(
                        key: const ValueKey('loading'),
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: contentColor,
                        ),
                      )
                    : Row(
                        key: const ValueKey('content'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null) ...[
                            Icon(icon, size: 18, color: contentColor),
                            const SizedBox(width: AppSpacing.xs),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body.copyWith(
                                color: contentColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );

    return Material(
      color: Colors.transparent,
      child: isFullWidth
          ? SizedBox(width: double.infinity, child: child)
          : child,
    );
  }
}

class _ButtonColors {
  const _ButtonColors({
    required this.background,
    required this.foreground,
    this.border,
  });

  final Color background;
  final Color foreground;
  final Color? border;

  factory _ButtonColors.fromType(KButtonType type) {
    return switch (type) {
      KButtonType.primary => const _ButtonColors(
        background: AppColors.primaryBlue,
        foreground: AppColors.white,
      ),
      KButtonType.secondary => const _ButtonColors(
        background: Colors.transparent,
        foreground: AppColors.primaryBlue,
        border: AppColors.primaryBlue,
      ),
      KButtonType.ghost => const _ButtonColors(
        background: AppColors.lightBlue,
        foreground: AppColors.primaryBlue,
      ),
      KButtonType.destructive => const _ButtonColors(
        background: Colors.transparent,
        foreground: AppColors.errorRed,
        border: AppColors.errorRed,
      ),
    };
  }
}
