import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_bottom_sheet.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_search_bar.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../../../core/widgets/k_text_field.dart';
import '../../domain/referral_models.dart';
import '../providers/referral_providers.dart';

class ReferralDashboardScreen extends ConsumerWidget {
  const ReferralDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(referralOverviewProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Referrals', showBack: true),
      body: overview.when(
        data: (data) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(referralOverviewProvider),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _ReferralLinkPreview(code: data.code),
              const SizedBox(height: AppSpacing.md),
              _ReferralStats(code: data.code),
              const SizedBox(height: AppSpacing.md),
              _WalletSummary(wallet: data.wallet),
              const SizedBox(height: AppSpacing.md),
              _ReferralSectionHeader(
                title: 'Recent Referrals',
                actionLabel: 'View Leads',
                actionRoute: '/referrals/leads',
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final lead in data.leads.take(3)) ...[
                _ReferredLeadCard(lead: lead),
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.sm),
              _ReferralSectionHeader(
                title: 'Recent Commissions',
                actionLabel: 'Wallet',
                actionRoute: '/referrals/wallet',
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final transaction in data.transactions.take(3)) ...[
                _CommissionRow(transaction: transaction),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ),
        ),
        loading: () => const _ReferralLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Referral dashboard could not load',
          onRetry: () => ref.invalidate(referralOverviewProvider),
        ),
      ),
    );
  }
}

class ReferralLinkScreen extends ConsumerWidget {
  const ReferralLinkScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(referralCodeProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Referral Link', showBack: true),
      body: code.when(
        data: (item) => ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            KCard(
              accentColor: AppColors.primaryBlue,
              child: Column(
                children: [
                  QrImageView(
                    data: item.link,
                    version: QrVersions.auto,
                    size: 210,
                    backgroundColor: AppColors.white,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(item.code, style: AppTypography.display),
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.lightGray,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.controlRadius,
                      ),
                    ),
                    child: Text(
                      item.link,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: KButton(
                          label: 'Copy',
                          icon: Iconsax.copy,
                          type: KButtonType.ghost,
                          onTap: () => _copyLink(context, item.link),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: KButton(
                          label: 'Share',
                          icon: Iconsax.send_2,
                          onTap: () => SharePlus.instance.share(
                            ShareParams(text: item.link),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _ClickStats(code: item),
          ],
        ),
        loading: () => const _ReferralLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Referral link could not load',
          onRetry: () => ref.invalidate(referralCodeProvider),
        ),
      ),
    );
  }

  Future<void> _copyLink(BuildContext context, String link) async {
    await Clipboard.setData(ClipboardData(text: link));
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Referral link copied')));
  }
}

class ReferredLeadsScreen extends ConsumerStatefulWidget {
  const ReferredLeadsScreen({super.key});

  @override
  ConsumerState<ReferredLeadsScreen> createState() =>
      _ReferredLeadsScreenState();
}

class _ReferredLeadsScreenState extends ConsumerState<ReferredLeadsScreen> {
  var _filter = 'all';
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final leads = ref.watch(referredLeadsProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Referred Leads', showBack: true),
      body: leads.when(
        data: (items) {
          final filtered = _filterLeads(items);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(referredLeadsProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KSearchBar(
                  hint: 'Search referred businesses',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: AppSpacing.sm),
                _LeadFilter(
                  value: _filter,
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  const KEmptyState(
                    icon: Iconsax.profile_2user,
                    title: 'No referrals found',
                    subtitle: 'Share your link to bring in new leads.',
                  )
                else
                  for (final lead in filtered) ...[
                    _ReferredLeadCard(lead: lead),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _ReferralLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Referred leads could not load',
          onRetry: () => ref.invalidate(referredLeadsProvider),
        ),
      ),
    );
  }

  List<ReferredLead> _filterLeads(List<ReferredLead> leads) {
    final normalizedQuery = _query.trim().toLowerCase();
    return leads.where((lead) {
      final filterMatches = _filter == 'all' || lead.status == _filter;
      final queryMatches =
          normalizedQuery.isEmpty ||
          lead.displayName.toLowerCase().contains(normalizedQuery) ||
          lead.serviceInterest.toLowerCase().contains(normalizedQuery);
      return filterMatches && queryMatches;
    }).toList();
  }
}

class CommissionWalletScreen extends ConsumerWidget {
  const CommissionWalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(commissionWalletProvider);
    final transactions = ref.watch(commissionTransactionsProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Commission Wallet', showBack: true),
      body: wallet.when(
        data: (item) => ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            _WalletSummary(wallet: item, showWithdrawButton: true),
            const SizedBox(height: AppSpacing.md),
            Text('Transaction History', style: AppTypography.subtitle),
            const SizedBox(height: AppSpacing.sm),
            transactions.when(
              data: (items) => items.isEmpty
                  ? const KEmptyState(
                      icon: Iconsax.wallet,
                      title: 'No commissions yet',
                      subtitle: 'Converted referrals will appear here.',
                    )
                  : Column(
                      children: [
                        for (final transaction in items) ...[
                          _CommissionRow(transaction: transaction),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                      ],
                    ),
              loading: () => const _ReferralLoadingList(),
              error: (_, _) => KErrorState(
                message: 'Transactions could not load',
                onRetry: () => ref.invalidate(commissionTransactionsProvider),
              ),
            ),
          ],
        ),
        loading: () => const _ReferralLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Wallet could not load',
          onRetry: () => ref.invalidate(commissionWalletProvider),
        ),
      ),
    );
  }
}

class WithdrawalRequestScreen extends ConsumerStatefulWidget {
  const WithdrawalRequestScreen({super.key});

