import '../../../core/constants/api_constants.dart';
import '../../../core/services/supabase_service.dart';
import '../domain/ai_center_models.dart';

class AiCenterRepository {
  final List<AiChatMessage> _localMessages = [];
  final List<AiAutomationRule> _localRules = [];

  Future<AiCenterDashboardData> getDashboardData() async {
    if (!ApiConstants.aiEnabled) return _comingSoonDashboard();

    final tokens = await _tokensUsedThisMonth();
    final actions = await _actionsThisMonth();
    final insights = await getLeadInsights();
    final drafts = await getPendingDrafts();
    final logs = await getAutomationLogs();

    return AiCenterDashboardData(
      tokensUsedThisMonth: tokens,
      actionsThisMonth: actions,
      leadInsights: insights,
      pendingDrafts: drafts,
      automationLogs: logs,
    );
  }

  Future<List<AiLeadInsight>> getLeadInsights() async {
    if (!ApiConstants.aiEnabled) return const [];

    final client = SupabaseService.client;
    if (client != null) {
      try {
        final rows = await client
            .from('leads')
            .select(
              'id, name, company_name, lead_score, ai_summary, created_at',
            )
            .not('ai_summary', 'is', null)
            .order('created_at', ascending: false)
            .limit(5);
        return rows
            .map(
              (row) =>
                  AiLeadInsight.fromLeadMap(Map<String, dynamic>.from(row)),
            )
            .where((insight) => insight.id.isNotEmpty)
            .toList();
      } catch (_) {}
    }

    return const [];
  }

  Future<List<AiPendingDraft>> getPendingDrafts() async {
    if (!ApiConstants.aiEnabled) return const [];

    final drafts = <AiPendingDraft>[];
    final client = SupabaseService.client;
    if (client == null) return drafts;

    try {
      final rows = await client
          .from('proposals')
          .select('id, title, status, created_at')
          .eq('is_ai_generated', true)
          .eq('status', 'draft')
          .order('created_at', ascending: false)
          .limit(5);
      drafts.addAll(
        rows
            .map(
              (row) => AiPendingDraft.fromProposalMap(
                Map<String, dynamic>.from(row),
              ),
            )
            .where((draft) => draft.id.isNotEmpty),
      );
    } catch (_) {}

    try {
      final rows = await client
          .from('ticket_messages')
          .select('id, ticket_id, created_at')
          .eq('is_ai_generated', true)
          .filter('approved_by', 'is', null)
          .order('created_at', ascending: false)
          .limit(5);
      drafts.addAll(
        rows
            .map(
              (row) => AiPendingDraft.fromTicketMessageMap(
                Map<String, dynamic>.from(row),
              ),
            )
            .where((draft) => draft.id.isNotEmpty),
      );
    } catch (_) {}

    try {
      final rows = await client
          .from('ai_pending_drafts')
          .select()
          .eq('status', 'pending_review')
          .order('created_at', ascending: false)
          .limit(5);
      drafts.addAll(
        rows
            .map(
              (row) => AiPendingDraft.fromMap(Map<String, dynamic>.from(row)),
            )
            .where((draft) => draft.id.isNotEmpty),
      );
    } catch (_) {}

    drafts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return drafts.take(8).toList();
  }

  Future<List<AiAutomationLog>> getAutomationLogs() async {
    if (!ApiConstants.aiEnabled) return const [];

    final client = SupabaseService.client;
    if (client != null) {
      try {
        final rows = await client
            .from('ai_automation_logs')
            .select()
            .order('created_at', ascending: false)
            .limit(10);
        return rows
            .map(
              (row) => AiAutomationLog.fromMap(Map<String, dynamic>.from(row)),
            )
            .where((log) => log.id.isNotEmpty)
            .toList();
      } catch (_) {}
    }

    return const [];
  }

  Future<List<AiAutomationRule>> getAutomationRules() async {
    if (!ApiConstants.aiEnabled) return const [];

    final client = SupabaseService.client;
    if (client != null) {
      try {
        final rows = await client
            .from('ai_automation_rules')
            .select()
            .order('created_at', ascending: false);
        return rows
            .map(
              (row) => AiAutomationRule.fromMap(Map<String, dynamic>.from(row)),
            )
            .where((rule) => rule.id.isNotEmpty)
            .toList();
      } catch (_) {}
    }

    return List.of(_localRules)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<AiAutomationRule> createRuleFromPreset(
    AiAutomationPreset preset,
  ) async {
    if (!ApiConstants.aiEnabled) {
      throw StateError('AI automation is coming soon.');
    }

    final client = SupabaseService.client;
    final now = DateTime.now();
    if (client != null) {
      try {
        final companyId = await client.rpc('current_company_id');
        final userId = client.auth.currentUser?.id;
        final row = await client
            .from('ai_automation_rules')
            .insert({
              'company_id': companyId,
              'title': preset.title,
              'trigger_text': preset.triggerText,
              'action_text': preset.actionText,
              'is_enabled': true,
              'created_by': userId,
            })
            .select()
            .single();
        return AiAutomationRule.fromMap(Map<String, dynamic>.from(row));
      } catch (_) {}
    }

    final rule = AiAutomationRule(
      id: 'rule-${now.microsecondsSinceEpoch}',
      title: preset.title,
      triggerText: preset.triggerText,
      actionText: preset.actionText,
      isEnabled: true,
      createdAt: now,
      updatedAt: now,
    );
    _localRules.insert(0, rule);
    return rule;
  }

  Future<void> toggleRule(String ruleId, bool isEnabled) async {
    if (!ApiConstants.aiEnabled) {
      throw StateError('AI automation is coming soon.');
    }

    final now = DateTime.now();
    final client = SupabaseService.client;
    if (client != null) {
      try {
        await client
            .from('ai_automation_rules')
            .update({
              'is_enabled': isEnabled,
              'updated_at': now.toIso8601String(),
            })
            .eq('id', ruleId);
        return;
      } catch (_) {}
    }

    final index = _localRules.indexWhere((rule) => rule.id == ruleId);
    if (index == -1) return;
    _localRules[index] = _localRules[index].copyWith(
      isEnabled: isEnabled,
      updatedAt: now,
    );
  }

  Future<List<AiChatMessage>> getChatMessages() async {
    if (!ApiConstants.aiEnabled) return const [];

    final client = SupabaseService.client;
    if (client != null) {
      try {
        final rows = await client
            .from('ai_chat_messages')
            .select()
            .order('created_at', ascending: true)
            .limit(80);
        return rows
            .map((row) => AiChatMessage.fromMap(Map<String, dynamic>.from(row)))
            .where((message) => message.id.isNotEmpty)
            .toList();
      } catch (_) {}
    }

    return List.of(_localMessages)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  Future<AiChatMessage> sendAssistantMessage(String prompt) async {
    if (!ApiConstants.aiEnabled) {
      throw StateError('AI Assistant is coming soon.');
    }

    final trimmed = prompt.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Message is empty');
    }

    final userMessage = await _persistChatMessage('user', trimmed);
    _storeLocalIfNeeded(userMessage);

    var reply = '';
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final response = await client.functions.invoke(
          'ai-assistant',
          body: {
            'message': trimmed,
            'context': 'Kurchu business operating system',
          },
        );
        final data = response.data;
        if (data is Map) {
          reply =
              data['reply']?.toString() ??
              data['message']?.toString() ??
              data['content']?.toString() ??
              '';
        } else if (data is String) {
          reply = data;
        }
      } catch (_) {}
    }

