import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'file_service.dart';
import 'supabase_service.dart';

class StorageUploadResult {
  const StorageUploadResult({required this.path, required this.url});

  final String path;
  final String url;
}

abstract final class StorageService {
  static const avatarMaxBytes = 350 * 1024;
  static const logoMaxBytes = 500 * 1024;
  static const avatarBucket = 'avatars';
  static const chatAttachmentBucket = 'chat-attachments';
  static const voiceNotesBucket = 'voice-notes';

  static Future<StorageUploadResult> uploadAvatar({
    required String userId,
    required XFile file,
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw const AuthException('Please log in before uploading a photo.');
    }

    final bytes = await file.readAsBytes();
    final compressed = _compressImage(bytes, maxBytes: avatarMaxBytes);
    final path = '$userId/avatar.jpg';

    await client.storage
        .from(avatarBucket)
        .uploadBinary(
          path,
          compressed,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );

    final publicUrl = client.storage.from(avatarBucket).getPublicUrl(path);
    final versionedUrl = Uri.parse(publicUrl).replace(
      queryParameters: {'v': DateTime.now().millisecondsSinceEpoch.toString()},
    );

    return StorageUploadResult(path: path, url: versionedUrl.toString());
  }

  static Future<StorageUploadResult> uploadChatAttachment({
    required String conversationId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (bytes.length > FileService.maxUploadBytes) {
      throw StateError('File is larger than the 50 MB upload limit.');
    }

    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw const AuthException('Please log in before uploading a file.');
    }

    final companyId = await client.rpc('current_company_id');
    final safeName = _safeFileName(fileName);
    final path =
        '$companyId/conversations/$conversationId/${DateTime.now().microsecondsSinceEpoch}-$safeName';

    await client.storage
        .from(chatAttachmentBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: _contentTypeFor(fileName),
            upsert: false,
          ),
        );

    final url = await signedUrl(bucket: chatAttachmentBucket, path: path);
    return StorageUploadResult(path: path, url: url);
  }

  static Future<StorageUploadResult> uploadVoiceNote({
    required String conversationId,
    required Uint8List bytes,
  }) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw const AuthException('Please log in before uploading a voice note.');
    }
    if (bytes.length > 10 * 1024 * 1024) {
      throw StateError('Voice note is larger than the 10 MB limit.');
    }

    final companyId = await client.rpc('current_company_id');
    final path =
        '$companyId/conversations/$conversationId/voice/${DateTime.now().microsecondsSinceEpoch}.m4a';

    await client.storage
        .from(voiceNotesBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'audio/mp4',
            upsert: false,
          ),
        );

    final url = await signedUrl(bucket: voiceNotesBucket, path: path);
    return StorageUploadResult(path: path, url: url);
  }

  static Future<String> signedUrl({
    required String bucket,
    required String path,
    int expiresIn = 604800,
  }) async {
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return path;
    return client.storage.from(bucket).createSignedUrl(path, expiresIn);
  }

  static Uint8List _compressImage(Uint8List bytes, {required int maxBytes}) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      if (bytes.length <= maxBytes) return bytes;
      throw const FormatException('Selected image is not supported.');
    }

    var resized = decoded;
    final longest = decoded.width > decoded.height
        ? decoded.width
        : decoded.height;
    if (longest > 720) {
      resized = img.copyResize(
        decoded,
        width: decoded.width >= decoded.height ? 720 : null,
        height: decoded.height > decoded.width ? 720 : null,
        interpolation: img.Interpolation.average,
      );
    }

    for (final quality in [82, 74, 66, 58, 50]) {
      final jpg = Uint8List.fromList(img.encodeJpg(resized, quality: quality));
      if (jpg.length <= maxBytes || quality == 50) return jpg;
    }

    return Uint8List.fromList(img.encodeJpg(resized, quality: 50));
  }

  static String _safeFileName(String value) {
    final trimmed = value.trim().isEmpty ? 'attachment' : value.trim();
    return trimmed.replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '-');
  }

  static String _contentTypeFor(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    return switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'pdf' => 'application/pdf',
      'txt' => 'text/plain',
      'csv' => 'text/csv',
      'mp3' => 'audio/mpeg',
      'm4a' => 'audio/mp4',
      'wav' => 'audio/wav',
      'mp4' => 'video/mp4',
      _ => 'application/octet-stream',
    };
  }
}
