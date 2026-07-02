import '../../../core/widgets/k_badge.dart';

const referralLeadFilterOptions = {
  'all': 'All',
  'pending': 'Pending',
  'qualified': 'Qualified',
  'converted': 'Converted',
  'rejected': 'Rejected',
};

const commissionFilterOptions = {
  'all': 'All',
  'pending': 'Pending',
  'approved': 'Approved',
  'paid': 'Paid',
  'cancelled': 'Cancelled',
};

const withdrawalMethods = ['bank_transfer', 'paypal', 'wise', 'local'];

String referralStatusLabel(String value) {
  return switch (value) {
    'pending' => 'Pending',
    'qualified' => 'Qualified',
    'converted' => 'Converted',
    'rejected' => 'Rejected',
    _ => value.replaceAll('_', ' '),
  };
}

String commissionStatusLabel(String value) {
  return switch (value) {
    'pending' => 'Pending',
    'approved' => 'Approved',
    'paid' => 'Paid',
    'cancelled' => 'Cancelled',
    _ => value.replaceAll('_', ' '),
  };
}

String withdrawalMethodLabel(String value) {
  return switch (value) {
    'bank_transfer' => 'Bank Transfer',
    'paypal' => 'PayPal',
    'wise' => 'Wise',
    'local' => 'Local',
    _ => value.replaceAll('_', ' '),
  };
}

class ReferralCode {
  const ReferralCode({
    required this.id,
    required this.code,
    required this.link,
    required this.totalClicks,
    required this.totalLeads,
    required this.totalConversions,
    required this.isActive,
    required this.createdAt,
    this.partnerId,
    this.qrCodeUrl,
    this.todayClicks = 0,
    this.weekClicks = 0,
  });

  final String id;
  final String? partnerId;
  final String code;
  final String link;
  final String? qrCodeUrl;
  final int totalClicks;
  final int totalLeads;
  final int totalConversions;
  final int todayClicks;
  final int weekClicks;
  final bool isActive;
  final DateTime createdAt;

  double get conversionRate {
    if (totalClicks == 0) return 0;
    return totalConversions / totalClicks;
  }

