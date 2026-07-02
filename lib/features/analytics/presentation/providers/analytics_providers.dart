import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/analytics_repository.dart';
import '../../domain/analytics_models.dart';

final analyticsRepositoryProvider = Provider<AnalyticsRepository>((ref) {
  return AnalyticsRepository();
});

final businessOverviewProvider =
    FutureProvider.family<BusinessOverviewData, AnalyticsDateRange>((
      ref,
      range,
    ) {
      return ref.watch(analyticsRepositoryProvider).getBusinessOverview(range);
    });

final salesAnalyticsProvider =
    FutureProvider.family<SalesAnalyticsData, AnalyticsDateRange>((ref, range) {
      return ref.watch(analyticsRepositoryProvider).getSalesAnalytics(range);
    });

final referralAnalyticsProvider =
    FutureProvider.family<ReferralAnalyticsData, AnalyticsDateRange>((
      ref,
      range,
    ) {
      return ref.watch(analyticsRepositoryProvider).getReferralAnalytics(range);
    });

final projectAnalyticsProvider =
    FutureProvider.family<ProjectAnalyticsData, AnalyticsDateRange>((
      ref,
      range,
    ) {
      return ref.watch(analyticsRepositoryProvider).getProjectAnalytics(range);
    });
