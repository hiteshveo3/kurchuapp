import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/route_guards.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_bottom_sheet.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../../../core/widgets/k_text_field.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../services/domain/service_models.dart';
import '../../../services/presentation/providers/service_providers.dart';
import '../../domain/booking_models.dart';
import '../providers/booking_providers.dart';

class BookConsultationScreen extends ConsumerStatefulWidget {
  const BookConsultationScreen({super.key, this.serviceId});

  final String? serviceId;

  @override
  ConsumerState<BookConsultationScreen> createState() =>
      _BookConsultationScreenState();
}

class _BookConsultationScreenState
    extends ConsumerState<BookConsultationScreen> {
  final _notesController = TextEditingController();

  String? _selectedServiceId;
  var _selectedDate = _nextBusinessDay(DateTime.now());
  var _selectedTime = consultationTimeSlots.first;
  var _meetingMode = 'video';
  var _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedServiceId = widget.serviceId;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = ref.watch(servicesProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Book a Consultation', showBack: true),
      body: services.when(
        data: (items) {
          if (items.isEmpty) {
            return const KEmptyState(
              icon: Iconsax.calendar,
              title: 'No services available',
              subtitle: 'Services will appear here when the catalog is ready.',
            );
          }

          final selectedId = _selectedServiceId ?? items.first.id;
          final selectedService =
              items.where((service) => service.id == selectedId).firstOrNull ??
              items.first;

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _ServiceDropdown(
                services: items,
                value: selectedService.id,
                onChanged: (value) =>
                    setState(() => _selectedServiceId = value),
              ),
              const SizedBox(height: AppSpacing.md),
              _DatePickerCard(date: _selectedDate, onTap: _pickDate),
              const SizedBox(height: AppSpacing.md),
              Text('Time Slot', style: AppTypography.subtitle),
              const SizedBox(height: AppSpacing.sm),
              _ChipWrap(
                values: consultationTimeSlots,
                selected: _selectedTime,
                onChanged: (value) => setState(() => _selectedTime = value),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Meeting Mode', style: AppTypography.subtitle),
              const SizedBox(height: AppSpacing.sm),
              for (final entry in meetingModes.entries) ...[
                _ModeCard(
                  id: entry.key,
                  label: entry.value,
                  selected: _meetingMode == entry.key,
                  onTap: () => setState(() => _meetingMode = entry.key),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.md),
              KTextField(
                label: 'Notes',
                hint: 'What should we discuss?',
                controller: _notesController,
                leadingIcon: Iconsax.document_text,
                maxLines: 4,
              ),
              const SizedBox(height: AppSpacing.xl),
              KButton(
                label: 'Confirm Booking',
                icon: Iconsax.tick_circle,
                isLoading: _isSubmitting,
                onTap: _isSubmitting
                    ? null
                    : () => _confirmBooking(selectedService),
              ),
            ],
          );
        },
        loading: () => const _BookingLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Booking form could not load',
          onRetry: () => ref.invalidate(servicesProvider),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      selectableDayPredicate: (date) {
        return date.weekday != DateTime.saturday &&
            date.weekday != DateTime.sunday;
      },
    );
    if (picked == null) return;
    setState(() => _selectedDate = picked);
  }

  Future<void> _confirmBooking(ServiceOffering service) async {
    setState(() => _isSubmitting = true);
    final booking = await ref
        .read(bookingRepositoryProvider)
        .createBooking(
          BookingDraft(
            serviceId: service.id,
            serviceName: service.name,
            preferredDate: _selectedDate,
            preferredTime: _selectedTime,
            meetingMode: _meetingMode,
            notes: _notesController.text,
          ),
        );

    ref.invalidate(bookingsProvider);
    ref.invalidate(bookingDetailProvider(booking.id));
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    context.go('/bookings/${booking.id}/confirmation');
  }
}

class BookingConfirmationScreen extends ConsumerWidget {
  const BookingConfirmationScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booking = ref.watch(bookingDetailProvider(bookingId));

