import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/services/file_service.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_search_bar.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../data/file_repository.dart';
import '../../domain/file_models.dart';
import '../providers/file_providers.dart';

class FilesScreen extends ConsumerStatefulWidget {
  const FilesScreen({super.key});

  @override
  ConsumerState<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends ConsumerState<FilesScreen> {
  var _filter = 'all';
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final files = ref.watch(filesProvider);

    return Scaffold(
      appBar: KAppBar(
        title: 'Documents',
        actions: [
          IconButton(
            tooltip: 'Upload File',
            icon: const Icon(Iconsax.document_upload, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/files/upload'),
          ),
        ],
      ),
      body: files.when(
        data: (items) {
          final filtered = _filterFiles(items);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(filesProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KSearchBar(
                  hint: 'Search documents',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: AppSpacing.sm),
                _FileFilter(
                  value: _filter,
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  KEmptyState(
                    icon: Iconsax.folder,
                    title: 'No documents found',
                    subtitle:
                        'Upload files after Supabase Storage is deployed.',
                    actionLabel: 'Upload File',
                    onAction: () => context.push('/files/upload'),
                  )
                else
                  for (final file in filtered) ...[
                    _FileSlidableCard(
                      file: file,
                      onOpen: () => _openFile(file),
                      onShare: () => _shareFile(file),
                      onDelete: () => _deleteFile(file),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _FileLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Documents could not load',
          onRetry: () => ref.invalidate(filesProvider),
        ),
      ),
    );
  }

  List<VaultFile> _filterFiles(List<VaultFile> files) {
    final normalizedQuery = _query.trim().toLowerCase();
    return files.where((file) {
      final filterMatches = switch (_filter) {
        'client' => file.clientId != null || file.visibility == 'client',
        'project' => file.projectId != null,
        'contract' => file.type == 'contract',
        'invoice' => file.type == 'invoice',
        'deliverable' => file.type == 'deliverable',
        _ => true,
      };
      final queryMatches =
          normalizedQuery.isEmpty ||
          file.name.toLowerCase().contains(normalizedQuery) ||
          (file.projectName ?? '').toLowerCase().contains(normalizedQuery) ||
          (file.clientName ?? '').toLowerCase().contains(normalizedQuery);
      return filterMatches && queryMatches;
    }).toList();
  }

  Future<void> _openFile(VaultFile file) async {
    try {
      final url = await ref.read(fileRepositoryProvider).createSignedUrl(file);
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) _showSnack('File link could not be opened');
    } on FileVaultException catch (error) {
      if (mounted) _showSnack(error.message);
    }
  }

  Future<void> _shareFile(VaultFile file) async {
    try {
      final url = await ref.read(fileRepositoryProvider).createSignedUrl(file);
      await SharePlus.instance.share(ShareParams(text: '${file.name}\n$url'));
    } on FileVaultException catch (error) {
      if (mounted) _showSnack(error.message);
    }
  }

  Future<void> _deleteFile(VaultFile file) async {
    try {
      await ref.read(fileRepositoryProvider).deleteFile(file);
      ref.invalidate(filesProvider);
      if (mounted) _showSnack('File deleted');
    } on FileVaultException catch (error) {
      if (mounted) _showSnack(error.message);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class UploadFileScreen extends ConsumerStatefulWidget {
  const UploadFileScreen({super.key});

  @override
  ConsumerState<UploadFileScreen> createState() => _UploadFileScreenState();
}

class _UploadFileScreenState extends ConsumerState<UploadFileScreen> {
  PlatformFile? _selectedFile;
  String? _clientId;
  String? _projectId;
  var _fileType = 'document';
  var _visibility = 'internal';
  var _isUploading = false;

  @override
  Widget build(BuildContext context) {
    final clients = ref.watch(fileClientOptionsProvider);
    final projects = ref.watch(fileProjectOptionsProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Upload File', showBack: true),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _FilePickerCard(file: _selectedFile, onPick: _pickFile),
          const SizedBox(height: AppSpacing.md),
          clients.when(
            data: (options) => _ClientDropdown(
              value: _clientId,
              options: options,
              onChanged: (value) => setState(() {
                _clientId = value;
                _projectId = null;
              }),
            ),
            loading: () => KShimmer.messageCard(),
            error: (_, _) => const SizedBox.shrink(),
          ),
          const SizedBox(height: AppSpacing.md),
          projects.when(
            data: (options) {
              final filtered = _clientId == null
                  ? options
                  : options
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
          Text('File Type', style: AppTypography.caption),
          const SizedBox(height: AppSpacing.xs),
          _TypeSelector(
            value: _fileType,
            onChanged: (value) => setState(() => _fileType = value),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Visibility', style: AppTypography.caption),
          const SizedBox(height: AppSpacing.xs),
          _VisibilitySelector(
            value: _visibility,
            onChanged: (value) => setState(() => _visibility = value),
          ),
          const SizedBox(height: AppSpacing.xl),
          if (_isUploading) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: AppSpacing.md),
          ],
          KButton(
            label: 'Upload',
            icon: Iconsax.document_upload,
            isLoading: _isUploading,
            onTap: _selectedFile == null || _isUploading ? null : _uploadFile,
          ),
        ],
      ),
    );
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(withData: false);
    if (result == null || result.files.isEmpty) return;

    final file = result.files.single;
    if (file.size > FileService.maxUploadBytes) {
      _showSnack('File exceeds the 50MB upload limit.');
      return;
    }

    setState(() {
      _selectedFile = file;
      _fileType = inferFileType(name: file.name, mimeType: file.extension);
    });
  }

  Future<void> _uploadFile() async {
    final file = _selectedFile;
    if (file == null) return;
    final path = file.path;
    if (path == null || path.isEmpty) {
      _showSnack('Selected file path is not available on this device.');
      return;
    }

    setState(() => _isUploading = true);
    try {
      final uploaded = await ref
          .read(fileRepositoryProvider)
          .uploadFile(
            FileUploadDraft(
              name: file.name,
              localPath: path,
              sizeBytes: file.size,
              type: _fileType,
              visibility: _visibility,
              clientId: _clientId,
              projectId: _projectId,
            ),
          );
      ref.invalidate(filesProvider);
      if (!mounted) return;
      context.go('/files/${uploaded.id}');
    } on FileVaultException catch (error) {
      if (mounted) _showSnack(error.message);
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class FileDetailScreen extends ConsumerWidget {
  const FileDetailScreen({super.key, required this.fileId});

  final String fileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = ref.watch(fileProvider(fileId));

    return Scaffold(
      appBar: const KAppBar(title: 'File Detail', showBack: true),
      body: file.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.folder,
              title: 'File not found',
              subtitle: 'This file may have been deleted.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _FilePreview(file: item),
              const SizedBox(height: AppSpacing.md),
              _FileMetadata(file: item),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: KButton(
                      label: 'Download',
                      icon: Iconsax.document_download,
                      onTap: () => _openFile(context, ref, item),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: KButton(
                      label: 'Share',
                      icon: Iconsax.share,
                      type: KButtonType.secondary,
                      onTap: () => _shareFile(context, ref, item),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              KButton(
                label: 'Delete',
                icon: Iconsax.trash,
                type: KButtonType.destructive,
                onTap: () => _deleteFile(context, ref, item),
              ),
            ],
          );
        },
        loading: () => const _FileLoadingList(),
        error: (_, _) => KErrorState(
          message: 'File could not load',
          onRetry: () => ref.invalidate(fileProvider(fileId)),
        ),
      ),
    );
  }

  Future<void> _openFile(
    BuildContext context,
    WidgetRef ref,
    VaultFile file,
  ) async {
    try {
      final url = await ref.read(fileRepositoryProvider).createSignedUrl(file);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } on FileVaultException catch (error) {
      if (context.mounted) _showSnack(context, error.message);
    }
  }

  Future<void> _shareFile(
    BuildContext context,
    WidgetRef ref,
    VaultFile file,
  ) async {
    try {
      final url = await ref.read(fileRepositoryProvider).createSignedUrl(file);
      await SharePlus.instance.share(ShareParams(text: '${file.name}\n$url'));
    } on FileVaultException catch (error) {
      if (context.mounted) _showSnack(context, error.message);
    }
  }

  Future<void> _deleteFile(
    BuildContext context,
    WidgetRef ref,
    VaultFile file,
  ) async {
    try {
      await ref.read(fileRepositoryProvider).deleteFile(file);
      ref.invalidate(filesProvider);
      if (context.mounted) context.go('/files');
    } on FileVaultException catch (error) {
      if (context.mounted) _showSnack(context, error.message);
    }
  }

  void _showSnack(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _FileSlidableCard extends StatelessWidget {
  const _FileSlidableCard({
    required this.file,
    required this.onOpen,
    required this.onShare,
    required this.onDelete,
  });

  final VaultFile file;
  final VoidCallback onOpen;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Slidable(
      key: ValueKey(file.id),
      endActionPane: ActionPane(
        motion: const ScrollMotion(),
        extentRatio: 0.72,
        children: [
          SlidableAction(
            onPressed: (_) => onOpen(),
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: AppColors.white,
            icon: Iconsax.document_download,
            label: 'Open',
          ),
          SlidableAction(
            onPressed: (_) => onShare(),
            backgroundColor: AppColors.infoPurple,
            foregroundColor: AppColors.white,
            icon: Iconsax.share,
            label: 'Share',
          ),
          SlidableAction(
            onPressed: (_) => onDelete(),
            backgroundColor: AppColors.errorRed,
            foregroundColor: AppColors.white,
            icon: Iconsax.trash,
            label: 'Delete',
          ),
        ],
      ),
      child: _FileCard(file: file),
    );
  }
}

class _FileCard extends StatelessWidget {
  const _FileCard({required this.file});

  final VaultFile file;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/files/${file.id}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FileIcon(file: file),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.subtitle,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${file.displaySize} • ${file.displayUploader} • ${DateFormat('MMM d').format(file.createdAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    KBadge(
                      label: fileTypeLabel(file.type),
                      type: file.typeBadge,
                    ),
                    KBadge(
                      label: fileVisibilityLabel(file.visibility),
                      type: file.visibilityBadge,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilePreview extends ConsumerWidget {
  const _FilePreview({required this.file});

  final VaultFile file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (file.isPdf && file.localPath != null) {
      return SizedBox(height: 420, child: PDFView(filePath: file.localPath!));
    }

    if (file.isImage) {
      return FutureBuilder<String>(
        future: ref.read(fileRepositoryProvider).createSignedUrl(file),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const KCard(
              child: SizedBox(
                height: 220,
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }

          return ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            child: SizedBox(
              height: 320,
              child: InteractiveViewer(
                child: Image.network(
                  snapshot.data!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => _GenericPreview(file: file),
                ),
              ),
            ),
          );
        },
      );
    }

    return _GenericPreview(file: file);
  }
}

class _GenericPreview extends StatelessWidget {
  const _GenericPreview({required this.file});

  final VaultFile file;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.primaryBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FileIcon(file: file, size: 48),
          const SizedBox(height: AppSpacing.md),
          Text(file.name, style: AppTypography.title),
          const SizedBox(height: AppSpacing.xs),
          Text(fileTypeLabel(file.type), style: AppTypography.caption),
        ],
      ),
    );
  }
}

class _FileMetadata extends StatelessWidget {
  const _FileMetadata({required this.file});

  final VaultFile file;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Metadata', style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.sm),
          _InfoRow(label: 'Name', value: file.name),
          _InfoRow(label: 'Type', value: fileTypeLabel(file.type)),
          _InfoRow(label: 'Size', value: file.displaySize),
          _InfoRow(label: 'Uploaded By', value: file.displayUploader),
          _InfoRow(
            label: 'Date',
            value: DateFormat('MMM d, y').format(file.createdAt),
          ),
          if (file.projectName != null)
            _InfoRow(label: 'Project', value: file.projectName!),
          if (file.clientName != null)
            _InfoRow(label: 'Client', value: file.clientName!),
          _InfoRow(
            label: 'Visibility',
            value: fileVisibilityLabel(file.visibility),
          ),
        ],
      ),
    );
  }
}

class _FilePickerCard extends StatelessWidget {
  const _FilePickerCard({required this.file, required this.onPick});

