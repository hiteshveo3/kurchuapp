import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/booking_repository.dart';
import '../../domain/booking_models.dart';

final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  return BookingRepository();
});

final bookingsProvider = FutureProvider<List<ConsultationBooking>>((ref) {
  return ref.watch(bookingRepositoryProvider).getBookings();
});

final bookingDetailProvider =
    FutureProvider.family<ConsultationBooking?, String>((ref, bookingId) {
      return ref.watch(bookingRepositoryProvider).getBooking(bookingId);
    });