    if (reply.trim().isEmpty) {
      reply = _fallbackReply(trimmed);
    }

    final assistant = await _persistChatMessage('assistant', reply);
    _storeLocalIfNeeded(assistant);
    await _recordUsage(
      actionType: 'assistant_chat',
      tokens: _estimateTokens(trimmed + reply),
    );
    return assistant;
  }

  Future<int> _tokensUsedThisMonth() async {
    final client = SupabaseService.client;
    if (client == null) return 0;

    try {
      final rows = await client
          .from('ai_usage_events')
          .select('tokens_used, created_at')
          .gte('created_at', _monthStart().toIso8601String());
      return rows.fold<int>(0, (sum, row) {
        final value = row['tokens_used'];
        if (value is int) return sum + value;
        if (value is num) return sum + value.toInt();
        if (value is String) return sum + (int.tryParse(value) ?? 0);
        return sum;
      });
    } catch (_) {
      return 0;
    }
  }

  Future<int> _actionsThisMonth() async {
    final client = SupabaseService.client;
    if (client == null) return 0;

    try {
      final rows = await client
          .from('ai_usage_events')
          .select('id')
          .gte('created_at', _monthStart().toIso8601String());
      return rows.length;
    } catch (_) {
      return 0;
    }
  }

  Future<AiChatMessage> _persistChatMessage(String role, String content) async {
    final now = DateTime.now();
    final client = SupabaseService.client;
    if (client != null) {
      try {
        final companyId = await client.rpc('current_company_id');
        final userId = client.auth.currentUser?.id;
        final row = await client
            .from('ai_chat_messages')
            .insert({
              'company_id': companyId,
              'profile_id': userId,
              'role': role,
              'content': content,
            })
            .select()
            .single();
        return AiChatMessage.fromMap(Map<String, dynamic>.from(row));
      } catch (_) {}
    }

    return AiChatMessage(
      id: 'ai-message-${now.microsecondsSinceEpoch}',
      role: role,
      content: content,
      createdAt: now,
    );
  }

  Future<void> _recordUsage({
    required String actionType,
    required int tokens,
  }) async {
    final client = SupabaseService.client;
    if (client == null) return;

    try {
      final companyId = await client.rpc('current_company_id');
      await client.from('ai_usage_events').insert({
        'company_id': companyId,
        'profile_id': client.auth.currentUser?.id,
        'action_type': actionType,
        'provider': 'edge_function',
        'model': 'configured',
        'tokens_used': tokens,
        'status': 'completed',
      });
    } catch (_) {}
  }

  void _storeLocalIfNeeded(AiChatMessage message) {
    if (_localMessages.any((item) => item.id == message.id)) return;
    _localMessages.add(message);
  }

  int _estimateTokens(String value) {
    return (value.trim().split(RegExp(r'\s+')).length * 1.4).round();
  }

  DateTime _monthStart() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  String _fallbackReply(String prompt) {
    final lower = prompt.toLowerCase();
    if (lower.contains('proposal')) {
      return 'I can draft proposal structure once the AI Edge Function is deployed. For now: review the lead, choose the service package, open Proposals, generate an AI draft, then send it after human review.';
    }
    if (lower.contains('client')) {
      return 'I can summarize client context from CRM, projects, invoices, and support once the AI Edge Function is live. For now, open the client profile and check active projects, unpaid invoices, and latest tickets.';
    }
    if (lower.contains('task')) {
      return 'Task-ready note: convert this request into one owner, one due date, and one clear deliverable. Use Projects or Tasks so it stays visible to the team.';
    }
    return 'AI Assistant is ready in the app shell. Deploy the `ai-assistant` Edge Function to return live model responses; meanwhile I can still help structure next actions inside Kurchu.';
  }

  AiCenterDashboardData _comingSoonDashboard() {
    return const AiCenterDashboardData(
      tokensUsedThisMonth: 0,
      actionsThisMonth: 0,
      leadInsights: [],
      pendingDrafts: [],
      automationLogs: [],
    );
  }
}
