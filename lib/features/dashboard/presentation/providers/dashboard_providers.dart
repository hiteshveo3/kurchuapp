import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/dashboard_repository.dart';
import '../../domain/dashboard_models.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository();
});

final adminDashboardProvider = FutureProvider<AdminDashboardData>((ref) {
  return ref.watch(dashboardRepositoryProvider).getAdminDashboard();
});

final clientDashboardProvider = FutureProvider<ClientDashboardData>((ref) {
  return ref.watch(dashboardRepositoryProvider).getClientDashboard();
});

final partnerDashboardProvider = FutureProvider<PartnerDashboardData>((ref) {
  return ref.watch(dashboardRepositoryProvider).getPartnerDashboard();
});

final teamDashboardProvider = FutureProvider<TeamDashboardData>((ref) {
  return ref.watch(dashboardRepositoryProvider).getTeamDashboard();
});
