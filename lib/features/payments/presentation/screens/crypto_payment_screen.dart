import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../data/crypto_payment_repository.dart';
import '../providers/crypto_payment_providers.dart';
import '../providers/invoice_providers.dart';

class CryptoPaymentScreen extends ConsumerStatefulWidget {
  const CryptoPaymentScreen({super.key, required this.invoiceId});

  final String invoiceId;

  @override
  ConsumerState<CryptoPaymentScreen> createState() =>
      _CryptoPaymentScreenState();
}

class _CryptoPaymentScreenState extends ConsumerState<CryptoPaymentScreen>
    with WidgetsBindingObserver {
  CryptoPaymentSession? _session;
  CryptoPaymentStatus? _status;
  Timer? _pollTimer;
  bool _isCreating = false;
  bool _isOpening = false;
  bool _isRefreshing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadStatus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _status?.isTerminal != true) {
      unawaited(_loadStatus(verifyWithProvider: true, silent: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const KAppBar(title: 'Crypto Payment', showBack: true),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          KCard(
            accentColor: AppColors.primaryBlue,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const _PaymentIcon(icon: Iconsax.bitcoin_card),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('NOWPayments', style: AppTypography.subtitle),
                          const SizedBox(height: 2),
                          Text(
                            'Invoice ${_shortInvoiceId(widget.invoiceId)}',
                            style: AppTypography.caption,
                          ),
                        ],
                      ),
                    ),
                    const KBadge(label: 'Crypto', type: KBadgeType.info),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                _InfoRow(
                  icon: Iconsax.money_tick,
                  label: 'Payment coin',
                  value:
                      (_status?.payCurrency ?? _session?.payCurrency)
                          ?.toUpperCase() ??
                      'USDT TRC20',
                ),
                if ((_status?.priceAmount ?? _session?.priceAmount) !=
                    null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  _InfoRow(
                    icon: Iconsax.receipt_item,
                    label: 'Amount due',
                    value:
                        '${(_status?.priceAmount ?? _session?.priceAmount)!.toStringAsFixed(2)} '
                        '${(_status?.priceCurrency ?? _session?.priceCurrency ?? '').toUpperCase()}',
                  ),
                ],
                if (_session?.estimatedPayAmount != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  _InfoRow(
                    icon: Iconsax.convert_card,
                    label: 'Estimated crypto',
                    value:
                        '${_session!.estimatedPayAmount} '
                        '${(_session!.payCurrency ?? '').toUpperCase()}',
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                _InfoRow(
                  icon: Iconsax.shield_tick,
                  label: 'Fee',
                  value:
                      'Customer pays ${(_status?.feePercent ?? _session?.feePercent ?? 1).toStringAsFixed(0)}%',
                ),
                const SizedBox(height: AppSpacing.lg),
                KButton(
                  label: _status?.status == 'refunded'
                      ? 'Payment Refunded'
                      : _status?.isPaid == true
                      ? 'Payment Confirmed'
                      : _checkoutUrl == null
                      ? 'Create Secure Checkout'
                      : 'Pay in App',
                  icon: _status?.isPaid == true
                      ? Iconsax.tick_circle
                      : _checkoutUrl == null
                      ? Iconsax.link
                      : Iconsax.card_pos,
                  isLoading: _isCreating || _isOpening,
                  onTap:
                      _status?.isPaid == true || _status?.status == 'refunded'
                      ? null
                      : _checkoutUrl == null
                      ? _createCheckout
                      : _openCheckout,
                ),
                if (_checkoutUrl != null && _status?.isPaid != true) ...[
                  const SizedBox(height: AppSpacing.sm),
                  KButton(
                    label: 'Copy Checkout Link',
                    icon: Iconsax.copy,
                    type: KButtonType.ghost,
                    onTap: _copyCheckoutLink,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_error != null) _PaymentStatusCard.error(message: _error!),
          if (_status != null || _session != null) ...[
            _PaymentStatusCard.payment(
              status: _status,
              paymentSession: _session,
            ),
            const SizedBox(height: AppSpacing.md),
            KButton(
              label: _status?.isPaid == true
                  ? 'Back to Invoice'
                  : 'Refresh Payment Status',
              icon: _status?.isPaid == true
                  ? Iconsax.receipt_2
                  : Iconsax.refresh,
              type: KButtonType.secondary,
              isLoading: _isRefreshing,
              onTap: _status?.isPaid == true
                  ? () => context.go('/invoices/${widget.invoiceId}')
                  : () => _loadStatus(verifyWithProvider: true),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _createCheckout() async {
    setState(() {
      _isCreating = true;
      _error = null;
    });

    try {
      final repository = ref.read(cryptoPaymentRepositoryProvider);
      final session = await repository.createNowPaymentsInvoice(
        invoiceId: widget.invoiceId,
      );
      if (!mounted) return;
      setState(() => _session = session);
      await _loadStatus(silent: true);
      await _openCheckout(session);
    } on CryptoPaymentException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  Future<void> _openCheckout([CryptoPaymentSession? session]) async {
    final checkoutUrl = session?.invoiceUrl ?? _checkoutUrl;
    if (checkoutUrl == null || checkoutUrl.isEmpty) return;

    setState(() {
      _isOpening = true;
      _error = null;
    });

    try {
      final uri = Uri.parse(checkoutUrl);
      var opened = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
      if (!opened) {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!opened && mounted) {
        setState(() => _error = 'Checkout link could not be opened.');
      }
    } finally {
      if (mounted) setState(() => _isOpening = false);
    }
  }

  Future<void> _copyCheckoutLink() async {
    final checkoutUrl = _checkoutUrl;
    if (checkoutUrl == null) return;

    await Clipboard.setData(ClipboardData(text: checkoutUrl));
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Checkout link copied',
          style: AppTypography.body.copyWith(color: AppColors.white),
        ),
      ),
    );
  }

  String? get _checkoutUrl {
    if (_status?.status == 'failed' || _status?.status == 'expired') {
      return null;
    }
    return _status?.invoiceUrl ?? _session?.invoiceUrl;
  }

  Future<void> _loadStatus({
    bool verifyWithProvider = false,
    bool silent = false,
  }) async {
    if (_isRefreshing || !mounted) return;
    if (!silent) {
      setState(() {
        _isRefreshing = true;
        _error = null;
      });
    } else {
      _isRefreshing = true;
    }

    try {
      final repository = ref.read(cryptoPaymentRepositoryProvider);
      final status = verifyWithProvider
          ? await repository.refreshPaymentStatus(widget.invoiceId)
          : await repository.getPaymentStatus(widget.invoiceId);
      if (!mounted) return;
      setState(() => _status = status);
      if (status?.isPaid == true) {
        _pollTimer?.cancel();
        ref.invalidate(invoiceBundleProvider(widget.invoiceId));
        ref.invalidate(invoicesProvider);
      } else if (status != null) {
        _startPolling();
      }
    } on CryptoPaymentException catch (error) {
      if (!mounted || silent) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  void _startPolling() {
    if (_pollTimer?.isActive == true) return;
    _pollTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_status?.isTerminal == true) {
        _pollTimer?.cancel();
        return;
      }
      unawaited(_loadStatus(silent: true));
    });
  }
}

class PaymentResultScreen extends StatelessWidget {
  const PaymentResultScreen.success({super.key, this.invoiceId})
    : title = 'Payment Submitted',
      icon = Iconsax.tick_circle,
      color = AppColors.successGreen,
      message = 'We are verifying the blockchain payment securely.';

  const PaymentResultScreen.cancel({super.key, this.invoiceId})
    : title = 'Payment Cancelled',
      icon = Iconsax.close_circle,
      color = AppColors.errorRed,
      message = 'The invoice is still available if the client wants to retry.';

  final String title;
  final IconData icon;
  final Color color;
  final String message;
  final String? invoiceId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: KAppBar(title: title, showBack: true),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          KCard(
            accentColor: color,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 32, color: color),
                const SizedBox(height: AppSpacing.md),
                Text(title, style: AppTypography.title),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  message,
                  style: AppTypography.body.copyWith(
                    color: AppColors.mediumGray,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                KButton(
                  label: invoiceId == null ? 'Open Invoices' : 'Check Invoice',
                  icon: Iconsax.receipt_2,
                  onTap: () => context.go(
                    invoiceId == null ? '/invoices' : '/invoices/$invoiceId',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentStatusCard extends StatelessWidget {
  _PaymentStatusCard.payment({
    CryptoPaymentStatus? status,
    CryptoPaymentSession? paymentSession,
  }) : icon = status?.isPaid == true
           ? Iconsax.tick_circle
           : status?.isTerminal == true
           ? Iconsax.close_circle
           : Iconsax.timer_start,
       color = status?.isPaid == true
           ? AppColors.successGreen
           : status?.isTerminal == true
           ? AppColors.errorRed
           : AppColors.warningAmber,
       title = _paymentStatusTitle(status?.status ?? paymentSession?.status),
       message = _paymentStatusMessage(status),
       isTestMode =
           status?.isTestMode == true || paymentSession?.isTestMode == true;

  const _PaymentStatusCard.error({required this.message})
    : icon = Iconsax.close_circle,
      color = AppColors.errorRed,
      title = 'Payment Error',
      isTestMode = false;

  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final bool isTestMode;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: color,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(title, style: AppTypography.subtitle)),
                    if (isTestMode)
                      const KBadge(label: 'Test', type: KBadgeType.draft),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: AppTypography.caption,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _paymentStatusTitle(String? status) {
  return switch (status?.toLowerCase()) {
    'confirmed' || 'finished' => 'Payment Confirmed',
    'failed' => 'Payment Failed',
    'expired' => 'Checkout Expired',
    'refunded' => 'Payment Refunded',
    'partially_paid' => 'Partial Payment Received',
    'confirming' => 'Confirming Payment',
    'waiting' => 'Waiting for Payment',
    _ => 'Secure Checkout Ready',
  };
}

String _paymentStatusMessage(CryptoPaymentStatus? status) {
  if (status == null) return 'Open checkout to complete the payment.';
  if (status.refreshDelayed) {
    return 'Latest provider check is delayed. Saved status: ${status.status}.';
  }
  return switch (status.status) {
    'confirmed' ||
    'finished' => 'NOWPayments verified the payment. The invoice is paid.',
    'failed' => 'The provider marked this payment as failed. You can retry.',
    'expired' => 'This checkout expired. Create a new secure checkout.',
    'refunded' => 'The provider reports that this payment was refunded.',
    'partially_paid' =>
      'A partial amount arrived. Complete the remaining amount in checkout.',
    'confirming' =>
      'Payment received and waiting for blockchain confirmations.',
    'waiting' => 'Waiting for the blockchain payment to arrive.',
    _ => 'Status: ${status.status.replaceAll('_', ' ')}',
  };
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primaryBlue),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(label, style: AppTypography.caption)),
        Text(value, style: AppTypography.body),
      ],
    );
  }
}

class _PaymentIcon extends StatelessWidget {
  const _PaymentIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.lightBlue,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: AppColors.primaryBlue, size: 24),
    );
  }
}

String _shortInvoiceId(String invoiceId) {
  if (invoiceId.length <= 8) return invoiceId;
  return invoiceId.substring(0, 8);
}
