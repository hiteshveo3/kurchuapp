import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';

class KTextField extends StatelessWidget {
  const KTextField({
    super.key,
    required this.label,
    this.hint,
    this.controller,
    this.validator,
    this.leadingIcon,
    this.trailingIcon,
    this.obscureText = false,
    this.maxLines = 1,
    this.keyboardType,
    this.onChanged,
  });

  final String label;
  final String? hint;
  final TextEditingController? controller;
  final FormFieldValidator<String>? validator;
  final IconData? leadingIcon;
  final Widget? trailingIcon;
  final bool obscureText;
  final int maxLines;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          controller: controller,
          validator: validator,
          obscureText: obscureText,
          maxLines: obscureText ? 1 : maxLines,
          keyboardType: keyboardType,
          onChanged: onChanged,
          style: AppTypography.body,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: leadingIcon == null
                ? null
                : Padding(
                    padding: EdgeInsets.only(top: maxLines > 1 ? 14 : 0),
                    child: Align(
                      alignment: maxLines > 1
                          ? Alignment.topCenter
                          : Alignment.center,
                      widthFactor: 1,
                      heightFactor: maxLines > 1 ? 1 : null,
                      child: Icon(
                        leadingIcon,
                        size: 18,
                        color: AppColors.mediumGray,
                      ),
                    ),
                  ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 44,
              minHeight: 48,
            ),
            suffixIcon: trailingIcon,
            errorStyle: AppTypography.caption.copyWith(
              color: AppColors.errorRed,
            ),
          ),
        ),
      ],
    );
  }
}
