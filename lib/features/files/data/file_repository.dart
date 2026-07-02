import 'dart:io';

import '../../../core/services/file_service.dart';
import '../../../core/services/supabase_service.dart';
import '../domain/file_models.dart';

class FileVaultException implements Exception {
  const FileVaultException(this.message);

  final String message;
}

class FileRepository {
  static const _defaultBucket = 'documents';
  static const _projectBucket = 'project-files';

  Future<List<VaultFile>> getFiles() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final rows = await client
            .from('files')
            .select(
              '*, clients(name, company_name), projects(name), profiles(full_name)',
            )
            .order('created_at', ascending: false);
        return rows
            .map((row) => VaultFile.fromMap(Map<String, dynamic>.from(row)))
            .toList();
      } catch (_) {}
    }

    return const [];
  }

  Future<VaultFile?> getFile(String id) async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final row = await client
            .from('files')
            .select(
              '*, clients(name, company_name), projects(name), profiles(full_name)',
            )
            .eq('id', id)
            .maybeSingle();
        if (row != null) {
          return VaultFile.fromMap(Map<String, dynamic>.from(row));
        }
      } catch (_) {}
    }

    return null;
  }

  Future<VaultFile> uploadFile(FileUploadDraft draft) async {
    final client = SupabaseService.client;
    if (client == null) {
      throw const FileVaultException('Supabase is required for file upload.');
    }

    if (draft.sizeBytes > FileService.maxUploadBytes) {
      throw const FileVaultException('File exceeds the 50MB upload limit.');
    }

    final source = File(draft.localPath);
    if (!await source.exists()) {
      throw const FileVaultException('Selected file could not be read.');
    }

    try {
      final companyId = await client.rpc('current_company_id');
      final userId = client.auth.currentUser?.id;
      if (userId == null) {
        throw const FileVaultException('Please log in again before uploading.');
      }

      final bucket = _bucketFor(draft);
      final storagePath =
          '$companyId/${DateTime.now().millisecondsSinceEpoch}_${_safeName(draft.name)}';

      await client.storage.from(bucket).upload(storagePath, source);

      final row = await client
          .from('files')
          .insert({
            'company_id': companyId,
            'project_id': _emptyToNull(draft.projectId),
            'client_id': _emptyToNull(draft.clientId),
            'uploaded_by': userId,
            'name': draft.name.trim(),
            'bucket': bucket,
            'path': storagePath,
            'mime_type': _emptyToNull(draft.mimeType),
            'size_bytes': draft.sizeBytes,
            'visibility': draft.visibility,
          })
          .select(
            '*, clients(name, company_name), projects(name), profiles(full_name)',
          )
          .single();

      return VaultFile.fromMap(Map<String, dynamic>.from(row));
    } on FileVaultException {
      rethrow;
    } catch (_) {
      throw const FileVaultException(
        'File upload could not finish. Check Supabase Storage and RLS setup.',
      );
    }
  }

  Future<String> createSignedUrl(VaultFile file) async {
    final client = SupabaseService.client;
    if (client == null) {
      throw const FileVaultException('Supabase is required to open files.');
    }

    try {
      return await client.storage
          .from(file.bucket)
          .createSignedUrl(file.path, 60 * 60);
    } catch (_) {
      throw const FileVaultException(
        'A secure file link could not be created.',
      );
    }
  }

  Future<void> deleteFile(VaultFile file) async {
    final client = SupabaseService.client;
    if (client == null) {
      throw const FileVaultException('Supabase is required to delete files.');
    }

    try {
      await client.storage.from(file.bucket).remove([file.path]);
      await client.from('files').delete().eq('id', file.id);
    } catch (_) {
      throw const FileVaultException(
        'File could not be deleted. Check your permissions.',
      );
    }
  }

  Future<List<FileClientOption>> getClientOptions() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final rows = await client
            .from('clients')
            .select('id, name, company_name')
            .order('name', ascending: true);
        return rows
            .map(
              (row) => FileClientOption(
                id: row['id']?.toString() ?? '',
                name:
                    (row['company_name'] ?? row['name'])?.toString() ??
                    'Client',
              ),
            )
            .where((option) => option.id.isNotEmpty)
            .toList();
      } catch (_) {}
    }

    return const [];
  }

  Future<List<FileProjectOption>> getProjectOptions() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final rows = await client
            .from('projects')
            .select('id, name, client_id')
            .order('name', ascending: true);
        return rows
            .map(
              (row) => FileProjectOption(
                id: row['id']?.toString() ?? '',
                name: row['name']?.toString() ?? 'Project',
                clientId: row['client_id']?.toString() ?? '',
              ),
            )
            .where((option) => option.id.isNotEmpty)
            .toList();
      } catch (_) {}
    }

    return const [];
  }

  String _bucketFor(FileUploadDraft draft) {
    if (draft.projectId != null && draft.projectId!.isNotEmpty) {
      return _projectBucket;
    }
    return _defaultBucket;
  }

  String _safeName(String value) {
    return value
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '-')
        .replaceAll(RegExp(r'-+'), '-');
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
