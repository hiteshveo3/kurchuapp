import '../../../core/services/supabase_service.dart';
import '../domain/referral_models.dart';

class ReferralsRepository {
  static const _timeout = Duration(seconds: 8);

  Future<ReferralOverview> getOverview() async {
    return ReferralOverview(
      code: await getReferralCode(),
      leads: await getReferredLeads(),
      wallet: await getWallet(),
      transactions: await getTransactions(),
      withdrawals: await getWithdrawalRequests(),
    );
  }

  Future<ReferralCode> getReferralCode() async {
    final partner = await _currentPartner();
    if (partner == null) return _emptyCode();

    final leads = await getReferredLeads();
    final converted = leads.where((lead) => lead.status == 'converted').length;
    final code = partner['referral_code']?.toString() ?? '';
    return ReferralCode(
      id: partner['id']?.toString() ?? '',
      partnerId: partner['id']?.toString(),
      code: code,
      link: 'https://kurchu.app/ref/$code',
      totalClicks: 0,
      totalLeads: leads.length,
      totalConversions: converted,
      isActive: partner['status']?.toString() != 'inactive',
      createdAt: _date(partner['created_at']) ?? DateTime.now(),
    );
  }

  Future<List<ReferredLead>> getReferredLeads() async {
    final client = SupabaseService.client;
    final partner = await _currentPartner();
    final partnerId = partner?['id']?.toString();
    if (client == null || partnerId == null) return const [];

    final rows = await client
        .from('referrals')
        .select('*, leads(name, company_name, service_type)')
        .eq('partner_id', partnerId)
        .order('created_at', ascending: false)
        .timeout(_timeout);
    return rows
        .map((row) => ReferredLead.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<CommissionWallet> getWallet() async {
    final referrals = await _referralRows();
    final withdrawals = await getWithdrawalRequests();
    final totalEarned = referrals.fold<num>(
      0,
      (sum, row) => sum + _num(row['commission_amount']),
    );
    final pendingAmount = referrals
        .where((row) => row['commission_status']?.toString() == 'pending')
        .fold<num>(0, (sum, row) => sum + _num(row['commission_amount']));
    final totalWithdrawn = withdrawals
        .where((row) => row.status == 'paid')
        .fold<num>(0, (sum, row) => sum + row.amount);
    final reservedWithdrawals = withdrawals
        .where((row) => row.status != 'paid' && row.status != 'rejected')
        .fold<num>(0, (sum, row) => sum + row.amount);

    return CommissionWallet(
      totalEarned: totalEarned,
      availableBalance:
          (totalEarned - pendingAmount - totalWithdrawn - reservedWithdrawals)
              .clamp(0, double.infinity),
      pendingAmount: pendingAmount + reservedWithdrawals,
      totalWithdrawn: totalWithdrawn,
      currency: 'USD',
      updatedAt: DateTime.now(),
    );
  }

  Future<List<CommissionTransaction>> getTransactions() async {
    final rows = await _referralRows();
    return [
      for (final row in rows)
        CommissionTransaction.fromMap({
          'id': row['id'],
          'referral_name': row['business_name'],
          'amount': row['commission_amount'],
          'currency': 'USD',
          'rate': 0.2,
          'status': row['commission_status'],
          'created_at': row['created_at'],
        }),
    ];
  }

  Future<List<WithdrawalRequest>> getWithdrawalRequests() async {
    final client = SupabaseService.client;
    final partner = await _currentPartner();
    final partnerId = partner?['id']?.toString();
    if (client == null || partnerId == null) return const [];

    final rows = await client
        .from('withdrawal_requests')
        .select()
        .eq('partner_id', partnerId)
        .order('created_at', ascending: false)
        .timeout(_timeout);
    return rows
        .map((row) => WithdrawalRequest.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<WithdrawalRequest> submitWithdrawal(WithdrawalDraft draft) async {
    final client = SupabaseService.client;
    final partner = await _currentPartner();
    if (client == null || client.auth.currentUser == null || partner == null) {
      throw StateError('Please log in as a referral partner first.');
    }

    final row = await client
        .from('withdrawal_requests')
        .insert({
          'company_id': partner['company_id'],
          'partner_id': partner['id'],
          'amount': draft.amount,
          'currency': draft.currency,
          'payment_method': draft.paymentMethod,
          'account_details': {'details': draft.accountDetails.trim()},
          'status': 'requested',
          'notes': _emptyToNull(draft.notes),
        })
        .select()
        .single()
        .timeout(_timeout);
    return WithdrawalRequest.fromMap(Map<String, dynamic>.from(row));
  }

  Future<List<Map<String, dynamic>>> _referralRows() async {
    final client = SupabaseService.client;
    final partner = await _currentPartner();
    final partnerId = partner?['id']?.toString();
    if (client == null || partnerId == null) return const [];

    final rows = await client
        .from('referrals')
        .select()
        .eq('partner_id', partnerId)
        .order('created_at', ascending: false)
        .timeout(_timeout);
    return [for (final row in rows) Map<String, dynamic>.from(row)];
  }

  Future<Map<String, dynamic>?> _currentPartner() async {
    final client = SupabaseService.client;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) return null;

    final row = await client
        .from('referral_partners')
        .select('id, company_id, referral_code, status, created_at')
        .eq('profile_id', userId)
        .maybeSingle()
        .timeout(_timeout);
    if (row == null) return null;
    return Map<String, dynamic>.from(row);
  }

  ReferralCode _emptyCode() {
    return ReferralCode(
      id: '',
      code: '',
      link: 'https://kurchu.app/ref/',
      totalClicks: 0,
      totalLeads: 0,
      totalConversions: 0,
      isActive: false,
      createdAt: DateTime.now(),
    );
  }

  num _num(Object? value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '') ?? 0;
  }

  DateTime? _date(Object? value) {
    if (value is DateTime) return value;
    final text = value?.toString();
    if (text == null || text.isEmpty) return null;
    return DateTime.tryParse(text);
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
