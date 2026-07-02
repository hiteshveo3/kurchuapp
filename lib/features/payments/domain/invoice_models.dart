import '../../../core/widgets/k_badge.dart';

const invoiceFilterOptions = {
  'all': 'All',
  'pending': 'Pending',
  'paid': 'Paid',
  'overdue': 'Overdue',
  'partially_paid': 'Partially Paid',
};

const invoiceStatusValues = [
  'draft',
  'sent',
  'paid',
  'partially_paid',
  'overdue',
  'cancelled',
  'payment_pending',
  'payment_failed',
  'refunded',
];

const paymentMethodValues = [
  'cash',
  'bank_transfer',
  'card',
  'stripe',
  'paypal',
  'wise',
  'local',
  'crypto',
];

String invoiceStatusLabel(String value) {
  return switch (value) {
    'draft' => 'Draft',
    'sent' => 'Sent',
    'paid' => 'Paid',
    'partially_paid' => 'Partially Paid',
    'overdue' => 'Overdue',
    'cancelled' => 'Cancelled',
    'payment_pending' => 'Payment Pending',
    'payment_failed' => 'Payment Failed',
    'refunded' => 'Refunded',
    _ => value.replaceAll('_', ' '),
  };
}

String paymentMethodLabel(String value) {
  return switch (value) {
    'cash' => 'Cash',
    'bank_transfer' => 'Bank Transfer',
    'card' => 'Card',
    'stripe' => 'Stripe',
    'paypal' => 'PayPal',
    'wise' => 'Wise',
    'local' => 'Local',
    'crypto' => 'Crypto',
    _ => value.replaceAll('_', ' '),
  };
}

class InvoiceLineItem {
  const InvoiceLineItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });

  final String name;
  final num quantity;
  final num unitPrice;

  num get total => quantity * unitPrice;

  Map<String, dynamic> toJson() {
    return {'name': name, 'quantity': quantity, 'unit_price': unitPrice};
  }

  factory InvoiceLineItem.fromJson(Map<String, dynamic> json) {
    return InvoiceLineItem(
      name:
          (json['name'] ?? json['service'] ?? json['title'])?.toString() ??
          'Service',
      quantity: _numOrDefault(json['quantity'] ?? json['qty'], 1),
      unitPrice: _numOrDefault(
        json['unit_price'] ?? json['amount'] ?? json['price'],
        0,
      ),
    );
  }
}

class Invoice {
  const Invoice({
    required this.id,
    required this.invoiceNumber,
    required this.currency,
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.total,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.clientId,
    this.clientName,
    this.clientEmail,
    this.clientAddress,
    this.clientTaxNumber,
    this.projectId,
    this.projectName,
    this.dueDate,
    this.notes,
    this.pdfUrl,
    this.pdfStoragePath,
    this.sentAt,
    this.viewedAt,
    this.lastSentTo,
    this.lastSendError,
    this.emailSentAt,
    this.items = const [],
    this.payments = const [],
  });

  final String id;
  final String? clientId;
  final String? clientName;
  final String? clientEmail;
  final String? clientAddress;
  final String? clientTaxNumber;
  final String? projectId;
  final String? projectName;
  final String invoiceNumber;
  final String currency;
  final num subtotal;
  final num discount;
  final num tax;
  final num total;
  final String status;
  final DateTime? dueDate;
  final String? notes;
  final String? pdfUrl;
  final String? pdfStoragePath;
  final DateTime? sentAt;
  final DateTime? viewedAt;
  final String? lastSentTo;
  final String? lastSendError;
  final DateTime? emailSentAt;
  final List<InvoiceLineItem> items;
  final List<PaymentRecord> payments;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get displayClient => clientName ?? 'Client';

  num get paidAmount {
    return payments.fold<num>(0, (sum, payment) => sum + payment.amount);
  }

  num get remainingAmount {
    final remaining = total - paidAmount;
    return remaining < 0 ? 0 : remaining;
  }

  bool get isOverdue {
    if (status == 'overdue') return true;
    if (status == 'paid') return false;
    return dueDate != null && DateTime.now().isAfter(dueDate!);
  }

