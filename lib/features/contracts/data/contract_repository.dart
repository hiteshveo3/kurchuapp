import 'dart:io';

import '../../../core/services/supabase_service.dart';
import '../domain/contract_models.dart';

class ContractException implements Exception {
  const ContractException(this.message);

  final String message;
}

class ContractRepository {
  static const _signedBucket = 'documents';
  final List<Contract> _localContracts = [];

  Future<List<Contract>> getContracts() async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final rows = await client
            .from('contracts')
            .select(_contractSelect)
            .order('updated_at', ascending: false);
        return rows
            .map((row) => Contract.fromMap(Map<String, dynamic>.from(row)))
            .toList();
      } catch (_) {}
    }

    return List.of(_localContracts)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<Contract?> getContract(String id) async {
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final row = await client
            .from('contracts')
            .select(_contractSelect)
            .eq('id', id)
            .maybeSingle();
        if (row != null) {
          return Contract.fromMap(Map<String, dynamic>.from(row));
        }
      } catch (_) {}
    }

    return _localContracts.where((contract) => contract.id == id).firstOrNull;
  }

  Future<Contract?> markSigned(String id) async {
    final now = DateTime.now();
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final row = await client
            .from('contracts')
            .update({
              'status': 'signed',
              'signed_at': now.toIso8601String(),
              'updated_at': now.toIso8601String(),
            })
            .eq('id', id)
            .select(_contractSelect)
            .single();
        return Contract.fromMap(Map<String, dynamic>.from(row));
      } catch (_) {}
    }

    final index = _localContracts.indexWhere((contract) => contract.id == id);
    if (index == -1) return null;

    final updated = _localContracts[index].copyWith(
      status: 'signed',
      signedAt: now,
      updatedAt: now,
    );
    _localContracts[index] = updated;
    return updated;
  }

  Future<Contract?> uploadSignedDocument({
    required String contractId,
    required String localPath,
    required String fileName,
  }) async {
    final source = File(localPath);
    if (!await source.exists()) {
      throw const ContractException(
        'Selected signed document could not be read.',
      );
    }

    final now = DateTime.now();
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final companyId = await client.rpc('current_company_id');
        final storagePath =
            '$companyId/contracts/$contractId/${now.millisecondsSinceEpoch}_${_safeName(fileName)}';

        await client.storage.from(_signedBucket).upload(storagePath, source);

        final row = await client
            .from('contracts')
            .update({
              'status': 'signed',
              'signed_at': now.toIso8601String(),
              'signed_document_bucket': _signedBucket,
              'signed_document_path': storagePath,
              'signed_document_url': null,
              'updated_at': now.toIso8601String(),
            })
            .eq('id', contractId)
            .select(_contractSelect)
            .single();
        return Contract.fromMap(Map<String, dynamic>.from(row));
      } catch (_) {
        throw const ContractException(
          'Signed document upload failed. Check Storage bucket and RLS setup.',
        );
      }
    }

    final index = _localContracts.indexWhere(
      (contract) => contract.id == contractId,
    );
    if (index == -1) {
      throw const ContractException(
        'Supabase is required for document upload.',
      );
    }

    final updated = _localContracts[index].copyWith(
      status: 'signed',
      signedAt: now,
      signedDocumentUrl: localPath,
      updatedAt: now,
    );
    _localContracts[index] = updated;
    return updated;
  }

  Future<String?> createDownloadUrl(Contract contract) async {
    final bucket = contract.signedDocumentBucket;
    final path = contract.signedDocumentPath;
    if (bucket != null &&
        bucket.isNotEmpty &&
        path != null &&
        path.isNotEmpty) {
      final client = SupabaseService.client;
      if (client == null) {
        throw const ContractException(
          'Supabase is required to open this file.',
        );
      }

      try {
        return await client.storage.from(bucket).createSignedUrl(path, 60 * 60);
      } catch (_) {
        throw const ContractException(
          'Signed document link could not be created.',
        );
      }
    }

    final url = contract.signedDocumentUrl;
    if (url != null && url.isNotEmpty) return url;
    return null;
  }

  String _safeName(String value) {
    return value
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '-')
        .replaceAll(RegExp(r'-+'), '-');
  }
}

const _contractSelect = '*, clients(name, company_name), projects(name)';
