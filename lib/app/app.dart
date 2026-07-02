import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/providers/realtime_providers.dart';
import '../core/services/notification_service.dart';
import '../core/widgets/k_network_status_shell.dart';
import '../features/auth/presentation/providers/auth_controller.dart';
import '../features/settings/domain/settings_models.dart';
import '../features/settings/presentation/providers/settings_providers.dart';
import 'router/app_router.dart';
import 'router/route_guards.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';

class KurchuApp extends ConsumerWidget {
  const KurchuApp({super.key, this.enableNetworkBanner = true});

  final bool enableNetworkBanner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final appSettings = ref
        .watch(appSettingsProvider)
        .maybeWhen(
          data: (settings) => settings,
          orElse: () => AppSettings.defaults,
        );
    ref.watch(appRealtimeProvider);

    return MaterialApp.router(
      title: 'Kurchu',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(
        primary: _primaryForPalette(appSettings.palette),
        secondary: _secondaryForPalette(appSettings.palette),
      ),
      darkTheme: AppTheme.dark(
        primary: _primaryForPalette(appSettings.palette),
        secondary: _secondaryForPalette(appSettings.palette),
      ),
      themeMode: _themeMode(appSettings.theme),
      routerConfig: router,
      builder: (context, child) {
        final shell = _NotificationRouteListener(
          router: router,
          child: _KurchuBackScope(
            router: router,
            child: child ?? const SizedBox.shrink(),
          ),
        );

        return SafeArea(
          top: false,
          bottom: true,
          maintainBottomViewPadding: true,
          child: enableNetworkBanner
              ? KNetworkStatusShell(child: shell)
              : shell,
        );
      },
    );
  }

  ThemeMode _themeMode(String value) {
    return switch (value) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }

  Color _primaryForPalette(String value) {
    return switch (value) {
      'emerald' => AppColors.successGreen,
      'royal' => AppColors.infoPurple,
      'graphite' => AppColors.darkNavy,
      _ => AppColors.primaryBlue,
    };
  }

  Color _secondaryForPalette(String value) {
    return switch (value) {
      'emerald' => AppColors.primaryBlue,
      'royal' => AppColors.successGreen,
      'graphite' => AppColors.warningAmber,
      _ => AppColors.infoPurple,
    };
  }
}

class _NotificationRouteListener extends StatefulWidget {
  const _NotificationRouteListener({required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  State<_NotificationRouteListener> createState() =>
      _NotificationRouteListenerState();
}

class _NotificationRouteListenerState
    extends State<_NotificationRouteListener> {
  @override
  void initState() {
    super.initState();
    NotificationService.routeNotifier.addListener(_openPendingRoute);
  }

  @override
  void dispose() {
    NotificationService.routeNotifier.removeListener(_openPendingRoute);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;

  void _openPendingRoute() {
    final route = NotificationService.routeNotifier.value;
    if (route == null || route.isEmpty) return;

    final currentPath = widget.router.routeInformationProvider.value.uri.path;
    if (currentPath != route) widget.router.go(route);
    NotificationService.clearPendingRoute();
  }
}

class _KurchuBackScope extends ConsumerStatefulWidget {
  const _KurchuBackScope({required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<_KurchuBackScope> createState() => _KurchuBackScopeState();
}

class _KurchuBackScopeState extends ConsumerState<_KurchuBackScope>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() => _handleBack();

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: widget.child,
    );
  }

  Future<bool> _handleBack() async {
    if (widget.router.canPop()) {
      widget.router.pop();
      return true;
    }

    final authState = ref.read(authControllerProvider).state;
    if (!authState.isAuthenticated) return false;

    final dashboardRoute = authState.user!.role.dashboardRoute;
    final currentPath = widget.router.routeInformationProvider.value.uri.path;
    if (currentPath != dashboardRoute) widget.router.go(dashboardRoute);

    return true;
  }
}
