import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/route_guards.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_search_bar.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../../../core/widgets/k_text_field.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../domain/invoice_models.dart';
import '../providers/invoice_providers.dart';

class InvoicesListScreen extends ConsumerStatefulWidget {
  const InvoicesListScreen({super.key});

  @override
  ConsumerState<InvoicesListScreen> createState() => _InvoicesListScreenState();
}

class _InvoicesListScreenState extends ConsumerState<InvoicesListScreen> {
  var _filter = 'all';
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final invoices = ref.watch(invoicesProvider);
    final role = ref.watch(authControllerProvider).state.user?.role;
    final canCreate = role == UserRole.admin;

    return Scaffold(
      appBar: KAppBar(
        title: 'Invoices',
        actions: [
          if (canCreate)
            IconButton(
              tooltip: 'Create Invoice',
              icon: const Icon(Iconsax.add_circle, size: 20),
              color: AppColors.mediumGray,
              onPressed: () => context.push('/invoices/new'),
            ),
        ],
      ),
      body: invoices.when(
        data: (items) {
          final filtered = _filterInvoices(items);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(invoicesProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _InvoiceSummary(invoices: items),
                const SizedBox(height: AppSpacing.md),
                KSearchBar(
                  hint: 'Search invoices',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: AppSpacing.sm),
                _InvoiceFilter(
                  value: _filter,
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  KEmptyState(
                    icon: Iconsax.receipt_2,
                    title: 'No invoices found',
                    subtitle: 'Create an invoice or clear the active filter.',
                    actionLabel: canCreate ? 'Create Invoice' : null,
                    onAction: canCreate
                        ? () => context.push('/invoices/new')
                        : null,
                  )
                else
                  for (final invoice in filtered) ...[
                    _InvoiceCard(invoice: invoice),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _InvoiceLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Invoices could not load',
          onRetry: () => ref.invalidate(invoicesProvider),
        ),
      ),
    );
  }

  List<Invoice> _filterInvoices(List<Invoice> invoices) {
    final normalizedQuery = _query.trim().toLowerCase();
    return invoices.where((invoice) {
      final status = invoice.effectiveStatus;
      final filterMatches = switch (_filter) {
        'pending' => status == 'sent' || status == 'draft',
        'paid' => status == 'paid',
        'overdue' => status == 'overdue',
        'partially_paid' => status == 'partially_paid',
        _ => true,
      };
      final queryMatches =
          normalizedQuery.isEmpty ||
          invoice.invoiceNumber.toLowerCase().contains(normalizedQuery) ||
          invoice.displayClient.toLowerCase().contains(normalizedQuery) ||
          (invoice.projectName ?? '').toLowerCase().contains(normalizedQuery);
      return filterMatches && queryMatches;
    }).toList();
  }
}

class CreateInvoiceScreen extends ConsumerStatefulWidget {
  const CreateInvoiceScreen({super.key});

  @override
  ConsumerState<CreateInvoiceScreen> createState() =>
      _CreateInvoiceScreenState();
}

class _CreateInvoiceScreenState extends ConsumerState<CreateInvoiceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _discountController = TextEditingController(text: '0');
  final _taxController = TextEditingController(text: '0');
  final _notesController = TextEditingController();
  final List<_LineItemController> _items = [
    _LineItemController(name: 'Professional service', amount: '1200'),
  ];
  var _clientId = '';
  String? _projectId;
  var _currency = 'USD';
  var _dueDate = DateTime.now().add(const Duration(days: 7));
  var _isSaving = false;

  @override
  void dispose() {
    _discountController.dispose();
    _taxController.dispose();
    _notesController.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clients = ref.watch(invoiceClientOptionsProvider);
    final projects = ref.watch(invoiceProjectOptionsProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Create Invoice', showBack: true),
      body: clients.when(
        data: (clientOptions) {
          if (_clientId.isEmpty && clientOptions.isNotEmpty) {
            _clientId = clientOptions.first.id;
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (clientOptions.isEmpty)
                  const KEmptyState(
                    icon: Iconsax.people,
                    title: 'No clients yet',
                    subtitle: 'Create a client before generating invoices.',
                  )
                else
                  _ClientDropdown(
                    value: _clientId,
                    options: clientOptions,
                    onChanged: (value) => setState(() {
                      _clientId = value;
                      _projectId = null;
                    }),
                  ),
                const SizedBox(height: AppSpacing.md),
                projects.when(
                  data: (projectOptions) {
                    final filtered = projectOptions
                        .where((project) => project.clientId == _clientId)
                        .toList();
                    return _ProjectDropdown(
                      value: _projectId,
                      options: filtered,
                      onChanged: (value) => setState(() => _projectId = value),
                    );
                  },
                  loading: () => KShimmer.messageCard(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
                const SizedBox(height: AppSpacing.md),
                _CurrencyDropdown(
                  value: _currency,
                  onChanged: (value) => setState(() => _currency = value),
                ),
                const SizedBox(height: AppSpacing.md),
                _LineItemsEditor(
                  items: _items,
                  onChanged: () => setState(() {}),
                  onAdd: _addLineItem,
                  onRemove: _removeLineItem,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: KTextField(
                        label: 'Discount',
                        hint: '0',
                        controller: _discountController,
                        keyboardType: TextInputType.number,
                        leadingIcon: Iconsax.discount_shape,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: KTextField(
                        label: 'Tax %',
                        hint: '0',
                        controller: _taxController,
                        keyboardType: TextInputType.number,
                        leadingIcon: Iconsax.percentage_circle,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                KCard(
                  child: _ActionRow(
                    icon: Iconsax.calendar,
                    label: 'Due Date',
                    value: DateFormat('MMM d, y').format(_dueDate),
                    onTap: _pickDueDate,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Notes',
                  hint: 'Optional notes for client',
                  controller: _notesController,
                  leadingIcon: Iconsax.note,
                  maxLines: 3,
                ),
                const SizedBox(height: AppSpacing.md),
                _InvoiceTotalsCard(
                  subtotal: _subtotal,
                  discount: _discount,
                  tax: _tax,
                  total: _total,
                  currency: _currency,
                ),
                const SizedBox(height: AppSpacing.xl),
                KButton(
                  label: 'Generate Invoice',
                  icon: Iconsax.receipt_2,
                  isLoading: _isSaving,
                  onTap: clientOptions.isEmpty || _isSaving
                      ? null
                      : _createInvoice,
                ),
              ],
            ),
          );
        },
        loading: () => const _InvoiceLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Client options could not load',
          onRetry: () => ref.invalidate(invoiceClientOptionsProvider),
        ),
      ),
    );
  }

  num get _subtotal {
    return _items.fold<num>(0, (sum, item) {
      return sum + (num.tryParse(item.amountController.text.trim()) ?? 0);
    });
  }

  num get _discount => num.tryParse(_discountController.text.trim()) ?? 0;
  num get _taxRate => num.tryParse(_taxController.text.trim()) ?? 0;
  num get _tax => (_subtotal - _discount) * (_taxRate / 100);
  num get _total => _subtotal - _discount + _tax;

  void _addLineItem() {
    setState(() {
      _items.add(_LineItemController(name: 'Service item', amount: '0'));
    });
  }

  void _removeLineItem(int index) {
    if (_items.length == 1) return;
    final item = _items.removeAt(index);
    item.dispose();
    setState(() {});
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _createInvoice() async {
    if (!_formKey.currentState!.validate()) return;

    final lineItems = _items
        .map(
          (item) => InvoiceLineItem(
            name: item.nameController.text.trim().isEmpty
                ? 'Service item'
                : item.nameController.text.trim(),
            quantity: 1,
            unitPrice: num.tryParse(item.amountController.text.trim()) ?? 0,
          ),
        )
        .where((item) => item.unitPrice > 0)
        .toList();
    if (lineItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one invoice item')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final invoice = await ref
          .read(invoiceRepositoryProvider)
          .createInvoice(
            InvoiceDraft(
              clientId: _clientId,
              projectId: _projectId,
              currency: _currency,
              items: lineItems,
              discount: _discount,
              taxRate: _taxRate,
              dueDate: _dueDate,
              notes: _notesController.text,
            ),
          );
      ref.invalidate(invoicesProvider);
      if (!mounted) return;
      context.go('/invoices/${invoice.id}');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invoice could not be generated')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class InvoiceDetailScreen extends ConsumerStatefulWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceId});

  final String invoiceId;

  @override
  ConsumerState<InvoiceDetailScreen> createState() =>
      _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends ConsumerState<InvoiceDetailScreen> {
  var _isPdfBusy = false;
  var _isSending = false;
  var _isMarkingPaid = false;

  @override
  Widget build(BuildContext context) {
    final bundle = ref.watch(invoiceBundleProvider(widget.invoiceId));
    final role = ref.watch(authControllerProvider).state.user?.role;
    final isAdmin = role == UserRole.admin;
    final isClient = role == UserRole.client;

    return Scaffold(
      appBar: const KAppBar(title: 'Invoice Detail', showBack: true),
      body: bundle.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.receipt_2,
              title: 'Invoice not found',
              subtitle: 'This invoice may have been removed.',
            );
          }

          final invoice = item.invoice.copyWith(payments: item.payments);
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _InvoiceHeader(invoice: invoice),
              const SizedBox(height: AppSpacing.md),
              _BillToCard(invoice: invoice),
              const SizedBox(height: AppSpacing.md),
              _ServicesTable(invoice: invoice),
              const SizedBox(height: AppSpacing.md),
              _PaymentStatusCard(invoice: invoice),
              const SizedBox(height: AppSpacing.md),
              if (item.payments.isNotEmpty) ...[
                Text('Payment History', style: AppTypography.subtitle),
                const SizedBox(height: AppSpacing.sm),
                for (final payment in item.payments) ...[
                  _PaymentRow(payment: payment, currency: invoice.currency),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
              const SizedBox(height: AppSpacing.md),
              if (isClient && invoice.remainingAmount > 0)
                KButton(
                  label: 'Pay Now',
                  icon: Iconsax.bitcoin_card,
                  onTap: () =>
                      context.push('/invoices/${invoice.id}/crypto-payment'),
                ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: KButton(
                      label: 'Download PDF',
                      icon: Iconsax.document_download,
                      type: KButtonType.secondary,
                      isLoading: _isPdfBusy,
                      onTap: _isPdfBusy
                          ? null
                          : () => _downloadPdf(context, invoice.id),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: KButton(
                      label: 'Share PDF',
                      icon: Iconsax.share,
                      type: KButtonType.ghost,
                      isLoading: _isPdfBusy,
                      onTap: _isPdfBusy
                          ? null
                          : () => _sharePdf(context, invoice.id),
                    ),
                  ),
                ],
              ),
              if (isAdmin) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: KButton(
                        label: 'Mark Paid',
                        icon: Iconsax.money_tick,
                        type: KButtonType.secondary,
                        isLoading: _isMarkingPaid,
                        onTap: invoice.remainingAmount <= 0
                            ? null
                            : () => _markPaid(context, invoice.id),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: KButton(
                        label: 'Record Payment',
                        icon: Iconsax.wallet,
                        onTap: () =>
                            context.push('/invoices/${invoice.id}/payment'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                KButton(
                  label: invoice.sentAt == null
                      ? 'Send to Customer'
                      : 'Resend to Customer',
                  icon: Iconsax.send_2,
                  type: KButtonType.ghost,
                  isLoading: _isSending,
                  onTap: _isSending
                      ? null
                      : () => _sendInvoice(context, invoice.id),
                ),
              ],
            ],
          );
        },
        loading: () => const _InvoiceLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Invoice could not load',
          onRetry: () =>
              ref.invalidate(invoiceBundleProvider(widget.invoiceId)),
        ),
      ),
    );
  }

  Future<void> _downloadPdf(BuildContext context, String invoiceId) async {
    setState(() => _isPdfBusy = true);
    try {
      final result = await ref
          .read(invoiceRepositoryProvider)
          .generateInvoicePdf(invoiceId);
      ref.invalidate(invoiceBundleProvider(invoiceId));
      ref.invalidate(invoicesProvider);
      if (!context.mounted) return;
      final uri = Uri.tryParse(result.pdfUrl);
      if (uri == null) throw StateError('PDF link is invalid');
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) _snack(context, 'PDF could not open');
    } catch (error) {
      if (!context.mounted) return;
      _snack(context, _cleanError(error, 'PDF could not be downloaded'));
    } finally {
      if (mounted) setState(() => _isPdfBusy = false);
    }
  }

  Future<void> _sharePdf(BuildContext context, String invoiceId) async {
    setState(() => _isPdfBusy = true);
    try {
      final result = await ref
          .read(invoiceRepositoryProvider)
          .generateInvoicePdf(invoiceId);
      ref.invalidate(invoiceBundleProvider(invoiceId));
      ref.invalidate(invoicesProvider);
      if (!context.mounted) return;
      await SharePlus.instance.share(
        ShareParams(text: 'Kurchu invoice PDF\n${result.pdfUrl}'),
      );
    } catch (error) {
      if (!context.mounted) return;
      _snack(context, _cleanError(error, 'PDF could not be shared'));
    } finally {
      if (mounted) setState(() => _isPdfBusy = false);
    }
  }

  Future<void> _sendInvoice(BuildContext context, String invoiceId) async {
    setState(() => _isSending = true);
    try {
      final result = await ref
          .read(invoiceRepositoryProvider)
          .sendInvoice(invoiceId);
      ref.invalidate(invoiceBundleProvider(invoiceId));
      ref.invalidate(invoicesProvider);
      if (!context.mounted) return;
      final emailIssue = result.emailError?.isNotEmpty == true
          ? result.emailError
          : result.emailSkippedReason;
      _snack(
        context,
        result.emailSent
            ? 'Invoice emailed and sent in-app'
            : emailIssue == null || emailIssue.isEmpty
            ? 'Invoice sent in-app'
            : 'Invoice sent in-app. Email delivery is not configured yet.',
      );
    } catch (error) {
      if (!context.mounted) return;
      _snack(context, _cleanError(error, 'Invoice could not be sent'));
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _markPaid(BuildContext context, String invoiceId) async {
    setState(() => _isMarkingPaid = true);
    try {
      await ref.read(invoiceRepositoryProvider).markInvoicePaid(invoiceId);
      ref.invalidate(invoiceBundleProvider(invoiceId));
      ref.invalidate(invoicesProvider);
      if (!context.mounted) return;
      _snack(context, 'Invoice marked as paid');
    } catch (error) {
      if (!context.mounted) return;
      _snack(context, _cleanError(error, 'Invoice could not be marked paid'));
    } finally {
      if (mounted) setState(() => _isMarkingPaid = false);
    }
  }

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _cleanError(Object error, String fallback) {
    final text = error.toString().replaceFirst('Bad state: ', '');
    if (text.trim().isEmpty) return fallback;
    return text.length > 180 ? fallback : text;
  }
}

class RecordPaymentScreen extends ConsumerStatefulWidget {
  const RecordPaymentScreen({super.key, required this.invoiceId});

  final String invoiceId;

  @override
  ConsumerState<RecordPaymentScreen> createState() =>
      _RecordPaymentScreenState();
}

class _RecordPaymentScreenState extends ConsumerState<RecordPaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _referenceController = TextEditingController();
  var _method = 'bank_transfer';
  var _paymentDate = DateTime.now();
  String? _proofName;
  var _isSaving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bundle = ref.watch(invoiceBundleProvider(widget.invoiceId));

    return Scaffold(
      appBar: const KAppBar(title: 'Record Payment', showBack: true),
      body: bundle.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.receipt_2,
              title: 'Invoice not found',
              subtitle: 'This invoice may have been removed.',
            );
          }

          final invoice = item.invoice.copyWith(payments: item.payments);
          if (_amountController.text.isEmpty) {
            _amountController.text = invoice.remainingAmount.toStringAsFixed(0);
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KCard(
                  accentColor: AppColors.primaryBlue,
                  child: Row(
                    children: [
                      const Icon(
                        Iconsax.receipt_2,
                        color: AppColors.primaryBlue,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              invoice.invoiceNumber,
                              style: AppTypography.subtitle,
                            ),
                            Text(
                              'Remaining ${_money(invoice.remainingAmount, invoice.currency)}',
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                      ),
                      KBadge(
                        label: invoiceStatusLabel(invoice.effectiveStatus),
                        type: invoice.statusBadge,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Payment Amount',
                  hint: '0',
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  leadingIcon: Iconsax.money_tick,
                  validator: (value) => _validatePaymentAmount(value, invoice),
                ),
                const SizedBox(height: AppSpacing.md),
                KCard(
                  child: _ActionRow(
                    icon: Iconsax.calendar,
                    label: 'Payment Date',
                    value: DateFormat('MMM d, y').format(_paymentDate),
                    onTap: _pickPaymentDate,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Payment Method', style: AppTypography.caption),
                const SizedBox(height: AppSpacing.xs),
                _PaymentMethodSelector(
                  value: _method,
                  onChanged: (value) => setState(() => _method = value),
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Transaction Reference',
                  hint: 'Reference number',
                  controller: _referenceController,
                  leadingIcon: Iconsax.archive_tick,
                ),
                const SizedBox(height: AppSpacing.md),
                _ProofPicker(
                  proofName: _proofName,
                  onPick: _pickProof,
                  onClear: () => setState(() => _proofName = null),
                ),
                const SizedBox(height: AppSpacing.xl),
                KButton(
                  label: 'Record Payment',
                  icon: Iconsax.money_tick,
                  isLoading: _isSaving,
                  onTap: _isSaving ? null : () => _recordPayment(invoice),
                ),
              ],
            ),
          );
        },
        loading: () => const _InvoiceLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Invoice could not load',
          onRetry: () =>
              ref.invalidate(invoiceBundleProvider(widget.invoiceId)),
        ),
      ),
    );
  }

  String? _validatePaymentAmount(String? value, Invoice invoice) {
    if (value == null || value.trim().isEmpty) return 'Amount is required';
    final amount = num.tryParse(value.trim());
    if (amount == null || amount <= 0) return 'Enter a valid amount';
    if (amount > invoice.remainingAmount && invoice.remainingAmount > 0) {
      return 'Amount exceeds remaining balance';
    }
    return null;
  }

  Future<void> _pickPaymentDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paymentDate,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _paymentDate = picked);
  }

  Future<void> _pickProof() async {
    final result = await FilePicker.pickFiles(withData: false);
    if (result == null || result.files.isEmpty) return;
    setState(() => _proofName = result.files.single.name);
  }

  Future<void> _recordPayment(Invoice invoice) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await ref
          .read(invoiceRepositoryProvider)
          .recordPayment(
            PaymentDraft(
              invoiceId: invoice.id,
              amount: num.parse(_amountController.text.trim()),
              paymentDate: _paymentDate,
              method: _method,
              transactionReference: _referenceController.text,
              proofName: _proofName,
            ),
          );
      ref.invalidate(invoiceBundleProvider(invoice.id));
      ref.invalidate(invoicesProvider);
      if (!mounted) return;
      context.go('/invoices/${invoice.id}');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment could not be recorded')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _InvoiceSummary extends StatelessWidget {
  const _InvoiceSummary({required this.invoices});

  final List<Invoice> invoices;

  @override
  Widget build(BuildContext context) {
    final outstanding = invoices.fold<num>(
      0,
      (sum, invoice) => sum + invoice.remainingAmount,
    );
    final overdue = invoices.where((invoice) => invoice.isOverdue).length;

    return Row(
      children: [
        Expanded(
          child: _SummaryTile(
            label: 'Outstanding',
            value: CurrencyUtils.format(outstanding),
            icon: Iconsax.wallet,
            color: AppColors.warningAmber,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SummaryTile(
            label: 'Overdue',
            value: '$overdue',
            icon: Iconsax.timer,
            color: AppColors.errorRed,
          ),
        ),
      ],
    );
  }
}

