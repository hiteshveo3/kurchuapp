import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/crypto_payment_repository.dart';

final cryptoPaymentRepositoryProvider = Provider<CryptoPaymentRepository>((
  ref,
) {
  return CryptoPaymentRepository();
});