  @override
  ConsumerState<WithdrawalRequestScreen> createState() =>
      _WithdrawalRequestScreenState();
}

class _WithdrawalRequestScreenState
    extends ConsumerState<WithdrawalRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _detailsController = TextEditingController();
  final _notesController = TextEditingController();
  var _method = 'wise';
  var _isSaving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _detailsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(commissionWalletProvider);
    final withdrawals = ref.watch(withdrawalRequestsProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Withdrawal Request', showBack: true),
      body: wallet.when(
        data: (item) => Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              KCard(
                accentColor: AppColors.successGreen,
                child: Row(
                  children: [
                    const Icon(
                      Iconsax.wallet,
                      color: AppColors.successGreen,
                      size: 24,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Available Balance',
                            style: AppTypography.caption,
                          ),
                          Text(
                            _money(item.availableBalance, item.currency),
                            style: AppTypography.title,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              KTextField(
                label: 'Amount',
                hint: '0',
                controller: _amountController,
                leadingIcon: Iconsax.money_recive,
                keyboardType: TextInputType.number,
                validator: (value) => _validateAmount(value, item),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Payment Method', style: AppTypography.caption),
              const SizedBox(height: AppSpacing.xs),
              _WithdrawalMethodSelector(
                value: _method,
                onChanged: (value) => setState(() => _method = value),
              ),
              const SizedBox(height: AppSpacing.md),
              KTextField(
                label: _detailsLabel(_method),
                hint: _detailsHint(_method),
                controller: _detailsController,
                leadingIcon: Iconsax.document_text,
                maxLines: 3,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Details are required'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              KTextField(
                label: 'Notes',
                hint: 'Optional',
                controller: _notesController,
                leadingIcon: Iconsax.note,
                maxLines: 3,
              ),
              const SizedBox(height: AppSpacing.xl),
              KButton(
                label: 'Submit Request',
                icon: Iconsax.send_2,
                isLoading: _isSaving,
                onTap: _isSaving ? null : () => _confirmAndSubmit(item),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text('Withdrawal History', style: AppTypography.subtitle),
              const SizedBox(height: AppSpacing.sm),
              withdrawals.when(
                data: (items) => items.isEmpty
                    ? const KEmptyState(
                        icon: Iconsax.money_recive,
                        title: 'No withdrawals yet',
                        subtitle: 'Requests will show here.',
                      )
                    : Column(
                        children: [
                          for (final request in items) ...[
                            _WithdrawalRow(request: request),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                        ],
                      ),
                loading: () => const _ReferralLoadingList(),
                error: (_, _) => KErrorState(
                  message: 'Withdrawal history could not load',
                  onRetry: () => ref.invalidate(withdrawalRequestsProvider),
                ),
              ),
            ],
          ),
        ),
        loading: () => const _ReferralLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Wallet could not load',
          onRetry: () => ref.invalidate(commissionWalletProvider),
        ),
      ),
    );
  }

  String? _validateAmount(String? value, CommissionWallet wallet) {
    final required = value == null || value.trim().isEmpty;
    if (required) return 'Amount is required';
    final amount = num.tryParse(value.trim());
    if (amount == null || amount <= 0) return 'Enter a valid amount';
    if (amount > wallet.availableBalance) return 'Amount exceeds balance';
    return null;
  }

  Future<void> _confirmAndSubmit(CommissionWallet wallet) async {
    if (!_formKey.currentState!.validate()) return;

    final confirmed = await showKBottomSheet<bool>(
      context: context,
      title: 'Confirm Withdrawal',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Withdrawals are reviewed within 48 hours.',
            style: AppTypography.body,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: KButton(
                  label: 'Cancel',
                  type: KButtonType.ghost,
                  onTap: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: KButton(
                  label: 'Confirm',
                  icon: Iconsax.tick_circle,
                  onTap: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await _submit(wallet);
  }

  Future<void> _submit(CommissionWallet wallet) async {
    setState(() => _isSaving = true);
    try {
      await ref
          .read(referralsRepositoryProvider)
          .submitWithdrawal(
            WithdrawalDraft(
              amount: num.parse(_amountController.text.trim()),
              currency: wallet.currency,
              paymentMethod: _method,
              accountDetails: _detailsController.text,
              notes: _notesController.text,
            ),
          );
      ref.invalidate(commissionWalletProvider);
      ref.invalidate(withdrawalRequestsProvider);
      ref.invalidate(referralOverviewProvider);
      _amountController.clear();
      _detailsController.clear();
      _notesController.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Withdrawal request submitted')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Withdrawal request could not be sent')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _ReferralLinkPreview extends StatelessWidget {
  const _ReferralLinkPreview({required this.code});

  final ReferralCode code;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.primaryBlue,
      child: Row(
        children: [
          QrImageView(
            data: code.link,
            version: QrVersions.auto,
            size: 72,
            backgroundColor: AppColors.white,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your Referral Link', style: AppTypography.caption),
                const SizedBox(height: 2),
                Text(
                  code.link,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body,
                ),
                const SizedBox(height: AppSpacing.sm),
                KButton(
                  label: 'Open Link Tools',
                  icon: Iconsax.share,
                  type: KButtonType.ghost,
                  isFullWidth: false,
                  onTap: () => context.push('/referrals/link'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReferralStats extends StatelessWidget {
  const _ReferralStats({required this.code});

  final ReferralCode code;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpacing.sm,
      crossAxisSpacing: AppSpacing.sm,
      childAspectRatio: 1.28,
      children: [
        _StatTile(
          label: 'Clicks',
          value: '${code.totalClicks}',
          caption: '${code.todayClicks} today',
          icon: Iconsax.mouse_circle,
          color: AppColors.primaryBlue,
        ),
        _StatTile(
          label: 'Leads',
          value: '${code.totalLeads}',
          caption: '${code.weekClicks} clicks this week',
          icon: Iconsax.profile_2user,
          color: AppColors.infoPurple,
        ),
        _StatTile(
          label: 'Conversions',
          value: '${code.totalConversions}',
          caption: '${(code.conversionRate * 100).toStringAsFixed(1)}%',
          icon: Iconsax.tick_circle,
          color: AppColors.successGreen,
        ),
        _StatTile(
          label: 'Code',
          value: code.code,
          caption: code.isActive ? 'Active' : 'Paused',
          icon: Iconsax.share,
          color: AppColors.warningAmber,
        ),
      ],
    );
  }
}

class _ClickStats extends StatelessWidget {
  const _ClickStats({required this.code});

  final ReferralCode code;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _SmallStat(
            label: 'Today',
            value: '${code.todayClicks}',
            color: AppColors.primaryBlue,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SmallStat(
            label: 'This Week',
            value: '${code.weekClicks}',
            color: AppColors.infoPurple,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SmallStat(
            label: 'All Time',
            value: '${code.totalClicks}',
            color: AppColors.successGreen,
          ),
        ),
      ],
    );
  }
}

class _WalletSummary extends StatelessWidget {
  const _WalletSummary({required this.wallet, this.showWithdrawButton = false});

  final CommissionWallet wallet;
  final bool showWithdrawButton;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.successGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Iconsax.wallet,
                size: 24,
                color: AppColors.successGreen,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('Commission Wallet', style: AppTypography.subtitle),
              ),
              KBadge(label: wallet.currency, type: KBadgeType.success),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            _money(wallet.availableBalance, wallet.currency),
            style: AppTypography.display,
          ),
          Text('Available Balance', style: AppTypography.caption),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _WalletFigure(
                  label: 'Earned',
                  value: _money(wallet.totalEarned, wallet.currency),
                ),
              ),
              Expanded(
                child: _WalletFigure(
                  label: 'Pending',
                  value: _money(wallet.pendingAmount, wallet.currency),
                ),
              ),
              Expanded(
                child: _WalletFigure(
                  label: 'Paid',
                  value: _money(wallet.totalWithdrawn, wallet.currency),
                ),
              ),
            ],
          ),
          if (showWithdrawButton) ...[
            const SizedBox(height: AppSpacing.md),
            KButton(
              label: 'Request Withdrawal',
              icon: Iconsax.money_recive,
              onTap: () => context.push('/referrals/withdraw'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReferredLeadCard extends StatelessWidget {
  const _ReferredLeadCard({required this.lead});

  final ReferredLead lead;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.lightBlue,
                  borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                ),
                child: Center(
                  child: Text(
                    _initials(lead.displayName),
                    style: AppTypography.caption.copyWith(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lead.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.subtitle,
                    ),
                    Text(
                      lead.serviceInterest,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              KBadge(
                label: referralStatusLabel(lead.status),
                type: lead.statusBadge,
              ),
              KBadge(
                label: commissionStatusLabel(lead.commissionStatus),
                type: lead.commissionBadge,
              ),
              KBadge(
                label: DateFormat('MMM d').format(lead.createdAt),
                type: KBadgeType.draft,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CommissionRow extends StatelessWidget {
  const _CommissionRow({required this.transaction});

  final CommissionTransaction transaction;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.successBackground,
              borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
            ),
            child: const Icon(
              Iconsax.money_recive,
              color: AppColors.successText,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.referralName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body,
                ),
                Text(
                  DateFormat('MMM d, y').format(transaction.createdAt),
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _money(transaction.amount, transaction.currency),
                style: AppTypography.subtitle,
              ),
              KBadge(
                label: commissionStatusLabel(transaction.status),
                type: transaction.statusBadge,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WithdrawalRow extends StatelessWidget {
  const _WithdrawalRow({required this.request});

  final WithdrawalRequest request;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          const Icon(Iconsax.money_recive, color: AppColors.mediumGray),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  withdrawalMethodLabel(request.paymentMethod),
                  style: AppTypography.body,
                ),
                Text(
                  DateFormat('MMM d, y').format(request.createdAt),
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _money(request.amount, request.currency),
                style: AppTypography.subtitle,
              ),
              KBadge(
                label: referralStatusLabel(request.status),
                type: request.statusBadge,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReferralSectionHeader extends StatelessWidget {
  const _ReferralSectionHeader({
    required this.title,
    required this.actionLabel,
    required this.actionRoute,
  });

  final String title;
  final String actionLabel;
  final String actionRoute;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: AppTypography.subtitle)),
        KButton(
          label: actionLabel,
          type: KButtonType.ghost,
          isFullWidth: false,
          onTap: () => context.push(actionRoute),
        ),
      ],
    );
  }
}

class _LeadFilter extends StatelessWidget {
  const _LeadFilter({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in referralLeadFilterOptions.entries) ...[
            ChoiceChip(
              selected: value == entry.key,
              label: Text(entry.value),
              onSelected: (_) => onChanged(entry.key),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _WithdrawalMethodSelector extends StatelessWidget {
  const _WithdrawalMethodSelector({
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final method in withdrawalMethods)
          ChoiceChip(
            selected: value == method,
            label: Text(withdrawalMethodLabel(method)),
            onSelected: (_) => onChanged(method),
          ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.title,
          ),
          Text(label, style: AppTypography.caption),
          Text(caption, style: AppTypography.micro),
        ],
      ),
    );
  }
}

class _SmallStat extends StatelessWidget {
  const _SmallStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.borderGray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: AppTypography.title.copyWith(color: color)),
          Text(label, style: AppTypography.micro),
        ],
      ),
    );
  }
}

class _WalletFigure extends StatelessWidget {
  const _WalletFigure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: AppTypography.body),
        Text(label, style: AppTypography.micro),
      ],
    );
  }
}

class _ReferralLoadingList extends StatelessWidget {
  const _ReferralLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemBuilder: (_, _) => KShimmer.messageCard(),
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemCount: 5,
    );
  }
}

String _money(num amount, String currency) {
  final symbol = switch (currency.toUpperCase()) {
    'AED' => 'AED ',
    'GBP' => '£',
    'EUR' => '€',
    _ => r'$',
  };
  return CurrencyUtils.format(amount, symbol: symbol);
}

String _initials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.isEmpty || words.first.isEmpty) return 'RF';
  if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
  return '${words.first[0]}${words.last[0]}'.toUpperCase();
}

String _detailsLabel(String method) {
  return switch (method) {
    'paypal' => 'PayPal Email',
    'wise' => 'Wise Account',
    'local' => 'Local Payment Details',
    _ => 'Bank Account Details',
  };
}

String _detailsHint(String method) {
  return switch (method) {
    'paypal' => 'name@example.com',
    'wise' => 'Wise email or account reference',
    'local' => 'Wallet/account name and number',
    _ => 'Account title, IBAN/account number, bank name',
  };
}
