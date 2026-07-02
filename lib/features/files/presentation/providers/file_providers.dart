import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/file_repository.dart';
import '../../domain/file_models.dart';

final fileRepositoryProvider = Provider<FileRepository>((ref) {
  return FileRepository();
});

final filesProvider = FutureProvider<List<VaultFile>>((ref) {
  return ref.watch(fileRepositoryProvider).getFiles();
});

final fileProvider = FutureProvider.family<VaultFile?, String>((ref, id) {
  return ref.watch(fileRepositoryProvider).getFile(id);
});

final fileClientOptionsProvider = FutureProvider<List<FileClientOption>>((ref) {
  return ref.watch(fileRepositoryProvider).getClientOptions();
});

final fileProjectOptionsProvider = FutureProvider<List<FileProjectOption>>((
  ref,
) {
  return ref.watch(fileRepositoryProvider).getProjectOptions();
});