  KBadgeType get statusBadge {
    return switch (effectiveStatus) {
      'paid' => KBadgeType.success,
      'partially_paid' => KBadgeType.info,
      'overdue' => KBadgeType.error,
      'sent' => KBadgeType.warning,
      'cancelled' => KBadgeType.error,
      'payment_failed' || 'refunded' => KBadgeType.error,
      'payment_pending' => KBadgeType.warning,
      _ => KBadgeType.draft,
    };
  }

  String get effectiveStatus {
    if (status == 'paid' || status == 'cancelled') return status;
    if (paidAmount > 0 && paidAmount < total) return 'partially_paid';
    if (isOverdue) return 'overdue';
    return status;
  }

  Invoice copyWith({
    String? status,
    List<PaymentRecord>? payments,
    DateTime? updatedAt,
  }) {
    return Invoice(
      id: id,
      clientId: clientId,
      clientName: clientName,
      clientEmail: clientEmail,
      clientAddress: clientAddress,
      clientTaxNumber: clientTaxNumber,
      projectId: projectId,
      projectName: projectName,
      invoiceNumber: invoiceNumber,
      currency: currency,
      subtotal: subtotal,
      discount: discount,
      tax: tax,
      total: total,
      status: status ?? this.status,
      dueDate: dueDate,
      notes: notes,
      pdfUrl: pdfUrl,
      pdfStoragePath: pdfStoragePath,
      sentAt: sentAt,
      viewedAt: viewedAt,
      lastSentTo: lastSentTo,
      lastSendError: lastSendError,
      emailSentAt: emailSentAt,
      items: items,
      payments: payments ?? this.payments,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Invoice.fromMap(Map<String, dynamic> map) {
    final client = map['clients'];
    final project = map['projects'];
    final rawItems = map['services'] ?? map['items'];
    final amount = _numOrDefault(map['total'] ?? map['amount'], 0);
    final parsedItems = _itemsFromRaw(rawItems, amount);
    final subtotal = _numOrDefault(
      map['subtotal'],
      parsedItems.fold<num>(0, (sum, item) => sum + item.total),
    );
    final discount = _numOrDefault(map['discount'], 0);
    final tax = _numOrDefault(map['tax'], 0);
    final rawPayments = map['payments'];

    return Invoice(
      id: map['id']?.toString() ?? '',
      clientId: map['client_id']?.toString(),
      clientName: client is Map
          ? (client['company_name'] ?? client['name'])?.toString()
          : null,
      clientEmail: client is Map ? client['email']?.toString() : null,
      clientAddress: client is Map
          ? (client['address'] ?? client['country'])?.toString()
          : null,
      clientTaxNumber: client is Map ? client['tax_number']?.toString() : null,
      projectId: map['project_id']?.toString(),
      projectName: project is Map ? project['name']?.toString() : null,
      invoiceNumber: map['invoice_number']?.toString() ?? 'INV',
      currency: map['currency']?.toString() ?? 'USD',
      subtotal: subtotal,
      discount: discount,
      tax: tax,
      total: amount == 0 ? subtotal - discount + tax : amount,
      status: map['status']?.toString() ?? 'draft',
      dueDate: _dateOrNull(map['due_date']),
      notes: map['notes']?.toString(),
      pdfUrl: map['pdf_url']?.toString(),
      pdfStoragePath: map['pdf_storage_path']?.toString(),
      sentAt: _dateOrNull(map['sent_at']),
      viewedAt: _dateOrNull(map['viewed_at']),
      lastSentTo: map['last_sent_to']?.toString(),
      lastSendError: map['last_send_error']?.toString(),
      emailSentAt: _dateOrNull(map['email_sent_at']),
      items: parsedItems,
      payments: rawPayments is List
          ? rawPayments
                .map(
                  (payment) => PaymentRecord.fromMap(
                    Map<String, dynamic>.from(payment as Map),
                  ),
                )
                .toList()
          : const [],
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
      updatedAt:
          _dateOrNull(map['updated_at']) ??
          _dateOrNull(map['created_at']) ??
          DateTime.now(),
    );
  }
}

class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.invoiceId,
    required this.amount,
    required this.method,
    required this.paidAt,
    required this.createdAt,
    this.transactionReference,
    this.proofUrl,
    this.recordedBy,
  });

  final String id;
  final String invoiceId;
  final num amount;
  final String method;
  final DateTime paidAt;
  final String? transactionReference;
  final String? proofUrl;
  final String? recordedBy;
  final DateTime createdAt;

  factory PaymentRecord.fromMap(Map<String, dynamic> map) {
    return PaymentRecord(
      id: map['id']?.toString() ?? '',
      invoiceId: map['invoice_id']?.toString() ?? '',
      amount: _numOrDefault(map['amount'], 0),
      method:
          (map['payment_method'] ?? map['method'])?.toString() ??
          'bank_transfer',
      paidAt:
          _dateOrNull(map['payment_date'] ?? map['paid_at']) ?? DateTime.now(),
      transactionReference: (map['transaction_reference'] ?? map['reference'])
          ?.toString(),
      proofUrl: map['proof_url']?.toString(),
      recordedBy: map['recorded_by']?.toString(),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class InvoiceDraft {
  const InvoiceDraft({
    required this.clientId,
    required this.currency,
    required this.items,
    required this.discount,
    required this.taxRate,
    required this.dueDate,
    this.projectId,
    this.notes,
  });

  final String clientId;
  final String? projectId;
  final String currency;
  final List<InvoiceLineItem> items;
  final num discount;
  final num taxRate;
  final DateTime dueDate;
  final String? notes;

  num get subtotal => items.fold<num>(0, (sum, item) => sum + item.total);
  num get tax => (subtotal - discount) * (taxRate / 100);
  num get total => subtotal - discount + tax;
}

class PaymentDraft {
  const PaymentDraft({
    required this.invoiceId,
    required this.amount,
    required this.paymentDate,
    required this.method,
    this.transactionReference,
    this.proofName,
  });

  final String invoiceId;
  final num amount;
  final DateTime paymentDate;
  final String method;
  final String? transactionReference;
  final String? proofName;
}

class InvoiceBundle {
  const InvoiceBundle({required this.invoice, required this.payments});

  final Invoice invoice;
  final List<PaymentRecord> payments;
}

class InvoicePdfResult {
  const InvoicePdfResult({required this.pdfUrl, this.storagePath});

  final String pdfUrl;
  final String? storagePath;

  factory InvoicePdfResult.fromMap(Map<String, dynamic> map) {
    return InvoicePdfResult(
      pdfUrl: map['pdf_url']?.toString() ?? '',
      storagePath: map['storage_path']?.toString(),
    );
  }
}

class InvoiceSendResult {
  const InvoiceSendResult({
    required this.pdfUrl,
    required this.emailSent,
    this.storagePath,
    this.emailSkippedReason,
    this.emailError,
  });

  final String pdfUrl;
  final String? storagePath;
  final bool emailSent;
  final String? emailSkippedReason;
  final String? emailError;

  bool get hasEmailIssue =>
      !emailSent &&
      ((emailSkippedReason?.isNotEmpty ?? false) ||
          (emailError?.isNotEmpty ?? false));

  factory InvoiceSendResult.fromMap(Map<String, dynamic> map) {
    return InvoiceSendResult(
      pdfUrl: map['pdf_url']?.toString() ?? '',
      storagePath: map['storage_path']?.toString(),
      emailSent: map['email_sent'] == true,
      emailSkippedReason: map['email_skipped_reason']?.toString(),
      emailError: map['email_error']?.toString(),
    );
  }
}

class InvoiceClientOption {
  const InvoiceClientOption({required this.id, required this.name});

  final String id;
  final String name;
}

class InvoiceProjectOption {
  const InvoiceProjectOption({
    required this.id,
    required this.name,
    required this.clientId,
  });

  final String id;
  final String name;
  final String clientId;
}

List<InvoiceLineItem> _itemsFromRaw(dynamic raw, num fallbackAmount) {
  if (raw is List && raw.isNotEmpty) {
    return raw
        .map(
          (item) =>
              InvoiceLineItem.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  return [
    InvoiceLineItem(
      name: 'Professional services',
      quantity: 1,
      unitPrice: fallbackAmount,
    ),
  ];
}

num _numOrDefault(dynamic value, num fallback) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value) ?? fallback;
  return fallback;
}

DateTime? _dateOrNull(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  return null;
}