  final PlatformFile? file;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: AppColors.primaryBlue,
      child: InkWell(
        onTap: onPick,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: Column(
            children: [
              const Icon(
                Iconsax.document_upload,
                size: 48,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                file == null ? 'Pick File' : file!.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.subtitle,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                file == null ? 'Max 50MB' : formatFileSize(file!.size),
                style: AppTypography.caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FileIcon extends StatelessWidget {
  const _FileIcon({required this.file, this.size = 42});

  final VaultFile file;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(file.type);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
      ),
      child: Icon(_iconFor(file.type), color: color, size: size * 0.5),
    );
  }
}

class _FileFilter extends StatelessWidget {
  const _FileFilter({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in fileFilterOptions.entries) ...[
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

class _TypeSelector extends StatelessWidget {
  const _TypeSelector({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final type in fileTypeValues)
          ChoiceChip(
            selected: value == type,
            label: Text(fileTypeLabel(type)),
            onSelected: (_) => onChanged(type),
          ),
      ],
    );
  }
}

class _VisibilitySelector extends StatelessWidget {
  const _VisibilitySelector({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final visibility in fileVisibilityValues)
          ChoiceChip(
            selected: value == visibility,
            label: Text(fileVisibilityLabel(visibility)),
            onSelected: (_) => onChanged(visibility),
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

  final String? value;
  final List<FileClientOption> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return _DropdownShell(
      label: 'Related Client',
      child: DropdownButtonFormField<String>(
        initialValue: value,
        hint: const Text('Optional'),
        items: [
          const DropdownMenuItem(value: '', child: Text('No client')),
          for (final option in options)
            DropdownMenuItem(value: option.id, child: Text(option.name)),
        ],
        onChanged: (value) => onChanged(value == '' ? null : value),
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
  final List<FileProjectOption> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return _DropdownShell(
      label: 'Related Project',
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: AppTypography.caption),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTypography.body,
            ),
          ),
        ],
      ),
    );
  }
}

class _FileLoadingList extends StatelessWidget {
  const _FileLoadingList();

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

IconData _iconFor(String type) {
  return switch (type) {
    'image' => Iconsax.image,
    'video' => Iconsax.video,
    'pdf' || 'contract' || 'invoice' => Iconsax.document_text,
    'deliverable' => Iconsax.archive_tick,
    'design' => Iconsax.eye,
    _ => Iconsax.folder,
  };
}

Color _colorFor(String type) {
  return switch (type) {
    'image' => AppColors.infoPurple,
    'video' => AppColors.errorRed,
    'pdf' || 'contract' || 'invoice' => AppColors.warningAmber,
    'deliverable' => AppColors.successGreen,
    _ => AppColors.primaryBlue,
  };
}