    return Scaffold(
      appBar: const KAppBar(title: 'Booking Confirmation', showBack: true),
      body: booking.when(
        data: (item) {
          if (item == null) {
            return KEmptyState(
              icon: Iconsax.calendar,
              title: 'Booking not found',
              subtitle: 'This booking is not available.',
              actionLabel: 'View Services',
              onAction: () => context.go('/services'),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              KCard(
                child: Column(
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: AppColors.successBackground,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(
                        Iconsax.tick_circle,
                        size: 42,
                        color: AppColors.successGreen,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('Consultation Booked', style: AppTypography.title),
                    const SizedBox(height: AppSpacing.xs),
                    KBadge(label: item.id, type: KBadgeType.info),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _SummaryTile(
                icon: Iconsax.box,
                label: 'Service',
                value: item.serviceName,
              ),
              _SummaryTile(
                icon: Iconsax.calendar,
                label: 'Date',
                value: _date(item.preferredDate),
              ),
              _SummaryTile(
                icon: Iconsax.clock,
                label: 'Time',
                value: item.preferredTime,
              ),
              _SummaryTile(
                icon: _modeIcon(item.meetingMode),
                label: 'Mode',
                value: meetingModes[item.meetingMode] ?? item.meetingMode,
              ),
              _SummaryTile(
                icon: Iconsax.profile_2user,
                label: 'Agent',
                value: item.agentName,
              ),
              KCard(
                child: Row(
                  children: [
                    const Icon(
                      Iconsax.info_circle,
                      size: 20,
                      color: AppColors.primaryBlue,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: Text('Status', style: AppTypography.body)),
                    _StatusBadge(status: item.status),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              KButton(
                label: 'Add to Calendar',
                icon: Iconsax.calendar,
                type: KButtonType.secondary,
                onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Calendar export ready')),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              KButton(
                label: 'My Bookings',
                icon: Iconsax.calendar,
                type: KButtonType.ghost,
                onTap: () => context.go('/bookings'),
              ),
              const SizedBox(height: AppSpacing.sm),
              KButton(
                label: 'Back to Home',
                icon: Iconsax.home,
                onTap: () {
                  final user = ref.read(authControllerProvider).state.user;
                  context.go(user?.role.dashboardRoute ?? '/services');
                },
              ),
            ],
          );
        },
        loading: () => const _BookingLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Booking confirmation could not load',
          onRetry: () => ref.invalidate(bookingDetailProvider(bookingId)),
        ),
      ),
    );
  }
}

class MyBookingsScreen extends ConsumerStatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  ConsumerState<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends ConsumerState<MyBookingsScreen> {
  var _filter = 'upcoming';

  @override
  Widget build(BuildContext context) {
    final bookings = ref.watch(bookingsProvider);

    return Scaffold(
      appBar: KAppBar(
        title: 'My Bookings',
        actions: [
          IconButton(
            tooltip: 'New booking',
            icon: const Icon(Iconsax.add_circle, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/bookings/new'),
          ),
        ],
      ),
      body: bookings.when(
        data: (items) {
          final filtered = _filterBookings(items);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(bookingsProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _BookingFilter(
                  value: _filter,
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  KEmptyState(
                    icon: Iconsax.calendar,
                    title: 'No $_filter bookings',
                    subtitle: 'Your consultations will appear here.',
                    actionLabel: 'Book Consultation',
                    onAction: () => context.push('/bookings/new'),
                  )
                else
                  for (final booking in filtered) ...[
                    _BookingCard(
                      booking: booking,
                      onTap: () =>
                          context.push('/bookings/${booking.id}/confirmation'),
                      onCancel: booking.isCancelled || booking.isPast
                          ? null
                          : () => _confirmCancel(booking),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _BookingLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Bookings could not load',
          onRetry: () => ref.invalidate(bookingsProvider),
        ),
      ),
    );
  }

  List<ConsultationBooking> _filterBookings(List<ConsultationBooking> items) {
    return items.where((booking) {
      return switch (_filter) {
        'past' => booking.isPast,
        'cancelled' => booking.isCancelled,
        _ => !booking.isPast && !booking.isCancelled,
      };
    }).toList();
  }

  Future<void> _confirmCancel(ConsultationBooking booking) async {
    await showKBottomSheet<void>(
      context: context,
      title: 'Cancel Booking',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cancel ${booking.serviceName} on ${_date(booking.preferredDate)}?',
            style: AppTypography.body,
          ),
          const SizedBox(height: AppSpacing.lg),
          KButton(
            label: 'Cancel Booking',
            icon: Iconsax.close_circle,
            type: KButtonType.destructive,
            onTap: () async {
              await ref
                  .read(bookingRepositoryProvider)
                  .cancelBooking(booking.id);
              ref.invalidate(bookingsProvider);
              ref.invalidate(bookingDetailProvider(booking.id));
              if (!mounted) return;
              context.pop();
            },
          ),
        ],
      ),
    );
  }
}

class _ServiceDropdown extends StatelessWidget {
  const _ServiceDropdown({
    required this.services,
    required this.value,
    required this.onChanged,
  });

  final List<ServiceOffering> services;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Service Type', style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          key: ValueKey(value),
          initialValue: services.any((service) => service.id == value)
              ? value
              : services.first.id,
          items: [
            for (final service in services)
              DropdownMenuItem(value: service.id, child: Text(service.name)),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
          decoration: const InputDecoration(
            prefixIcon: Icon(Iconsax.box, size: 18),
          ),
        ),
      ],
    );
  }
}

class _DatePickerCard extends StatelessWidget {
  const _DatePickerCard({required this.date, required this.onTap});

  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: onTap,
      child: Row(
        children: [
          const Icon(Iconsax.calendar, size: 20, color: AppColors.primaryBlue),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Date', style: AppTypography.caption),
                Text(_date(date), style: AppTypography.body),
              ],
            ),
          ),
          const Icon(
            Iconsax.arrow_right,
            size: 18,
            color: AppColors.mediumGray,
          ),
        ],
      ),
    );
  }
}

