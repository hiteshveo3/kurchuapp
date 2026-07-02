import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';

class CryptoPaymentSession {
  const CryptoPaymentSession({
    required this.invoiceUrl,
    required this.status,
    this.providerInvoiceId,
    this.payCurrency,
    this.isTestMode = false,
    this.priceAmount,
    this.priceCurrency,
    this.minAmount,
    this.estimatedPayAmount,
    this.feePercent,
    this.reused = false,
  });

  final String invoiceUrl;
  final String status;
  final String? providerInvoiceId;
  final String? payCurrency;
  final bool isTestMode;
  final num? priceAmount;
  final String? priceCurrency;
  final num? minAmount;
  final num? estimatedPayAmount;
  final num? feePercent;
  final bool reused;

  factory CryptoPaymentSession.fromJson(Map<String, dynamic> json) {
    return CryptoPaymentSession(
      invoiceUrl: json['invoice_url']?.toString() ?? '',
      status: json['status']?.toString() ?? 'invoice_created',
      providerInvoiceId: json['provider_invoice_id']?.toString(),
      payCurrency: json['pay_currency']?.toString(),
      isTestMode: json['test_mode'] == true,
      priceAmount: _number(json['price_amount']),
      priceCurrency: json['price_currency']?.toString(),
      minAmount: _number(json['min_amount']),
      estimatedPayAmount: _number(json['estimated_pay_amount']),
      feePercent: _number(json['fee_percent']),
      reused: json['reused'] == true,
    );
  }
}

class CryptoPaymentStatus {
  const CryptoPaymentStatus({
    required this.invoiceId,
    required this.status,
    this.invoiceUrl,
    this.providerInvoiceId,
    this.providerPaymentId,
    this.priceAmount,
    this.priceCurrency,
    this.payAmount,
    this.actuallyPaid,
    this.payCurrency,
    this.payAddress,
    this.feePercent,
    this.isFeePaidByUser = true,
    this.isTestMode = false,
    this.refreshDelayed = false,
    this.updatedAt,
  });

  final String invoiceId;
  final String status;
  final String? invoiceUrl;
  final String? providerInvoiceId;
  final String? providerPaymentId;
  final num? priceAmount;
  final String? priceCurrency;
  final num? payAmount;
  final num? actuallyPaid;
  final String? payCurrency;
  final String? payAddress;
  final num? feePercent;
  final bool isFeePaidByUser;
  final bool isTestMode;
  final bool refreshDelayed;
  final DateTime? updatedAt;

  bool get isPaid => status == 'confirmed' || status == 'finished';

  bool get isTerminal =>
      isPaid ||
      status == 'failed' ||
      status == 'expired' ||
      status == 'refunded';

  factory CryptoPaymentStatus.fromJson(Map<String, dynamic> json) {
    return CryptoPaymentStatus(
      invoiceId: json['invoice_id']?.toString() ?? '',
      status: json['status']?.toString().toLowerCase() ?? 'unknown',
      invoiceUrl: json['invoice_url']?.toString(),
      providerInvoiceId: json['provider_invoice_id']?.toString(),
      providerPaymentId: json['provider_payment_id']?.toString(),
      priceAmount: _number(json['price_amount']),
      priceCurrency: json['price_currency']?.toString(),
      payAmount: _number(json['pay_amount']),
      actuallyPaid: _number(json['actually_paid']),
      payCurrency: json['pay_currency']?.toString(),
      payAddress: json['pay_address']?.toString(),
      feePercent: _number(json['fee_percent']),
      isFeePaidByUser: json['is_fee_paid_by_user'] != false,
      isTestMode: json['test_mode'] == true,
      refreshDelayed: json['refresh_delayed'] == true,
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
    );
  }
}

