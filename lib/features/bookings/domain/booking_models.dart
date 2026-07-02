class ConsultationBooking {
  const ConsultationBooking({
    required this.id,
    required this.serviceId,
    required this.serviceName,
    required this.preferredDate,
    required this.preferredTime,
    required this.meetingMode,
    required this.status,
    required this.agentName,
    this.notes,
    this.createdAt,
  });

  final String id;
  final String serviceId;
  final String serviceName;
  final DateTime preferredDate;
  final String preferredTime;
  final String meetingMode;
  final String status;
  final String agentName;
  final String? notes;
  final DateTime? createdAt;

  bool get isCancelled => status == 'cancelled';
  bool get isPast {
    final now = DateTime.now();
    final date = DateTime(
      preferredDate.year,
      preferredDate.month,
      preferredDate.day,
      23,
      59,
    );
    return date.isBefore(now) && status != 'pending' && status != 'confirmed';
  }

  factory ConsultationBooking.fromMap(Map<String, dynamic> map) {
    final service = map['services'];
    final agent = map['profiles'];
    return ConsultationBooking(
      id: map['id']?.toString() ?? '',
      serviceId: map['service_id']?.toString() ?? '',
      serviceName: service is Map
          ? service['name']?.toString() ?? 'Consultation'
          : map['service_name']?.toString() ?? 'Consultation',
      preferredDate:
          DateTime.tryParse(map['preferred_date']?.toString() ?? '') ??
          DateTime.now(),
      preferredTime: map['preferred_time']?.toString() ?? '10:00 AM',
      meetingMode: map['meeting_mode']?.toString() ?? 'video',
      status: map['status']?.toString() ?? 'pending',
      agentName: agent is Map
          ? agent['full_name']?.toString() ?? 'Kurchu Team'
          : map['agent_name']?.toString() ?? 'Kurchu Team',
      notes: _stringOrNull(map['notes']),
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? ''),
    );
  }

  ConsultationBooking copyWith({String? status}) {
    return ConsultationBooking(
      id: id,
      serviceId: serviceId,
      serviceName: serviceName,
      preferredDate: preferredDate,
      preferredTime: preferredTime,
      meetingMode: meetingMode,
      status: status ?? this.status,
      agentName: agentName,
      notes: notes,
      createdAt: createdAt,
    );
  }
}

class BookingDraft {
  const BookingDraft({
    required this.serviceId,
    required this.serviceName,
    this.packageId,
    required this.preferredDate,
    required this.preferredTime,
    required this.meetingMode,
    required this.notes,
  });

  final String serviceId;
  final String serviceName;
  final String? packageId;
  final DateTime preferredDate;
  final String preferredTime;
  final String meetingMode;
  final String notes;
}

const consultationTimeSlots = [
  '10:00 AM',
  '11:30 AM',
  '02:00 PM',
  '04:00 PM',
  '06:00 PM',
];

const meetingModes = {
  'video': 'Video Call',
  'phone': 'Phone Call',
  'whatsapp': 'WhatsApp',
  'office': 'Office Visit',
};

String? _stringOrNull(Object? value) {
  final text = value?.toString().trim();
  if (text == null || text.isEmpty) return null;
  return text;
}