class _InvoiceCard extends StatelessWidget {
  const _InvoiceCard({required this.invoice});

  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/invoices/${invoice.id}'),
      accentColor: invoice.isOverdue
          ? AppColors.errorRed
          : AppColors.primaryBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  invoice.invoiceNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.subtitle,
                ),
              ),
              KBadge(
                label: invoiceStatusLabel(invoice.effectiveStatus),
                type: invoice.statusBadge,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            invoice.displayClient,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  invoice.dueDate == null
                      ? 'No due date'
                      : 'Due ${DateFormat('MMM d, y').format(invoice.dueDate!)}',
                  style: AppTypography.micro,
                ),
              ),
              Text(
                _money(invoice.total, invoice.currency),
                style: AppTypography.subtitle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InvoiceHeader extends StatelessWidget {
  const _InvoiceHeader({required this.invoice});

  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.primaryBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.lightBlue,
                  borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                ),
                child: const Icon(
                  Iconsax.receipt_2,
                  color: AppColors.primaryBlue,
                ),
              ),
              const Spacer(),
              Text('INVOICE', style: AppTypography.title),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Kurchu', style: AppTypography.subtitle),
          Text('Business operating system', style: AppTypography.caption),
          const Divider(height: AppSpacing.xl),
          Row(
            children: [
              Expanded(
                child: _MiniInfo(
                  label: 'Invoice',
                  value: invoice.invoiceNumber,
                ),
              ),
              Expanded(
                child: _MiniInfo(
                  label: 'Issue Date',
                  value: DateFormat('MMM d, y').format(invoice.createdAt),
                ),
              ),
              Expanded(
                child: _MiniInfo(
                  label: 'Due Date',
                  value: invoice.dueDate == null
                      ? '-'
                      : DateFormat('MMM d, y').format(invoice.dueDate!),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BillToCard extends StatelessWidget {
  const _BillToCard({required this.invoice});

  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Bill To', style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.xs),
          Text(invoice.displayClient, style: AppTypography.body),
          if (invoice.clientEmail != null)
            Text(invoice.clientEmail!, style: AppTypography.caption),
          if (invoice.clientAddress != null)
            Text(invoice.clientAddress!, style: AppTypography.caption),
          if (invoice.projectName != null) ...[
            const SizedBox(height: AppSpacing.sm),
            KBadge(label: invoice.projectName!, type: KBadgeType.info),
          ],
        ],
      ),
    );
  }
}