class CryptoPaymentException implements Exception {
  const CryptoPaymentException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CryptoPaymentRepository {
  Future<CryptoPaymentSession> createNowPaymentsInvoice({
    required String invoiceId,
    String? payCurrency,
  }) async {
    final client = SupabaseService.client;
    if (client == null) {
      throw const CryptoPaymentException('Supabase is not configured yet.');
    }
    await _ensureActiveSession();
    if (client.auth.currentUser == null) {
      throw const CryptoPaymentException(
        'Please log in with your Supabase account before starting payment.',
      );
    }

    try {
      final response = await client.functions
          .invoke(
            'create-nowpayments-invoice',
            body: {
              'invoice_id': invoiceId,
              if (payCurrency != null && payCurrency.trim().isNotEmpty)
                'pay_currency': payCurrency.trim().toLowerCase(),
            },
          )
          .timeout(const Duration(seconds: 25));
      final data = response.data;

      if (data is! Map) {
        throw const CryptoPaymentException(
          'Payment server response was empty.',
        );
      }

      final session = CryptoPaymentSession.fromJson(
        Map<String, dynamic>.from(data),
      );
      if (session.invoiceUrl.isEmpty) {
        throw const CryptoPaymentException('Checkout URL was not returned.');
      }

      return session;
    } catch (error) {
      if (error is CryptoPaymentException) rethrow;
      throw CryptoPaymentException(_messageFromError(error));
    }
  }

  Future<CryptoPaymentStatus?> getPaymentStatus(String invoiceId) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    try {
      final row = await client
          .from('crypto_payments')
          .select(
            'invoice_id, provider_invoice_id, provider_payment_id, status, '
            'price_amount, price_currency, pay_amount, actually_paid, '
            'pay_currency, pay_address, invoice_url, fee_percent, '
            'is_fee_paid_by_user, updated_at',
          )
          .eq('invoice_id', invoiceId)
          .eq('provider', 'nowpayments')
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle()
          .timeout(const Duration(seconds: 12));
      if (row == null) return null;
      return CryptoPaymentStatus.fromJson(Map<String, dynamic>.from(row));
    } catch (error) {
      throw CryptoPaymentException(_messageFromError(error));
    }
  }

  Future<CryptoPaymentStatus?> refreshPaymentStatus(String invoiceId) async {
    final client = SupabaseService.client;
    if (client == null) {
      throw const CryptoPaymentException('Supabase is not configured yet.');
    }
    await _ensureActiveSession();
    if (client.auth.currentUser == null) {
      throw const CryptoPaymentException(
        'Please log in before refreshing payment status.',
      );
    }

    try {
      final response = await client.functions
          .invoke(
            'refresh-nowpayments-payment',
            body: {'invoice_id': invoiceId},
          )
          .timeout(const Duration(seconds: 25));
      if (response.data is! Map) return getPaymentStatus(invoiceId);
      final data = Map<String, dynamic>.from(response.data as Map);
      if (data['status']?.toString() == 'not_started') return null;
      return CryptoPaymentStatus.fromJson(data);
    } catch (error) {
      if (error is CryptoPaymentException) rethrow;
      throw CryptoPaymentException(_messageFromError(error));
    }
  }

  String _messageFromError(Object error) {
    final details = error is FunctionException ? error.details : null;
    final providerMessage = details is Map
        ? details['error']?.toString().trim()
        : null;
    if (providerMessage != null && providerMessage.isNotEmpty) {
      return providerMessage;
    }

    final text = error.toString();
    if (text.contains('Invoice was not found')) {
      return 'Invoice was not found.';
    }
    if (text.contains('already paid')) {
      return 'This invoice is already paid.';
    }
    if (text.contains('NOWPayments')) {
      return 'NOWPayments could not start checkout.';
    }
    if (text.contains('authorization') || text.contains('Invalid session')) {
      return 'Please log in with your Supabase account before starting payment.';
    }
    if (text.contains('TimeoutException')) {
      return 'Payment server took too long. Please try again.';
    }
    return 'Crypto payment could not be started. Please try again.';
  }

  Future<void> _ensureActiveSession() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    final session = client.auth.currentSession;
    final expiresAt = session?.expiresAt;
    final isFresh =
        expiresAt != null &&
        DateTime.fromMillisecondsSinceEpoch(
          expiresAt * 1000,
        ).isAfter(DateTime.now().add(const Duration(minutes: 1)));
    if (isFresh) return;

    try {
      await client.auth.refreshSession();
    } catch (_) {
      throw const CryptoPaymentException(
        'Your login session expired. Please log in again.',
      );
    }
  }
}

num? _number(dynamic value) {
  if (value is num) return value;
  return num.tryParse(value?.toString() ?? '');
}
