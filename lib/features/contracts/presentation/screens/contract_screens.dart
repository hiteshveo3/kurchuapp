import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/route_guards.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_search_bar.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../data/contract_repository.dart';
import '../../domain/contract_models.dart';
import '../providers/contract_providers.dart';

class ContractsListScreen extends ConsumerStatefulWidget {
  const ContractsListScreen({super.key});

  @override
  ConsumerState<ContractsListScreen> createState() =>
      _ContractsListScreenState();
}

class _ContractsListScreenState extends ConsumerState<ContractsListScreen> {
  var _filter = 'all';
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final contracts = ref.watch(contractsProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Contracts'),
      body: contracts.when(
        data: (items) {
          final filtered = _filterContracts(items);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(contractsProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KSearchBar(
                  hint: 'Search contracts',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: AppSpacing.sm),
                _ContractFilter(
                  value: _filter,
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  const KEmptyState(
                    icon: Iconsax.document_text,
                    title: 'No contracts found',
                    subtitle:
                        'Contracts will appear here after they are generated for clients.',
                  )
                else
                  for (final contract in filtered) ...[
                    _ContractCard(contract: contract),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _ContractLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Contracts could not load',
          onRetry: () => ref.invalidate(contractsProvider),
        ),
      ),
    );
  }

  List<Contract> _filterContracts(List<Contract> contracts) {
    final normalizedQuery = _query.trim().toLowerCase();
    return contracts.where((contract) {
      final status = contract.effectiveStatus;
      final filterMatches = _filter == 'all' || status == _filter;
      final queryMatches =
          normalizedQuery.isEmpty ||
          contract.title.toLowerCase().contains(normalizedQuery) ||
          contract.clientLabel.toLowerCase().contains(normalizedQuery) ||
          contract.projectLabel.toLowerCase().contains(normalizedQuery);
      return filterMatches && queryMatches;
    }).toList();
  }
}

class ContractDetailScreen extends ConsumerStatefulWidget {
  const ContractDetailScreen({super.key, required this.contractId});

  final String contractId;

  @override
  ConsumerState<ContractDetailScreen> createState() =>
      _ContractDetailScreenState();
}

class _ContractDetailScreenState extends ConsumerState<ContractDetailScreen> {
  var _isUploading = false;
  var _isMarkingSigned = false;

  @override
  Widget build(BuildContext context) {
    final contract = ref.watch(contractProvider(widget.contractId));
    final role = ref.watch(authControllerProvider).state.user?.role;
    final canMarkSigned = role == UserRole.admin;

    return Scaffold(
      appBar: const KAppBar(title: 'Contract Detail', showBack: true),
      body: contract.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.document_text,
              title: 'Contract not found',
              subtitle: 'This contract may have been removed.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _ContractDocument(contract: item),
              const SizedBox(height: AppSpacing.md),
              _SignatureStatusCard(
                contract: item,
                canMarkSigned: canMarkSigned,
                isUploading: _isUploading,
                isMarkingSigned: _isMarkingSigned,
                onUpload: () => _uploadSignedDocument(item),
                onMarkSigned: () => _markSigned(item.id),
              ),
              const SizedBox(height: AppSpacing.md),
              KButton(
                label: 'Download Signed Document',
                icon: Iconsax.document_download,
                type: KButtonType.secondary,
                onTap: item.hasSignedDocument ? () => _download(item) : null,
              ),
            ],
          );
        },
        loading: () => const _ContractLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Contract could not load',
          onRetry: () => ref.invalidate(contractProvider(widget.contractId)),
        ),
      ),
    );
  }

  Future<void> _uploadSignedDocument(Contract contract) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'doc', 'docx', 'png', 'jpg', 'jpeg'],
      withData: false,
    );
    if (result == null || result.files.isEmpty) return;

    final file = result.files.single;
    final path = file.path;
    if (path == null || path.isEmpty) {
      _showSnack('Selected file path is not available on this device.');
      return;
    }

    setState(() => _isUploading = true);
    try {
      await ref
          .read(contractRepositoryProvider)
          .uploadSignedDocument(
            contractId: contract.id,
            localPath: path,
            fileName: file.name,
          );
      _refresh(contract.id);
      if (mounted) _showSnack('Signed document uploaded');
    } on ContractException catch (error) {
      if (mounted) _showSnack(error.message);
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _markSigned(String contractId) async {
    setState(() => _isMarkingSigned = true);
    await ref.read(contractRepositoryProvider).markSigned(contractId);
    _refresh(contractId);
    if (mounted) {
      setState(() => _isMarkingSigned = false);
      _showSnack('Contract marked as signed');
    }
  }

  Future<void> _download(Contract contract) async {
    try {
      final url = await ref
          .read(contractRepositoryProvider)
          .createDownloadUrl(contract);
      if (url == null || url.isEmpty) {
        _showSnack('No signed document has been uploaded yet.');
        return;
      }

      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) _showSnack('Signed document could not be opened');
    } on ContractException catch (error) {
      if (mounted) _showSnack(error.message);
    }
  }

  void _refresh(String contractId) {
    ref.invalidate(contractProvider(contractId));
    ref.invalidate(contractsProvider);
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ContractFilter extends StatelessWidget {
  const _ContractFilter({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in contractFilterOptions.entries) ...[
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

class _ContractCard extends StatelessWidget {
  const _ContractCard({required this.contract});

  final Contract contract;

  @override
  Widget build(BuildContext context) {
    final date = contract.signedAt ?? contract.sentAt ?? contract.createdAt;
    return KCard(
      onTap: () => context.push('/contracts/${contract.id}'),
      accentColor: _statusColor(contract.effectiveStatus),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  contract.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.subtitle,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              KBadge(
                label: contractStatusLabel(contract.effectiveStatus),
                type: contract.statusBadge,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            contract.clientLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              _MetaChip(icon: Iconsax.box, label: contract.projectLabel),
              _MetaChip(
                icon: Iconsax.calendar,
                label: DateFormat('MMM d, y').format(date),
              ),
              if (contract.hasSignedDocument)
                const _MetaChip(
                  icon: Iconsax.document_download,
                  label: 'Signed file',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ContractDocument extends StatelessWidget {
  const _ContractDocument({required this.contract});

  final Contract contract;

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
                    Text('Kurchu Contract', style: AppTypography.caption),
                    const SizedBox(height: AppSpacing.xs),
                    Text(contract.title, style: AppTypography.title),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              KBadge(
                label: contractStatusLabel(contract.effectiveStatus),
                type: contract.statusBadge,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          _InfoRow(label: 'Client', value: contract.clientLabel),
          _InfoRow(label: 'Project', value: contract.projectLabel),
          _InfoRow(
            label: 'Sent',
            value: contract.sentAt == null
                ? 'Not sent'
                : DateFormat('MMM d, y').format(contract.sentAt!),
          ),
          _InfoRow(
            label: 'Expires',
            value: contract.expiresAt == null
                ? 'No expiry'
                : DateFormat('MMM d, y').format(contract.expiresAt!),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Contract Content', style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.xs),
          Text(contract.content, style: AppTypography.body),
        ],
      ),
    );
  }
}

class _SignatureStatusCard extends StatelessWidget {
  const _SignatureStatusCard({
    required this.contract,
    required this.canMarkSigned,
    required this.isUploading,
    required this.isMarkingSigned,
    required this.onUpload,
    required this.onMarkSigned,
  });

  final Contract contract;
  final bool canMarkSigned;
  final bool isUploading;
  final bool isMarkingSigned;
  final VoidCallback onUpload;
  final VoidCallback onMarkSigned;

  @override
  Widget build(BuildContext context) {
    final isSigned = contract.effectiveStatus == 'signed';
    final statusText = isSigned
        ? 'Signed on ${DateFormat('MMM d, y').format(contract.signedAt ?? contract.updatedAt)}'
        : 'Awaiting signature';

    return KCard(
      accentColor: isSigned ? AppColors.successGreen : AppColors.warningAmber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isSigned ? Iconsax.tick_circle : Iconsax.document_text,
                color: isSigned
                    ? AppColors.successGreen
                    : AppColors.warningAmber,
                size: 22,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Signature Status', style: AppTypography.subtitle),
                    Text(statusText, style: AppTypography.caption),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          KButton(
            label: 'Upload Signed Document',
            icon: Iconsax.document_upload,
            type: KButtonType.secondary,
            isLoading: isUploading,
            onTap: isUploading ? null : onUpload,
          ),
          if (canMarkSigned) ...[
            const SizedBox(height: AppSpacing.sm),
            KButton(
              label: 'Mark as Signed',
              icon: Iconsax.tick_circle,
              isLoading: isMarkingSigned,
              onTap: isSigned || isMarkingSigned ? null : onMarkSigned,
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 78, child: Text(label, style: AppTypography.caption)),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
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

class _ContractLoadingList extends StatelessWidget {
  const _ContractLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        KShimmer(child: SizedBox(height: 76, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 108, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 108, width: double.infinity)),
      ],
    );
  }
}

Color _statusColor(String status) {
  return switch (status) {
    'signed' => AppColors.successGreen,
    'expired' => AppColors.errorRed,
    'sent' => AppColors.primaryBlue,
    _ => AppColors.mediumGray,
  };
}
