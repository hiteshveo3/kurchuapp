import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/referrals_repository.dart';
import '../../domain/referral_models.dart';

final referralsRepositoryProvider = Provider<ReferralsRepository>((ref) {
  return ReferralsRepository();
});

final referralOverviewProvider = FutureProvider<ReferralOverview>((ref) {
  return ref.watch(referralsRepositoryProvider).getOverview();
});

final referralCodeProvider = FutureProvider<ReferralCode>((ref) {
  return ref.watch(referralsRepositoryProvider).getReferralCode();
});

final referredLeadsProvider = FutureProvider<List<ReferredLead>>((ref) {
  return ref.watch(referralsRepositoryProvider).getReferredLeads();
});

final commissionWalletProvider = FutureProvider<CommissionWallet>((ref) {
  return ref.watch(referralsRepositoryProvider).getWallet();
});

final commissionTransactionsProvider =
    FutureProvider<List<CommissionTransaction>>((ref) {
      return ref.watch(referralsRepositoryProvider).getTransactions();
    });

final withdrawalRequestsProvider = FutureProvider<List<WithdrawalRequest>>((
  ref,
) {
  return ref.watch(referralsRepositoryProvider).getWithdrawalRequests();
});