  factory ReferralCode.fromMap(Map<String, dynamic> map) {
    final code = map['code']?.toString() ?? 'SAMEER42';
    return ReferralCode(
      id: map['id']?.toString() ?? '',
      partnerId: map['partner_id']?.toString(),
      code: code,
      link: map['link']?.toString() ?? 'https://kurchu.app/ref/$code',
      qrCodeUrl: map['qr_code_url']?.toString(),
      totalClicks: _intOrDefault(map['total_clicks'], 0),
      totalLeads: _intOrDefault(map['total_leads'], 0),
      totalConversions: _intOrDefault(map['total_conversions'], 0),
      todayClicks: _intOrDefault(map['today_clicks'], 0),
      weekClicks: _intOrDefault(map['week_clicks'], 0),
      isActive: map['is_active'] != false,
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class ReferredLead {
  const ReferredLead({
    required this.id,
    required this.businessName,
    required this.serviceInterest,
    required this.status,
    required this.commissionStatus,
    required this.createdAt,
    this.leadId,
    this.clientId,
  });

  final String id;
  final String? leadId;
  final String? clientId;
  final String businessName;
  final String serviceInterest;
  final String status;
  final String commissionStatus;
  final DateTime createdAt;

  String get displayName {
    if (businessName.trim().isNotEmpty) return businessName.trim();
    return 'Lead ${id.substring(0, id.length < 4 ? id.length : 4)}';
  }

  KBadgeType get statusBadge {
    return switch (status) {
      'converted' => KBadgeType.success,
      'qualified' => KBadgeType.info,
      'rejected' => KBadgeType.error,
      _ => KBadgeType.warning,
    };
  }

  KBadgeType get commissionBadge {
    return switch (commissionStatus) {
      'paid' => KBadgeType.success,
      'approved' => KBadgeType.info,
      'cancelled' => KBadgeType.error,
      _ => KBadgeType.draft,
    };
  }

  factory ReferredLead.fromMap(Map<String, dynamic> map) {
    final lead = map['leads'];
    final client = map['clients'];
    final commission = map['commissions'];
    final leadMap = lead is Map ? lead : null;
    final clientMap = client is Map ? client : null;
    final commissionMap = commission is List && commission.isNotEmpty
        ? commission.first
        : commission is Map
        ? commission
        : null;

    return ReferredLead(
      id: map['id']?.toString() ?? '',
      leadId: map['lead_id']?.toString(),
      clientId: map['client_id']?.toString(),
      businessName:
          (leadMap?['company'] ??
                  leadMap?['name'] ??
                  clientMap?['company_name'] ??
                  clientMap?['name'] ??
                  map['business_name'])
              ?.toString() ??
          'Referred business',
      serviceInterest:
          (leadMap?['service_interest'] ?? map['service_interest'])
              ?.toString() ??
          'Service enquiry',
      status: map['status']?.toString() ?? 'pending',
      commissionStatus:
          (commissionMap?['status'] ?? map['commission_status'])?.toString() ??
          'pending',
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class CommissionWallet {
  const CommissionWallet({
    required this.totalEarned,
    required this.availableBalance,
    required this.pendingAmount,
    required this.totalWithdrawn,
    required this.currency,
    required this.updatedAt,
  });

  final num totalEarned;
  final num availableBalance;
  final num pendingAmount;
  final num totalWithdrawn;
  final String currency;
  final DateTime updatedAt;

  factory CommissionWallet.fromMap(Map<String, dynamic> map) {
    return CommissionWallet(
      totalEarned: _numOrDefault(map['total_earned'], 0),
      availableBalance: _numOrDefault(map['available_balance'], 0),
      pendingAmount: _numOrDefault(map['pending_amount'], 0),
      totalWithdrawn: _numOrDefault(map['total_withdrawn'], 0),
      currency: map['currency']?.toString() ?? 'USD',
      updatedAt: _dateOrNull(map['updated_at']) ?? DateTime.now(),
    );
  }
}

class CommissionTransaction {
  const CommissionTransaction({
    required this.id,
    required this.referralName,
    required this.amount,
    required this.currency,
    required this.rate,
    required this.status,
    required this.createdAt,
    this.approvedAt,
  });

  final String id;
  final String referralName;
  final num amount;
  final String currency;
  final num rate;
  final String status;
  final DateTime? approvedAt;
  final DateTime createdAt;

  KBadgeType get statusBadge {
    return switch (status) {
      'paid' => KBadgeType.success,
      'approved' => KBadgeType.info,
      'cancelled' => KBadgeType.error,
      _ => KBadgeType.warning,
    };
  }

  factory CommissionTransaction.fromMap(Map<String, dynamic> map) {
    final referral = map['referrals'];
    final lead = referral is Map ? referral['leads'] : null;
    final leadMap = lead is Map ? lead : null;

    return CommissionTransaction(
      id: map['id']?.toString() ?? '',
      referralName:
          (leadMap?['company'] ?? leadMap?['name'] ?? map['referral_name'])
              ?.toString() ??
          'Referral',
      amount: _numOrDefault(map['amount'], 0),
      currency: map['currency']?.toString() ?? 'USD',
      rate: _numOrDefault(map['rate'], 0.2),
      status: map['status']?.toString() ?? 'pending',
      approvedAt: _dateOrNull(map['approved_at']),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class WithdrawalRequest {
  const WithdrawalRequest({
    required this.id,
    required this.amount,
    required this.currency,
    required this.paymentMethod,
    required this.status,
    required this.createdAt,
    this.notes,
    this.processedAt,
  });

  final String id;
  final num amount;
  final String currency;
  final String paymentMethod;
  final String status;
  final String? notes;
  final DateTime? processedAt;
  final DateTime createdAt;

  KBadgeType get statusBadge {
    return switch (status) {
      'paid' => KBadgeType.success,
      'approved' => KBadgeType.info,
      'rejected' => KBadgeType.error,
      _ => KBadgeType.warning,
    };
  }

  factory WithdrawalRequest.fromMap(Map<String, dynamic> map) {
    return WithdrawalRequest(
      id: map['id']?.toString() ?? '',
      amount: _numOrDefault(map['amount'], 0),
      currency: map['currency']?.toString() ?? 'USD',
      paymentMethod: map['payment_method']?.toString() ?? 'bank_transfer',
      status: map['status']?.toString() ?? 'requested',
      notes: map['notes']?.toString(),
      processedAt: _dateOrNull(map['processed_at']),
      createdAt: _dateOrNull(map['created_at']) ?? DateTime.now(),
    );
  }
}

class ReferralOverview {
  const ReferralOverview({
    required this.code,
    required this.leads,
    required this.wallet,
    required this.transactions,
    required this.withdrawals,
  });

  final ReferralCode code;
  final List<ReferredLead> leads;
  final CommissionWallet wallet;
  final List<CommissionTransaction> transactions;
  final List<WithdrawalRequest> withdrawals;
}

class WithdrawalDraft {
  const WithdrawalDraft({
    required this.amount,
    required this.currency,
    required this.paymentMethod,
    required this.accountDetails,
    this.notes,
  });

  final num amount;
  final String currency;
  final String paymentMethod;
  final String accountDetails;
  final String? notes;
}

int _intOrDefault(dynamic value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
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
