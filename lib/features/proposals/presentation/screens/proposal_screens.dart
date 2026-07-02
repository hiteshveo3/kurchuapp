import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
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
import '../../domain/proposal_models.dart';
import '../providers/proposal_providers.dart';

class ProposalsListScreen extends ConsumerStatefulWidget {
  const ProposalsListScreen({super.key});

  @override
  ConsumerState<ProposalsListScreen> createState() =>
      _ProposalsListScreenState();
}

class _ProposalsListScreenState extends ConsumerState<ProposalsListScreen> {
  var _filter = 'all';
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final proposals = ref.watch(proposalsProvider);

    return Scaffold(
      appBar: KAppBar(
        title: 'Proposals',
        actions: [
          IconButton(
            tooltip: 'Create Proposal',
            icon: const Icon(Iconsax.add_circle, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/proposals/new'),
          ),
        ],
      ),
      body: proposals.when(
        data: (items) {
          final filtered = _filterProposals(items);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(proposalsProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _ProposalSummary(proposals: items),
                const SizedBox(height: AppSpacing.md),
                KSearchBar(
                  hint: 'Search proposals',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: AppSpacing.sm),
                _ProposalFilter(
                  value: _filter,
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  KEmptyState(
                    icon: Iconsax.document_text,
                    title: 'No proposals found',
                    subtitle:
                        'Create a proposal from a lead or client to start the sales flow.',
                    actionLabel: 'Create Proposal',
                    onAction: () => context.push('/proposals/new'),
                  )
                else
                  for (final proposal in filtered) ...[
                    _ProposalCard(proposal: proposal),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _ProposalLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Proposals could not load',
          onRetry: () => ref.invalidate(proposalsProvider),
        ),
      ),
    );
  }

  List<Proposal> _filterProposals(List<Proposal> proposals) {
    final normalizedQuery = _query.trim().toLowerCase();
    return proposals.where((proposal) {
      final filterMatches = _filter == 'all' || proposal.status == _filter;
      final queryMatches =
          normalizedQuery.isEmpty ||
          proposal.title.toLowerCase().contains(normalizedQuery) ||
          proposal.audienceName.toLowerCase().contains(normalizedQuery) ||
          proposal.serviceName.toLowerCase().contains(normalizedQuery);
      return filterMatches && queryMatches;
    }).toList();
  }
}

class CreateProposalScreen extends ConsumerStatefulWidget {
  const CreateProposalScreen({super.key});

  @override
  ConsumerState<CreateProposalScreen> createState() =>
      _CreateProposalScreenState();
}

class _CreateProposalScreenState extends ConsumerState<CreateProposalScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _scopeController = TextEditingController();
  final _timelineController = TextEditingController();
  final _priceController = TextEditingController();
  final _termsController = TextEditingController();
  final _notesController = TextEditingController();

  String? _partyId;
  var _serviceName = proposalServices.keys.first;
  late String _packageName;
  var _currency = 'USD';
  var _isSaving = false;
  final _isGeneratingDraft = false;
  final _isAiGenerated = false;

  @override
  void initState() {
    super.initState();
    final firstPackage = proposalServices[_serviceName]!.first;
    _packageName = firstPackage.name;
    _applyPackage(firstPackage, overwriteTitle: true);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _scopeController.dispose();
    _timelineController.dispose();
    _priceController.dispose();
    _termsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final parties = ref.watch(proposalPartyOptionsProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Create Proposal', showBack: true),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            parties.when(
              data: (options) {
                if (_partyId == null && options.isNotEmpty) {
                  _partyId = options.first.id;
                }
                return _PartyDropdown(
                  value: _partyId,
                  options: options,
                  onChanged: (value) => setState(() {
                    final selected = options.where((o) => o.id == value);
                    _partyId = value;
                    if (selected.isNotEmpty) {
                      _syncServiceFromParty(selected.first);
                    }
                  }),
                );
              },
              loading: () => KShimmer.messageCard(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Proposal Title',
              hint: 'Website Proposal for Acme',
              controller: _titleController,
              leadingIcon: Iconsax.document_text,
              validator: (value) =>
                  Validators.required(value, label: 'Proposal title'),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _ServiceDropdown(
                    value: _serviceName,
                    onChanged: (value) => setState(() {
                      _serviceName = value;
                      final package = proposalServices[value]!.first;
                      _packageName = package.name;
                      _applyPackage(package);
                    }),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _PackageDropdown(
                    serviceName: _serviceName,
                    value: _packageName,
                    onChanged: (value) => setState(() {
                      _packageName = value;
                      _applyPackage(_selectedPackage);
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _AiDraftCard(
              isGenerating: _isGeneratingDraft,
              isAiGenerated: _isAiGenerated,
              onGenerate: null,
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Scope',
              hint: 'What will be delivered',
              controller: _scopeController,
              leadingIcon: Iconsax.task_square,
              maxLines: 5,
              validator: (value) => Validators.required(value, label: 'Scope'),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: KTextField(
                    label: 'Timeline',
                    hint: '4-6 weeks',
                    controller: _timelineController,
                    leadingIcon: Iconsax.timer,
                    validator: (value) =>
                        Validators.required(value, label: 'Timeline'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: KTextField(
                    label: 'Price',
                    hint: '2400',
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    leadingIcon: Iconsax.money_4,
                    validator: _priceValidator,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _CurrencyDropdown(
              value: _currency,
              onChanged: (value) => setState(() => _currency = value),
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Terms',
              hint: 'Payment and approval terms',
              controller: _termsController,
              leadingIcon: Iconsax.document,
              maxLines: 3,
              validator: (value) => Validators.required(value, label: 'Terms'),
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Notes',
              hint: 'Internal or client-facing notes',
              controller: _notesController,
              leadingIcon: Iconsax.note,
              maxLines: 3,
            ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: KButton(
                    label: 'Generate PDF',
                    icon: Iconsax.document_download,
                    type: KButtonType.ghost,
                    onTap: _isSaving
                        ? null
                        : () => _save('draft', makePdf: true),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: KButton(
                    label: 'Send',
                    icon: Iconsax.send_2,
                    isLoading: _isSaving,
                    onTap: _isSaving ? null : () => _save('sent'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            KButton(
              label: 'Save Draft',
              icon: Iconsax.archive_tick,
              type: KButtonType.secondary,
              isLoading: _isSaving,
              onTap: _isSaving ? null : () => _save('draft'),
            ),
          ],
        ),
      ),
    );
  }

  ProposalPackage get _selectedPackage {
    return proposalServices[_serviceName]!.firstWhere(
      (package) => package.name == _packageName,
    );
  }

  void _syncServiceFromParty(ProposalPartyOption party) {
    final interest = party.serviceInterest;
    if (interest == null || interest.trim().isEmpty) return;

    final match = proposalServices.keys.where((service) {
      final normalizedInterest = interest.toLowerCase();
      return normalizedInterest.contains(service.toLowerCase()) ||
          service.toLowerCase().contains(normalizedInterest);
    });
    if (match.isEmpty) return;

    _serviceName = match.first;
    final package = proposalServices[_serviceName]!.first;
    _packageName = package.name;
    _applyPackage(package);
  }

  void _applyPackage(ProposalPackage package, {bool overwriteTitle = false}) {
    if (overwriteTitle || _titleController.text.trim().isEmpty) {
      _titleController.text = '$_serviceName Proposal';
    }
    _scopeController.text = package.scope;
    _timelineController.text = package.timeline;
    _priceController.text = package.price.toString();
    if (_termsController.text.trim().isEmpty) {
      _termsController.text =
          '50% deposit to begin work. Remaining balance is due before final launch or handover.';
    }
  }

  Future<void> _save(String status, {bool makePdf = false}) async {
    if (!_formKey.currentState!.validate()) return;

    final parties = ref
        .read(proposalPartyOptionsProvider)
        .maybeWhen(
          data: (items) => items,
          orElse: () => const <ProposalPartyOption>[],
        );
    final selectedParty = _selectedParty(parties);
    setState(() => _isSaving = true);
    try {
      final proposal = await ref
          .read(proposalRepositoryProvider)
          .createProposal(
            ProposalDraft(
              leadId: selectedParty?.type == 'lead' ? selectedParty?.id : null,
              clientId: selectedParty?.type == 'client'
                  ? selectedParty?.id
                  : null,
              partyName: selectedParty?.name,
              title: _titleController.text,
              serviceName: _serviceName,
              packageName: _packageName,
              scope: _scopeController.text,
              timeline: _timelineController.text,
              price: num.tryParse(_priceController.text.trim()) ?? 0,
              currency: _currency,
              terms: _termsController.text,
              notes: _notesController.text,
              status: status,
              isAiGenerated: _isAiGenerated,
            ),
          );
      if (makePdf) {
        await ref.read(proposalRepositoryProvider).generatePdf(proposal.id);
      }
      ref.invalidate(proposalsProvider);
      if (!mounted) return;
      final message = makePdf
          ? 'Proposal saved and PDF generation requested'
          : status == 'sent'
          ? 'Proposal sent'
          : 'Proposal saved';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      context.go('/proposals/${proposal.id}');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Proposal could not be saved')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  ProposalPartyOption? _selectedParty(List<ProposalPartyOption> options) {
    if (_partyId == null) return null;
    return options.where((option) => option.id == _partyId).firstOrNull;
  }

  String? _priceValidator(String? value) {
    final required = Validators.required(value, label: 'Price');
    if (required != null) return required;
    final amount = num.tryParse(value!.trim());
    if (amount == null || amount <= 0) return 'Enter a valid price';
    return null;
  }
}

class ProposalDetailScreen extends ConsumerWidget {
  const ProposalDetailScreen({super.key, required this.proposalId});

  final String proposalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final proposal = ref.watch(proposalProvider(proposalId));

    return Scaffold(
      appBar: const KAppBar(title: 'Proposal Detail', showBack: true),
      body: proposal.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.document_text,
              title: 'Proposal not found',
              subtitle: 'This proposal may have been deleted.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _ProposalDocument(proposal: item),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: KButton(
                      label: 'Download PDF',
                      icon: Iconsax.document_download,
                      type: KButtonType.ghost,
                      onTap: () => _downloadPdf(context, ref, item),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: KButton(
                      label: 'Resend',
                      icon: Iconsax.send_2,
                      type: KButtonType.secondary,
                      onTap: () => _updateStatus(context, ref, item.id, 'sent'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: KButton(
                      label: 'Accepted',
                      icon: Iconsax.tick_circle,
                      onTap: item.status == 'accepted'
                          ? null
                          : () => _updateStatus(
                              context,
                              ref,
                              item.id,
                              'accepted',
                            ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: KButton(
                      label: 'Rejected',
                      icon: Iconsax.close_circle,
                      type: KButtonType.destructive,
                      onTap: item.status == 'rejected'
                          ? null
                          : () => _updateStatus(
                              context,
                              ref,
                              item.id,
                              'rejected',
                            ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
        loading: () => const _ProposalLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Proposal could not load',
          onRetry: () => ref.invalidate(proposalProvider(proposalId)),
        ),
      ),
    );
  }

  Future<void> _downloadPdf(
    BuildContext context,
    WidgetRef ref,
    Proposal proposal,
  ) async {
    var current = proposal;
    try {
      if (current.pdfUrl == null || current.pdfUrl!.isEmpty) {
        final generated = await ref
            .read(proposalRepositoryProvider)
            .generatePdf(proposal.id);
        if (generated != null) current = generated;
        ref.invalidate(proposalProvider(proposal.id));
        ref.invalidate(proposalsProvider);
      }
    } catch (error) {
      if (context.mounted) {
        _snack(context, error.toString().replaceFirst('Bad state: ', ''));
      }
      return;
    }

    final url = current.pdfUrl;
    if (url == null || url.isEmpty || url.startsWith('local-proposal://')) {
      if (context.mounted) {
        _snack(
          context,
          'PDF request is saved. Deploy the Edge Function for real downloads.',
        );
      }
      return;
    }

    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) _snack(context, 'PDF could not be opened');
  }

  Future<void> _updateStatus(
    BuildContext context,
    WidgetRef ref,
    String proposalId,
    String status,
  ) async {
    try {
      await ref
          .read(proposalRepositoryProvider)
          .updateStatus(proposalId: proposalId, status: status);
      ref.invalidate(proposalProvider(proposalId));
      ref.invalidate(proposalsProvider);
      if (!context.mounted) return;
      _snack(context, 'Proposal marked ${proposalStatusLabel(status)}');
    } catch (error) {
      if (!context.mounted) return;
      _snack(context, error.toString().replaceFirst('Bad state: ', ''));
    }
  }

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ProposalSummary extends StatelessWidget {
  const _ProposalSummary({required this.proposals});

  final List<Proposal> proposals;

  @override
  Widget build(BuildContext context) {
    final sent = proposals
        .where((proposal) => proposal.status == 'sent')
        .length;
    final accepted = proposals
        .where((proposal) => proposal.status == 'accepted')
        .length;
    final total = proposals.fold<num>(
      0,
      (sum, proposal) => sum + proposal.price,
    );

    return Row(
      children: [
        Expanded(
          child: _SummaryTile(
            label: 'Pipeline',
            value: proposals.length.toString(),
            icon: Iconsax.document_text,
            color: AppColors.primaryBlue,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SummaryTile(
            label: 'Sent',
            value: sent.toString(),
            icon: Iconsax.send_2,
            color: AppColors.infoPurple,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SummaryTile(
            label: 'Won',
            value: accepted.toString(),
            icon: Iconsax.tick_circle,
            color: AppColors.successGreen,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _SummaryTile(
            label: 'Value',
            value: _compactMoney(total),
            icon: Iconsax.money_4,
            color: AppColors.warningAmber,
          ),
        ),
      ],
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
    return KCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.subtitle,
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.micro,
          ),
        ],
      ),
    );
  }
}

class _ProposalFilter extends StatelessWidget {
  const _ProposalFilter({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in proposalFilterOptions.entries) ...[
            ChoiceChip(
              label: Text(entry.value),
              selected: value == entry.key,
              onSelected: (_) => onChanged(entry.key),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _ProposalCard extends StatelessWidget {
  const _ProposalCard({required this.proposal});

  final Proposal proposal;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/proposals/${proposal.id}'),
      accentColor: _statusColor(proposal.status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  proposal.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.subtitle,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              KBadge(
                label: proposalStatusLabel(proposal.status),
                type: proposal.statusBadge,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            proposal.audienceName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              _MetaChip(icon: Iconsax.box, label: proposal.serviceName),
              _MetaChip(
                icon: Iconsax.money_4,
                label: _money(proposal.price, proposal.currency),
              ),
              _MetaChip(
                icon: Iconsax.calendar,
                label: proposal.sentAt == null
                    ? 'Not sent'
                    : DateFormat('MMM d, y').format(proposal.sentAt!),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PartyDropdown extends StatelessWidget {
  const _PartyDropdown({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String? value;
  final List<ProposalPartyOption> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return KCard(
        child: Row(
          children: [
            const Icon(Iconsax.people, color: AppColors.mediumGray, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'No leads or clients yet. You can still save a draft.',
                style: AppTypography.body.copyWith(color: AppColors.mediumGray),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Client or Lead', style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: value,
          items: [
            for (final option in options)
              DropdownMenuItem(
                value: option.id,
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: onChanged,
          decoration: const InputDecoration(prefixIcon: Icon(Iconsax.people)),
        ),
      ],
    );
  }
}

class _ServiceDropdown extends StatelessWidget {
  const _ServiceDropdown({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Service', style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: value,
          items: [
            for (final service in proposalServices.keys)
              DropdownMenuItem(
                value: service,
                child: Text(
                  service,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
          decoration: const InputDecoration(prefixIcon: Icon(Iconsax.box)),
        ),
      ],
    );
  }
}

class _PackageDropdown extends StatelessWidget {
  const _PackageDropdown({
    required this.serviceName,
    required this.value,
    required this.onChanged,
  });

  final String serviceName;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final packages = proposalServices[serviceName]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Package', style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: value,
          items: [
            for (final package in packages)
              DropdownMenuItem(
                value: package.name,
                child: Text(
                  package.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
          decoration: const InputDecoration(prefixIcon: Icon(Iconsax.box_1)),
        ),
      ],
    );
  }
}

class _CurrencyDropdown extends StatelessWidget {
  const _CurrencyDropdown({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    const currencies = ['USD', 'AED', 'GBP', 'EUR', 'PKR'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Currency', style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: value,
          items: [
            for (final currency in currencies)
              DropdownMenuItem(value: currency, child: Text(currency)),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
          decoration: const InputDecoration(
            prefixIcon: Icon(Iconsax.dollar_circle),
          ),
        ),
      ],
    );
  }
}

class _AiDraftCard extends StatelessWidget {
  const _AiDraftCard({
    required this.isGenerating,
    required this.isAiGenerated,
    required this.onGenerate,
  });

  final bool isGenerating;
  final bool isAiGenerated;
  final VoidCallback? onGenerate;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.infoPurple,
      child: Row(
        children: [
          const Icon(Iconsax.cpu, color: AppColors.infoPurple, size: 22),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('AI Draft', style: AppTypography.subtitle),
                    if (isAiGenerated) ...[
                      const SizedBox(width: AppSpacing.xs),
                      const KBadge(label: 'Applied', type: KBadgeType.ai),
                    ],
                  ],
                ),
                Text(
                  'Coming soon. Drafting will activate after the AI key is connected.',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          KButton(
            label: 'Generate',
            icon: Iconsax.magic_star,
            type: KButtonType.ghost,
            isFullWidth: false,
            isLoading: isGenerating,
            onTap: onGenerate,
          ),
        ],
      ),
    );
  }
}

class _ProposalDocument extends StatelessWidget {
  const _ProposalDocument({required this.proposal});

  final Proposal proposal;

  @override
  Widget build(BuildContext context) {
    return KCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kurchu Proposal', style: AppTypography.caption),
                    const SizedBox(height: AppSpacing.xs),
                    Text(proposal.title, style: AppTypography.title),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              KBadge(
                label: proposalStatusLabel(proposal.status),
                type: proposal.statusBadge,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          _DocumentInfoRow(label: 'Prepared for', value: proposal.audienceName),
          _DocumentInfoRow(
            label: 'Service',
            value: proposal.packageName == null
                ? proposal.serviceName
                : '${proposal.serviceName} - ${proposal.packageName}',
          ),
          _DocumentInfoRow(
            label: 'Investment',
            value: _money(proposal.price, proposal.currency),
          ),
          _DocumentInfoRow(
            label: 'Sent date',
            value: proposal.sentAt == null
                ? 'Not sent'
                : DateFormat('MMM d, y').format(proposal.sentAt!),
          ),
          if (proposal.isAiGenerated) ...[
            const SizedBox(height: AppSpacing.sm),
            const KBadge(label: 'AI assisted draft', type: KBadgeType.ai),
          ],
          const SizedBox(height: AppSpacing.lg),
          _DocumentSection(title: 'Scope', body: proposal.scope),
          if (proposal.timeline != null && proposal.timeline!.isNotEmpty)
            _DocumentSection(title: 'Timeline', body: proposal.timeline!),
          if (proposal.terms != null && proposal.terms!.isNotEmpty)
            _DocumentSection(title: 'Terms', body: proposal.terms!),
          if (proposal.notes != null && proposal.notes!.isNotEmpty)
            _DocumentSection(title: 'Notes', body: proposal.notes!),
        ],
      ),
    );
  }
}

class _DocumentInfoRow extends StatelessWidget {
  const _DocumentInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 96, child: Text(label, style: AppTypography.caption)),
          Expanded(
            child: Text(
              value,
              style: AppTypography.body.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentSection extends StatelessWidget {
  const _DocumentSection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.xs),
          Text(body, style: AppTypography.body),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.lightGray,
        borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppColors.mediumGray),
            const SizedBox(width: AppSpacing.xxs),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.micro,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProposalLoadingList extends StatelessWidget {
  const _ProposalLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        KShimmer(child: SizedBox(height: 72, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 96, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 96, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 96, width: double.infinity)),
      ],
    );
  }
}

Color _statusColor(String status) {
  return switch (status) {
    'accepted' => AppColors.successGreen,
    'rejected' => AppColors.errorRed,
    'sent' || 'viewed' => AppColors.primaryBlue,
    _ => AppColors.mediumGray,
  };
}

String _money(num amount, String currency) {
  final formatter = NumberFormat.currency(
    symbol: '$currency ',
    decimalDigits: amount % 1 == 0 ? 0 : 2,
  );
  return formatter.format(amount);
}

String _compactMoney(num amount) {
  if (amount >= 1000000) return '${(amount / 1000000).toStringAsFixed(1)}M';
  if (amount >= 1000) return '${(amount / 1000).toStringAsFixed(1)}K';
  return amount.toStringAsFixed(0);
}
