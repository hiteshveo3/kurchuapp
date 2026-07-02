import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/team_repository.dart';
import '../../domain/team_models.dart';

final teamRepositoryProvider = Provider<TeamRepository>((ref) {
  return TeamRepository();
});

final teamMembersProvider = FutureProvider<List<TeamMember>>((ref) {
  return ref.watch(teamRepositoryProvider).getMembers();
});

final teamMemberProvider = FutureProvider.family<TeamMember?, String>((
  ref,
  id,
) {
  return ref.watch(teamRepositoryProvider).getMember(id);
});

final rolePermissionsProvider =
    FutureProvider.family<List<RolePermission>, String>((ref, role) {
      return ref.watch(teamRepositoryProvider).getRolePermissions(role);
    });
