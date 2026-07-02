import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/delivery_repository.dart';
import '../../domain/delivery_models.dart';

final deliveryRepositoryProvider = Provider<DeliveryRepository>((ref) {
  return DeliveryRepository();
});

final projectsProvider = FutureProvider<List<DeliveryProject>>((ref) {
  return ref.watch(deliveryRepositoryProvider).getProjects();
});

final projectProvider = FutureProvider.family<DeliveryProject?, String>((
  ref,
  id,
) {
  return ref.watch(deliveryRepositoryProvider).getProject(id);
});

final projectBundleProvider = FutureProvider.family<DeliveryBundle?, String>((
  ref,
  id,
) {
  return ref.watch(deliveryRepositoryProvider).getProjectBundle(id);
});

final projectMilestonesProvider =
    FutureProvider.family<List<DeliveryMilestone>, String>((ref, projectId) {
      return ref.watch(deliveryRepositoryProvider).getMilestones(projectId);
    });

final tasksProvider = FutureProvider<List<DeliveryTask>>((ref) {
  return ref.watch(deliveryRepositoryProvider).getTasks();
});

final projectTasksProvider = FutureProvider.family<List<DeliveryTask>, String>((
  ref,
  projectId,
) {
  return ref.watch(deliveryRepositoryProvider).getTasks(projectId: projectId);
});

final taskProvider = FutureProvider.family<DeliveryTask?, String>((ref, id) {
  return ref.watch(deliveryRepositoryProvider).getTask(id);
});

final clientOptionsProvider = FutureProvider<List<ClientOption>>((ref) {
  return ref.watch(deliveryRepositoryProvider).getClientOptions();
});