class _ServicesTable extends StatelessWidget {
  const _ServicesTable({required this.invoice});

  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Services', style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.sm),
          for (final item in invoice.items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    _money(item.total, invoice.currency),
                    style: AppTypography.body,
                  ),
                ],
              ),
            ),
          _AmountRow(
            label: 'Subtotal',
            value: invoice.subtotal,
            currency: invoice.currency,
          ),
          _AmountRow(
            label: 'Discount',
            value: -invoice.discount,
            currency: invoice.currency,
          ),
          _AmountRow(
            label: 'Tax',
            value: invoice.tax,
            currency: invoice.currency,
          ),
          const Divider(),
          _AmountRow(
            label: 'Total',
            value: invoice.total,
            currency: invoice.currency,
            isTotal: true,
          ),
          if (invoice.notes != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(invoice.notes!, style: AppTypography.caption),
          ],
        ],
      ),
    );
  }
}

class _PaymentStatusCard extends StatelessWidget {
  const _PaymentStatusCard({required this.invoice});

  final Invoice invoice;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: invoice.statusBadge == KBadgeType.error
          ? AppColors.errorRed
          : AppColors.successGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Iconsax.money_tick, color: AppColors.successGreen),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('Payment Status', style: AppTypography.subtitle),
              ),
              KBadge(
                label: invoiceStatusLabel(invoice.effectiveStatus),
                type: invoice.statusBadge,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _AmountRow(
            label: 'Paid',
            value: invoice.paidAmount,
            currency: invoice.currency,
          ),
          _AmountRow(
            label: 'Remaining',
            value: invoice.remainingAmount,
            currency: invoice.currency,
            isTotal: true,
          ),
        ],
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.payment, required this.currency});

  final PaymentRecord payment;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          const Icon(Iconsax.wallet, color: AppColors.mediumGray),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  paymentMethodLabel(payment.method),
                  style: AppTypography.body,
                ),
                Text(
                  DateFormat('MMM d, y').format(payment.paidAt),
                  style: AppTypography.caption,
                ),
                if (payment.transactionReference != null)
                  Text(
                    payment.transactionReference!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.micro,
                  ),
              ],
            ),
          ),
          Text(_money(payment.amount, currency), style: AppTypography.subtitle),
        ],
      ),
    );
  }
}

