import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'supabase_service.dart';

class OfflineSyncTask {
  const OfflineSyncTask({
    required this.id,
    required this.type,
    required this.payload,
    required this.createdAt,
    this.attempts = 0,
  });

  final String id;
  final String type;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final int attempts;

  factory OfflineSyncTask.fromJson(Map<String, dynamic> json) {
    return OfflineSyncTask(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      payload: Map<String, dynamic>.from(json['payload'] as Map? ?? {}),
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      attempts: int.tryParse(json['attempts']?.toString() ?? '') ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'payload': payload,
      'created_at': createdAt.toIso8601String(),
      'attempts': attempts,
    };
  }

  OfflineSyncTask incrementAttempt() {
    return OfflineSyncTask(
      id: id,
      type: type,
      payload: payload,
      createdAt: createdAt,
      attempts: attempts + 1,
    );
  }
}

class OfflineSyncService {
  OfflineSyncService._();

  static final instance = OfflineSyncService._();
  static const _key = 'offline_sync_queue';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<OfflineSyncTask> enqueue({
    required String type,
    required Map<String, dynamic> payload,
  }) async {
    final task = OfflineSyncTask(
      id: 'sync-${DateTime.now().microsecondsSinceEpoch}',
      type: type,
      payload: payload,
      createdAt: DateTime.now(),
    );
    final tasks = await getTasks();
    tasks.add(task);
    await _writeTasks(tasks);
    return task;
  }

  Future<List<OfflineSyncTask>> getTasks() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .map(
            (item) => OfflineSyncTask.fromJson(Map<String, dynamic>.from(item)),
          )
          .where((task) => task.id.isNotEmpty && task.type.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<int> pendingCount() async {
    return (await getTasks()).length;
  }

  Future<void> remove(String id) async {
    final tasks = await getTasks();
    tasks.removeWhere((task) => task.id == id);
    await _writeTasks(tasks);
  }

  Future<int> drain({
    required Future<bool> Function(OfflineSyncTask task) handler,
  }) async {
    final tasks = await getTasks();
    var completed = 0;
    final remaining = <OfflineSyncTask>[];

    for (final task in tasks) {
      try {
        final ok = await handler(task);
        if (ok) {
          completed++;
        } else {
          remaining.add(task.incrementAttempt());
        }
      } catch (_) {
        remaining.add(task.incrementAttempt());
      }
    }

    await _writeTasks(remaining);
    return completed;
  }

  Future<int> drainPendingToSupabase() async {
    return drain(handler: _syncTaskToSupabase);
  }

  Future<bool> _syncTaskToSupabase(OfflineSyncTask task) async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return false;

    return switch (task.type) {
      'service_requirement' => _syncServiceRequirement(task.payload),
      'booking_create' => _syncBooking(task.payload),
      _ => false,
    };
  }

  Future<bool> _syncServiceRequirement(Map<String, dynamic> payload) async {
    final client = SupabaseService.client;
    if (client == null) return false;

    final businessName = _string(payload['business_name']);
    if (businessName.isEmpty) return true;

    try {
      final companyId = await client.rpc('current_company_id');
      await client.from('leads').insert({
        'company_id': companyId,
        'name': businessName,
        'company_name': businessName,
        'country': _emptyToNull(_string(payload['country'])),
        'source': 'service_catalog_offline',
        'service_type': _string(payload['service_name']),
        'budget': _numOrNull(payload['budget']),
        'currency': 'USD',
        'status': 'new',
        'internal_notes': _serviceRequirementNotes(payload),
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _syncBooking(Map<String, dynamic> payload) async {
    final client = SupabaseService.client;
    if (client == null) return false;

    final serviceId = _emptyToNull(_string(payload['service_id']));
    final preferredDate = _emptyToNull(_string(payload['preferred_date']));
    final preferredTime = _string(payload['preferred_time']);
    if (preferredDate == null || preferredTime.isEmpty) return true;

    try {
      final companyId = await client.rpc('current_company_id');
      final clientId = await _currentClientId();
      await client.from('bookings').insert({
        'company_id': companyId,
        'client_id': clientId,
        'service_id': serviceId,
        'package_id': _emptyToNull(_string(payload['package_id'])),
        'preferred_date': preferredDate,
        'preferred_time': preferredTime,
        'timezone': _string(payload['timezone']).isEmpty
            ? 'Asia/Karachi'
            : _string(payload['timezone']),
        'meeting_mode': _string(payload['meeting_mode']).isEmpty
            ? 'video'
            : _string(payload['meeting_mode']),
        'notes': _emptyToNull(_string(payload['notes'])),
        'status': 'pending',
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _currentClientId() async {
    final client = SupabaseService.client;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return null;

    try {
      final row = await client
          .from('clients')
          .select('id')
          .eq('profile_id', userId)
          .maybeSingle();
      return row?['id']?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeTasks(List<OfflineSyncTask> tasks) async {
    await _storage.write(
      key: _key,
      value: jsonEncode([for (final task in tasks) task.toJson()]),
    );
  }

  String _serviceRequirementNotes(Map<String, dynamic> payload) {
    final lines = [
      'Business type: ${_string(payload['business_type'])}',
      if (_string(payload['website']).isNotEmpty)
        'Website: ${_string(payload['website'])}',
      'Timeline: ${_string(payload['timeline'])}',
      'Preferred contact: ${_string(payload['preferred_contact'])}',
      if (_string(payload['package_name']).isNotEmpty)
        'Selected package: ${_string(payload['package_name'])}',
      'Description: ${_string(payload['description'])}',
      if (_string(payload['notes']).isNotEmpty)
        'Notes: ${_string(payload['notes'])}',
      'Synced from offline queue.',
    ];
    return lines.join('\n');
  }

  String _string(Object? value) => value?.toString().trim() ?? '';

  String? _emptyToNull(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return trimmed;
  }

  num? _numOrNull(Object? value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '');
  }
}
