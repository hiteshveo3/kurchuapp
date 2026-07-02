import '../../../core/services/in_app_notification_service.dart';
import '../../../core/services/supabase_service.dart';
import '../domain/booking_models.dart';

class BookingRepository {
  static const _timeout = Duration(seconds: 8);

  Future<List<ConsultationBooking>> getBookings() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    final rows = await client
        .from('bookings')
        .select('*, services(name), profiles(full_name)')
        .order('preferred_date', ascending: false)
        .timeout(_timeout);
    return rows
        .map(
          (row) => ConsultationBooking.fromMap(Map<String, dynamic>.from(row)),
        )
        .where((booking) => booking.id.isNotEmpty)
        .toList();
  }

  Future<ConsultationBooking?> getBooking(String id) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    final row = await client
        .from('bookings')
        .select('*, services(name), profiles(full_name)')
        .eq('id', id)
        .maybeSingle()
        .timeout(_timeout);
    if (row == null) return null;
    return ConsultationBooking.fromMap(Map<String, dynamic>.from(row));
  }

  Future<ConsultationBooking> createBooking(BookingDraft draft) async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      throw StateError('Please log in before booking a consultation.');
    }

    try {
      final companyId = await client
          .rpc('current_company_id')
          .timeout(_timeout);
      final clientId = await _currentClientId();
      final row = await client
          .from('bookings')
          .insert({
            'company_id': companyId,
            'client_id': clientId,
            'service_id': draft.serviceId,
            'package_id': draft.packageId,
            'preferred_date': _dateOnly(draft.preferredDate),
            'preferred_time': draft.preferredTime,
            'timezone': 'Asia/Karachi',
            'meeting_mode': draft.meetingMode,
            'notes': _emptyToNull(draft.notes),
            'status': 'pending',
          })
          .select('*, services(name), profiles(full_name)')
          .single()
          .timeout(_timeout);
      final booking = ConsultationBooking.fromMap(
        Map<String, dynamic>.from(row),
      );
      await InAppNotificationService.notifyRoles(
        type: 'support_ticket',
        title: 'New consultation booking',
        body: '${booking.serviceName} consultation is waiting for review.',
        route: '/bookings/${booking.id}/confirmation',
        roles: const ['admin', 'sales_agent', 'support_agent'],
      );
      return booking;
    } catch (error) {
      throw StateError('Booking could not be created: $error');
    }
  }

  Future<void> cancelBooking(String id) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    await client
        .from('bookings')
        .update({
          'status': 'cancelled',
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', id)
        .timeout(_timeout);
  }

  Future<String?> _currentClientId() async {
    final client = SupabaseService.client;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return null;

    final row = await client
        .from('clients')
        .select('id')
        .eq('profile_id', userId)
        .maybeSingle()
        .timeout(_timeout);
    return row?['id']?.toString();
  }

  String _dateOnly(DateTime value) {
    return DateTime(
      value.year,
      value.month,
      value.day,
    ).toIso8601String().split('T').first;
  }

  String? _emptyToNull(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return trimmed;
  }
}
