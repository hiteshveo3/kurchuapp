import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/proposal_repository.dart';
import '../../domain/proposal_models.dart';

final proposalRepositoryProvider = Provider<ProposalRepository>((ref) {
  return ProposalRepository();
});

final proposalsProvider = FutureProvider<List<Proposal>>((ref) {
  return ref.watch(proposalRepositoryProvider).getProposals();
});

final proposalProvider = FutureProvider.family<Proposal?, String>((ref, id) {
  return ref.watch(proposalRepositoryProvider).getProposal(id);
});

final proposalPartyOptionsProvider = FutureProvider<List<ProposalPartyOption>>((
  ref,
) {
  return ref.watch(proposalRepositoryProvider).getPartyOptions();
});
