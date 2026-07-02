import '../../../core/services/in_app_notification_service.dart';
import '../../../core/services/supabase_service.dart';
import '../domain/invoice_models.dart';

class InvoiceRepository {
  static const _invoiceSelect =
      '*, clients(name, company_name, email, country), projects(name), payments(*)';

  Future<List<Invoice>> getInvoices() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    try {
      final rows = await client
          .from('invoices')
          .select(_invoiceSelect)
          .order('created_at', ascending: false);
      return rows
          .map((row) => Invoice.fromMap(Map<String, dynamic>.from(row)))
          .toList();
    } catch (error) {
      throw StateError('Invoices could not load: $error');
    }
  }

  Future<Invoice?> getInvoice(String id) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    try {
      final row = await client
          .from('invoices')
          .select(_invoiceSelect)
          .eq('id', id)
          .maybeSingle();
      if (row == null) return null;
      return Invoice.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      throw StateError('Invoice could not load: $error');
    }
  }

  Future<InvoiceBundle?> getInvoiceBundle(String id) async {
    final invoice = await getInvoice(id);
    if (invoice == null) return null;
    final payments = await getPayments(id);
    return InvoiceBundle(
      invoice: invoice.copyWith(payments: payments),
      payments: payments,
    );
  }

  Future<List<PaymentRecord>> getPayments(String invoiceId) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    try {
      final rows = await client
          .from('payments')
          .select()
          .eq('invoice_id', invoiceId);
      return rows
          .map((row) => PaymentRecord.fromMap(Map<String, dynamic>.from(row)))
          .toList()
        ..sort((a, b) => b.paidAt.compareTo(a.paidAt));
    } catch (error) {
      throw StateError('Payments could not load: $error');
    }
  }

  Future<Invoice> createInvoice(InvoiceDraft draft) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw StateError('Please log in before creating an invoice.');
    }

    try {
      final companyId = await client.rpc('current_company_id');
      final row = await client
          .from('invoices')
          .insert({
            'company_id': companyId,
            'client_id': draft.clientId,
            'project_id': _emptyToNull(draft.projectId),
            'invoice_number': _nextInvoiceNumber(),
            'currency': draft.currency,
            'items': draft.items.map((item) => item.toJson()).toList(),
            'subtotal': draft.subtotal,
            'discount': draft.discount,
            'tax': draft.tax,
            'tax_rate': draft.taxRate,
            'amount': draft.total,
            'status': 'draft',
            'due_date': _dateOnly(draft.dueDate),
            'notes': _emptyToNull(draft.notes),
          })
          .select(_invoiceSelect)
          .single();
      final invoice = Invoice.fromMap(Map<String, dynamic>.from(row));
      return invoice;
    } catch (error) {
      throw StateError('Invoice could not be created: $error');
    }
  }

  Future<InvoicePdfResult> generateInvoicePdf(String invoiceId) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw StateError('Please log in before generating a PDF.');
    }

    try {
      final response = await client.functions.invoke(
        'generate-invoice-pdf',
        body: {'invoice_id': invoiceId},
      );
      final data = response.data;
      if (data is! Map) throw StateError('PDF response was invalid.');
      final result = InvoicePdfResult.fromMap(Map<String, dynamic>.from(data));
      if (result.pdfUrl.isEmpty) throw StateError('PDF link was empty.');
      return result;
    } catch (error) {
      throw StateError('Invoice PDF could not be generated: $error');
    }
  }

  Future<InvoiceSendResult> sendInvoice(String invoiceId) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw StateError('Please log in before sending an invoice.');
    }

    try {
      final response = await client.functions.invoke(
        'send-invoice',
        body: {'invoice_id': invoiceId},
      );
      final data = response.data;
      if (data is! Map) throw StateError('Send response was invalid.');
      final result = InvoiceSendResult.fromMap(Map<String, dynamic>.from(data));
      if (result.pdfUrl.isEmpty) throw StateError('PDF link was empty.');
      return result;
    } catch (error) {
      throw StateError('Invoice could not be sent: $error');
    }
  }

  Future<PaymentRecord> recordPayment(PaymentDraft draft) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) {
      throw StateError('Please log in before recording a payment.');
    }

    try {
      final userId = client.auth.currentUser?.id;
      final row = await client
          .from('payments')
          .insert({
            'invoice_id': draft.invoiceId,
            'amount': draft.amount,
            'method': draft.method,
            'transaction_reference': _emptyToNull(draft.transactionReference),
            'paid_at': draft.paymentDate.toIso8601String(),
            'recorded_by': userId,
          })
          .select()
          .single();
      final payment = PaymentRecord.fromMap(Map<String, dynamic>.from(row));
      await _updateSupabaseInvoiceAfterPayment(draft.invoiceId);
      await _notifyPaymentRecorded(draft.invoiceId, payment);
      return payment;
    } catch (error) {
      throw StateError('Payment could not be recorded: $error');
    }
  }

  Future<void> markInvoicePaid(String invoiceId) async {
    final invoice = await getInvoiceBundle(invoiceId);
    if (invoice == null) return;
    final remaining = invoice.invoice.remainingAmount;
    if (remaining <= 0) return;

    await recordPayment(
      PaymentDraft(
        invoiceId: invoiceId,
        amount: remaining,
        paymentDate: DateTime.now(),
        method: 'bank_transfer',
        transactionReference: 'Marked paid',
      ),
    );
  }

  Future<List<InvoiceClientOption>> getClientOptions() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    try {
      final rows = await client
          .from('clients')
          .select('id, name, company_name')
          .order('name', ascending: true);
      return rows
          .map(
            (row) => InvoiceClientOption(
              id: row['id']?.toString() ?? '',
              name:
                  (row['company_name'] ?? row['name'])?.toString() ??
                  'Customer',
            ),
          )
          .where((option) => option.id.isNotEmpty)
          .toList();
    } catch (error) {
      throw StateError('Customers could not load: $error');
    }
  }

  Future<List<InvoiceProjectOption>> getProjectOptions() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    try {
      final rows = await client
          .from('projects')
          .select('id, name, client_id')
          .order('name', ascending: true);
      return rows
          .map(
            (row) => InvoiceProjectOption(
              id: row['id']?.toString() ?? '',
              name: row['name']?.toString() ?? 'Project',
              clientId: row['client_id']?.toString() ?? '',
            ),
          )
          .where((option) => option.id.isNotEmpty)
          .toList();
    } catch (error) {
      throw StateError('Projects could not load: $error');
    }
  }

  Future<void> _updateSupabaseInvoiceAfterPayment(String invoiceId) async {
    final client = SupabaseService.client;
    if (client == null) return;

    try {
      final invoice = await getInvoiceBundle(invoiceId);
      if (invoice == null) return;
      final status = invoice.invoice.remainingAmount <= 0
          ? 'paid'
          : 'partially_paid';
      await client
          .from('invoices')
          .update({
            'status': status,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', invoiceId);
    } catch (_) {}
  }

  String _nextInvoiceNumber() {
    return 'INV-${DateTime.now().millisecondsSinceEpoch}';
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  String _dateOnly(DateTime value) {
    return value.toIso8601String().split('T').first;
  }

  Future<void> _notifyInvoiceCreated(Invoice invoice) async {
    final clientId = invoice.clientId;
    if (clientId == null) return;

    final profileId = await InAppNotificationService.profileIdForClient(
      clientId,
    );
    if (profileId == null) return;

    await InAppNotificationService.notifyUser(
      profileId: profileId,
      type: 'invoice',
      title: 'Invoice ready',
      body: '${invoice.invoiceNumber} is ready for payment.',
      route: '/invoices/${invoice.id}',
    );
  }

  Future<void> _notifyPaymentRecorded(
    String invoiceId,
    PaymentRecord payment,
  ) async {
    final invoice = await getInvoice(invoiceId);
    if (invoice == null) return;

    final clientId = invoice.clientId;
    if (clientId != null) {
      final profileId = await InAppNotificationService.profileIdForClient(
        clientId,
      );
      if (profileId != null) {
        await InAppNotificationService.notifyUser(
          profileId: profileId,
          type: 'invoice',
          title: 'Payment recorded',
          body:
              '${invoice.invoiceNumber}: ${payment.amount.toStringAsFixed(2)} ${invoice.currency} received.',
          route: '/invoices/${invoice.id}',
        );
      }
    }

    await InAppNotificationService.notifyRoles(
      type: 'invoice',
      title: 'Payment recorded',
      body:
          '${invoice.invoiceNumber}: ${payment.amount.toStringAsFixed(2)} ${invoice.currency} received.',
      route: '/invoices/${invoice.id}',
      roles: const ['admin'],
    );
  }
}
