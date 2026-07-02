import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/invoice_repository.dart';
import '../../domain/invoice_models.dart';

final invoiceRepositoryProvider = Provider<InvoiceRepository>((ref) {
  return InvoiceRepository();
});

final invoicesProvider = FutureProvider<List<Invoice>>((ref) {
  return ref.watch(invoiceRepositoryProvider).getInvoices();
});

final invoiceProvider = FutureProvider.family<Invoice?, String>((ref, id) {
  return ref.watch(invoiceRepositoryProvider).getInvoice(id);
});

final invoiceBundleProvider = FutureProvider.family<InvoiceBundle?, String>((
  ref,
  id,
) {
  return ref.watch(invoiceRepositoryProvider).getInvoiceBundle(id);
});

final invoicePaymentsProvider =
    FutureProvider.family<List<PaymentRecord>, String>((ref, invoiceId) {
      return ref.watch(invoiceRepositoryProvider).getPayments(invoiceId);
    });

final invoiceClientOptionsProvider = FutureProvider<List<InvoiceClientOption>>((
  ref,
) {
  return ref.watch(invoiceRepositoryProvider).getClientOptions();
});

final invoiceProjectOptionsProvider =
    FutureProvider<List<InvoiceProjectOption>>((ref) {
      return ref.watch(invoiceRepositoryProvider).getProjectOptions();
    });
