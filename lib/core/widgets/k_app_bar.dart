import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../app/router/route_guards.dart';
import '../../features/auth/presentation/providers/auth_controller.dart';

class KAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const KAppBar({
    super.key,
    required this.title,
    this.showBack,
    this.actions = const [],
    this.backgroundColor = AppColors.white,
  });

  final String title;
  final bool? showBack;
  final List<Widget> actions;
  final Color backgroundColor;

  @override
  Size get preferredSize => const Size.fromHeight(AppSpacing.appBarHeight + 1);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shouldShowBack = showBack ?? _shouldShowBack(context);

    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderGray)),
      ),
      child: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: backgroundColor,
        surfaceTintColor: backgroundColor,
        leading: shouldShowBack
            ? IconButton(
                tooltip: 'Back',
                icon: const Icon(Iconsax.arrow_left, size: 24),
                color: AppColors.darkNavy,
                onPressed: () => _handleBack(context, ref),
              )
            : null,
        title: Text(title, style: AppTypography.subtitle),
        actions: actions,
      ),
    );
  }

  void _handleBack(BuildContext context, WidgetRef ref) {
    final router = _maybeRouter(context);
    if (router?.canPop() == true) {
      router!.pop();
      return;
    }

    final authState = ref.read(authControllerProvider).state;
    if (router != null && authState.isAuthenticated) {
      final dashboardRoute = authState.user!.role.dashboardRoute;
      final currentPath = router.routeInformationProvider.value.uri.path;
      if (currentPath != dashboardRoute) {
        router.go(dashboardRoute);
        return;
      }
    }

    Navigator.of(context).maybePop();
  }

  bool _shouldShowBack(BuildContext context) {
    final router = _maybeRouter(context);
    if (router?.canPop() == true) return true;

    final path = router?.routeInformationProvider.value.uri.path;
    if (path == null || path.isEmpty) return false;
    return !_rootPaths.contains(path);
  }

  GoRouter? _maybeRouter(BuildContext context) {
    try {
      return GoRouter.of(context);
    } catch (_) {
      return null;
    }
  }
}

const _rootPaths = {
  '/',
  '/onboarding',
  '/login',
  '/register',
  '/forgot-password',
  '/admin',
  '/admin/dashboard',
  '/sales',
  '/sales/dashboard',
  '/client',
  '/client/dashboard',
  '/partner',
  '/partner/dashboard',
  '/team',
  '/team/dashboard',
};
