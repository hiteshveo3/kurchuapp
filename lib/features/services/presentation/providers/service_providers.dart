import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/service_repository.dart';
import '../../domain/service_models.dart';

final serviceRepositoryProvider = Provider<ServiceRepository>((ref) {
  return ServiceRepository();
});

final servicesProvider = FutureProvider<List<ServiceOffering>>((ref) {
  return ref.watch(serviceRepositoryProvider).getServices();
});

final serviceDetailProvider = FutureProvider.family<ServiceOffering?, String>((
  ref,
  serviceId,
) {
  return ref.watch(serviceRepositoryProvider).getService(serviceId);
});
