import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';

class KSearchBar extends StatefulWidget {
  const KSearchBar({
    super.key,
    required this.hint,
    this.onChanged,
    this.onClear,
  });

  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  @override
  State<KSearchBar> createState() => _KSearchBarState();
}

class _KSearchBarState extends State<KSearchBar> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: (value) {
        setState(() {});
        widget.onChanged?.call(value);
      },
      style: AppTypography.body,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(
          Iconsax.search_normal,
          size: 18,
          color: AppColors.mediumGray,
        ),
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                icon: const Icon(
                  Iconsax.close_circle,
                  size: 18,
                  color: AppColors.mediumGray,
                ),
                onPressed: () {
                  _controller.clear();
                  setState(() {});
                  widget.onChanged?.call('');
                  widget.onClear?.call();
                },
              ),
      ),
    );
  }
}