class _InvoiceTotalsCard extends StatelessWidget {
  const _InvoiceTotalsCard({
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.total,
    required this.currency,
  });

  final num subtotal;
  final num discount;
  final num tax;
  final num total;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.successGreen,
      child: Column(
        children: [
          _AmountRow(label: 'Subtotal', value: subtotal, currency: currency),
          _AmountRow(label: 'Discount', value: -discount, currency: currency),
          _AmountRow(label: 'Tax', value: tax, currency: currency),
          const Divider(),
          _AmountRow(
            label: 'Total',
            value: total,
            currency: currency,
            isTotal: true,
          ),
        ],
      ),
    );
  }
}

class _LineItemsEditor extends StatelessWidget {
  const _LineItemsEditor({
    required this.items,
    required this.onChanged,
    required this.onAdd,
    required this.onRemove,
  });

  final List<_LineItemController> items;
  final VoidCallback onChanged;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Line Items', style: AppTypography.subtitle),
              ),
              IconButton(
                tooltip: 'Add Item',
                icon: const Icon(Iconsax.add_circle, size: 20),
                color: AppColors.primaryBlue,
                onPressed: onAdd,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final (index, item) in items.indexed) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: item.nameController,
                    onChanged: (_) => onChanged(),
                    validator: (value) =>
                        Validators.required(value, label: 'Item'),
                    decoration: const InputDecoration(hintText: 'Service'),
                    style: AppTypography.body,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: item.amountController,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => onChanged(),
                    validator: (value) {
                      final amount = num.tryParse(value ?? '');
                      if (amount == null || amount <= 0) return 'Amount';
                      return null;
                    },
                    decoration: const InputDecoration(hintText: 'Amount'),
                    style: AppTypography.body,
                  ),
                ),
                IconButton(
                  tooltip: 'Remove Item',
                  icon: const Icon(Iconsax.trash, size: 18),
                  color: AppColors.errorRed,
                  onPressed: items.length == 1 ? null : () => onRemove(index),
                ),
              ],
            ),
            if (index != items.length - 1)
              const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _ProofPicker extends StatelessWidget {
  const _ProofPicker({
    required this.proofName,
    required this.onPick,
    required this.onClear,
  });

  final String? proofName;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          const Icon(Iconsax.document_upload, color: AppColors.mediumGray),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              proofName ?? 'Payment proof',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body,
            ),
          ),
          if (proofName != null)
            IconButton(
              tooltip: 'Clear',
              icon: const Icon(Iconsax.close_circle, size: 18),
              color: AppColors.mediumGray,
              onPressed: onClear,
            )
          else
            KButton(
              label: 'Upload',
              type: KButtonType.ghost,
              isFullWidth: false,
              onTap: onPick,
            ),
        ],
      ),
    );
  }
}

