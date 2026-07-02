import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../services/offline_sync_service.dart';

class KNetworkStatusShell extends StatefulWidget {
  const KNetworkStatusShell({super.key, required this.child});

  final Widget child;

  @override
  State<KNetworkStatusShell> createState() => _KNetworkStatusShellState();
}

class _KNetworkStatusShellState extends State<KNetworkStatusShell>
    with WidgetsBindingObserver {
  bool? _isOnline;
  bool _isChecking = false;
  int _pendingCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkConnection());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkConnection();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: widget.child),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: _isOnline == false
              ? _OfflineBanner(
                  key: const ValueKey('offline-banner'),
                  isChecking: _isChecking,
                  pendingCount: _pendingCount,
                  onRetry: _checkConnection,
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Future<void> _checkConnection() async {
    if (_isChecking) return;
    setState(() => _isChecking = true);

    final pendingBefore = await OfflineSyncService.instance.pendingCount();
    final isOnline = await _hasNetwork();
    var pendingAfter = pendingBefore;

    if (isOnline && pendingBefore > 0) {
      try {
        await OfflineSyncService.instance.drainPendingToSupabase();
        pendingAfter = await OfflineSyncService.instance.pendingCount();
      } catch (_) {
        pendingAfter = pendingBefore;
      }
    }

    if (!mounted) return;
    setState(() {
      _isOnline = isOnline;
      _isChecking = false;
      _pendingCount = pendingAfter;
    });
  }

  Future<bool> _hasNetwork() async {
    try {
      final addresses = await InternetAddress.lookup(
        'example.com',
      ).timeout(const Duration(seconds: 2));
      return addresses.any((address) => address.rawAddress.isNotEmpty);
    } catch (_) {
      return false;
    }
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({
    super.key,
    required this.isChecking,
    required this.pendingCount,
    required this.onRetry,
  });

  final bool isChecking;
  final int pendingCount;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.warningBackground,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.borderGray)),
        ),
        child: Row(
          children: [
            const Icon(
              Iconsax.warning_2,
              size: 18,
              color: AppColors.warningText,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                pendingCount > 0
                    ? 'Offline mode. $pendingCount pending action${pendingCount == 1 ? '' : 's'} will sync later.'
                    : 'Offline mode. Saved data stays available.',
                style: AppTypography.caption.copyWith(
                  color: AppColors.warningText,
                ),
              ),
            ),
            if (isChecking)
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              TextButton(
                onPressed: onRetry,
                child: Text(
                  'Retry',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.warningText,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