class _ChipWrap extends StatelessWidget {
  const _ChipWrap({
    required this.values,
    required this.selected,
    required this.onChanged,
  });

  final List<String> values;
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final value in values)
          ChoiceChip(
            label: Text(value),
            selected: selected == value,
            onSelected: (_) => onChanged(value),
          ),
      ],
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.id,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String id;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: onTap,
      accentColor: selected ? AppColors.primaryBlue : null,
      child: Row(
        children: [
          Icon(_modeIcon(id), size: 20, color: AppColors.primaryBlue),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(label, style: AppTypography.body)),
          if (selected)
            const Icon(
              Iconsax.tick_circle,
              size: 18,
              color: AppColors.successGreen,
            ),
        ],
      ),
    );
  }
}

class _BookingFilter extends StatelessWidget {
  const _BookingFilter({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    const options = {
      'upcoming': 'Upcoming',
      'past': 'Past',
      'cancelled': 'Cancelled',
    };
    return Row(
      children: [
        for (final entry in options.entries) ...[
          ChoiceChip(
            label: Text(entry.value),
            selected: value == entry.key,
            onSelected: (_) => onChanged(entry.key),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.booking,
    required this.onTap,
    this.onCancel,
  });

  final ConsultationBooking booking;
  final VoidCallback onTap;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Iconsax.calendar,
                size: 20,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(booking.serviceName, style: AppTypography.body),
              ),
              _StatusBadge(status: booking.status),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${_date(booking.preferredDate)} • ${booking.preferredTime}',
            style: AppTypography.subtitle,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${meetingModes[booking.meetingMode] ?? booking.meetingMode} with ${booking.agentName}',
            style: AppTypography.caption,
          ),
          if (onCancel != null) ...[
            const SizedBox(height: AppSpacing.md),
            KButton(
              label: 'Cancel Booking',
              icon: Iconsax.close_circle,
              type: KButtonType.destructive,
              onTap: onCancel,
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: KCard(
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primaryBlue),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppTypography.caption),
                  Text(value, style: AppTypography.body),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final type = switch (status) {
      'confirmed' || 'completed' => KBadgeType.success,
      'cancelled' => KBadgeType.error,
      _ => KBadgeType.warning,
    };
    return KBadge(label: _label(status), type: type);
  }

  String _label(String value) {
    if (value.isEmpty) return 'Pending';
    return value
        .split('_')
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }
}

class _BookingLoadingList extends StatelessWidget {
  const _BookingLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        KShimmer(child: SizedBox(height: 76, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 132, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 132, width: double.infinity)),
      ],
    );
  }
}

IconData _modeIcon(String value) {
  return switch (value) {
    'phone' => Iconsax.call,
    'whatsapp' => Iconsax.message,
    'office' => Iconsax.location,
    _ => Iconsax.video_play,
  };
}

String _date(DateTime value) {
  return DateFormat('EEE, MMM d, yyyy').format(value);
}

DateTime _nextBusinessDay(DateTime value) {
  var date = DateTime(
    value.year,
    value.month,
    value.day,
  ).add(const Duration(days: 1));
  while (date.weekday == DateTime.saturday || date.weekday == DateTime.sunday) {
    date = date.add(const Duration(days: 1));
  }
  return date;
}
