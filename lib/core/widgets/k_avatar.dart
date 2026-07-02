import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';

enum KAvatarSize {
  small(28),
  medium(40),
  large(56);

  const KAvatarSize(this.value);
  final double value;
}

class KAvatar extends StatelessWidget {
  const KAvatar({
    super.key,
    this.imageUrl,
    required this.initials,
    this.size = KAvatarSize.medium,
    this.backgroundColor = AppColors.lightBlue,
  });

  final String? imageUrl;
  final String initials;
  final KAvatarSize size;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final dimension = size.value;

    return ClipOval(
      child: SizedBox.square(
        dimension: dimension,
        child: imageUrl == null || imageUrl!.isEmpty
            ? _Initials(initials: initials, backgroundColor: backgroundColor)
            : CachedNetworkImage(
                imageUrl: imageUrl!,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => _Initials(
                  initials: initials,
                  backgroundColor: backgroundColor,
                ),
                placeholder: (_, _) => _Initials(
                  initials: initials,
                  backgroundColor: backgroundColor,
                ),
              ),
      ),
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials({required this.initials, required this.backgroundColor});

  final String initials;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: backgroundColor),
      child: Center(
        child: Text(
          initials.toUpperCase(),
          style: AppTypography.caption.copyWith(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