class _InvoiceFilter extends StatelessWidget {
  const _InvoiceFilter({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in invoiceFilterOptions.entries) ...[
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

class _PaymentMethodSelector extends StatelessWidget {
  const _PaymentMethodSelector({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final method in paymentMethodValues)
          ChoiceChip(
            selected: value == method,
            label: Text(paymentMethodLabel(method)),
            onSelected: (_) => onChanged(method),
          ),
      ],
    );
  }
}

class _ClientDropdown extends StatelessWidget {
  const _ClientDropdown({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String value;
  final List<InvoiceClientOption> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return _DropdownShell(
      label: 'Client',
      child: DropdownButtonFormField<String>(
        initialValue: value,
        items: [
          for (final option in options)
            DropdownMenuItem(value: option.id, child: Text(option.name)),
        ],
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
      ),
    );
  }
}

class _ProjectDropdown extends StatelessWidget {
  const _ProjectDropdown({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String? value;
  final List<InvoiceProjectOption> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return _DropdownShell(
      label: 'Project',
      child: DropdownButtonFormField<String>(
        initialValue: value,
        hint: const Text('Optional'),
        items: [
          const DropdownMenuItem(value: '', child: Text('No project')),
          for (final option in options)
            DropdownMenuItem(value: option.id, child: Text(option.name)),
        ],
        onChanged: (value) => onChanged(value == '' ? null : value),
      ),
    );
  }
}

class _CurrencyDropdown extends StatelessWidget {
  const _CurrencyDropdown({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return _DropdownShell(
      label: 'Currency',
      child: DropdownButtonFormField<String>(
        initialValue: value,
        items: const [
          DropdownMenuItem(value: 'USD', child: Text('USD')),
          DropdownMenuItem(value: 'AED', child: Text('AED')),
          DropdownMenuItem(value: 'GBP', child: Text('GBP')),
          DropdownMenuItem(value: 'EUR', child: Text('EUR')),
        ],
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
      ),
    );
  }
}

class _DropdownShell extends StatelessWidget {
  const _DropdownShell({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        child,
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
      child: Row(
        children: [
          Icon(icon, color: AppColors.mediumGray, size: 18),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(label, style: AppTypography.body)),
          Text(value, style: AppTypography.caption),
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.value,
    required this.currency,
    this.isTotal = false,
  });

  final String label;
  final num value;
  final String currency;
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    final style = isTotal ? AppTypography.subtitle : AppTypography.body;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(_money(value, currency), style: style),
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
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
          Icon(icon, color: color, size: 20),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: AppTypography.subtitle.copyWith(color: color)),
          Text(label, style: AppTypography.micro),
        ],
      ),
    );
  }
}

class _MiniInfo extends StatelessWidget {
  const _MiniInfo({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.micro),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.caption.copyWith(color: AppColors.darkNavy),
        ),
      ],
    );
  }
}

class _InvoiceLoadingList extends StatelessWidget {
  const _InvoiceLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemBuilder: (_, _) => KShimmer.invoiceCard(),
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemCount: 5,
    );
  }
}

class _LineItemController {
  _LineItemController({required String name, required String amount})
    : nameController = TextEditingController(text: name),
      amountController = TextEditingController(text: amount);

  final TextEditingController nameController;
  final TextEditingController amountController;

  void dispose() {
    nameController.dispose();
    amountController.dispose();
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
