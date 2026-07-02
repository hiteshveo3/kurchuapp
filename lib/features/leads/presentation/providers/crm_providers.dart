import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/crm_repository.dart';
import '../../domain/crm_models.dart';

final crmRepositoryProvider = Provider<CrmRepository>((ref) {
  return CrmRepository();
});

final leadsProvider = FutureProvider<List<CrmLead>>((ref) {
  return ref.watch(crmRepositoryProvider).getLeads();
});

final leadProvider = FutureProvider.family<CrmLead?, String>((ref, id) {
  return ref.watch(crmRepositoryProvider).getLead(id);
});

final clientsProvider = FutureProvider<List<CrmClient>>((ref) {
  return ref.watch(crmRepositoryProvider).getClients();
});

final clientProvider = FutureProvider.family<CrmClient?, String>((ref, id) {
  return ref.watch(crmRepositoryProvider).getClient(id);
});
