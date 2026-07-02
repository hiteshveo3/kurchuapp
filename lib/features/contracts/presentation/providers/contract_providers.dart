import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/contract_repository.dart';
import '../../domain/contract_models.dart';

final contractRepositoryProvider = Provider<ContractRepository>((ref) {
  return ContractRepository();
});

final contractsProvider = FutureProvider<List<Contract>>((ref) {
  return ref.watch(contractRepositoryProvider).getContracts();
});

final contractProvider = FutureProvider.family<Contract?, String>((ref, id) {
  return ref.watch(contractRepositoryProvider).getContract(id);
});
