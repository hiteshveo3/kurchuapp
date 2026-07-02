import '../../../core/services/in_app_notification_service.dart';
import '../../../core/services/supabase_service.dart';
import '../domain/support_models.dart';

class SupportRepository {
  Future<List<SupportTicket>> getTickets() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    try {
      final rows = await client
          .from('support_tickets')
          .select(
            '*, clients(name, company_name), projects(name), profiles(full_name)',
          )
          .order('created_at', ascending: false);
      return rows
          .map((row) => SupportTicket.fromMap(Map<String, dynamic>.from(row)))
          .toList();
    } catch (error) {
      throw StateError('Support tickets could not load: $error');
    }
  }

  Future<SupportTicket?> getTicket(String id) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    try {
      final row = await client
          .from('support_tickets')
          .select(
            '*, clients(name, company_name), projects(name), profiles(full_name)',
          )
          .eq('id', id)
          .maybeSingle();
      if (row == null) return null;
      return SupportTicket.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      throw StateError('Support ticket could not load: $error');
    }
  }

  Future<SupportTicketBundle?> getTicketBundle(String id) async {
    final ticket = await getTicket(id);
    if (ticket == null) return null;
    return SupportTicketBundle(
      ticket: ticket,
      messages: await getTicketMessages(id),
    );
  }

  Future<List<TicketMessage>> getTicketMessages(String ticketId) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    try {
      final currentUserId = client.auth.currentUser?.id;
      final rows = await client
          .from('ticket_messages')
          .select('*, profiles(full_name, role)')
          .eq('ticket_id', ticketId)
          .order('created_at', ascending: true);
      return rows
          .map(
            (row) => TicketMessage.fromMap(
              Map<String, dynamic>.from(row),
              currentUserId: currentUserId,
            ),
          )
          .toList();
    } catch (error) {
      throw StateError('Support messages could not load: $error');
    }
  }

  Future<SupportTicket> createTicket(SupportTicketDraft draft) async {
    final client = SupabaseService.client;
    final userId = client?.auth.currentUser?.id;
    if (client == null || userId == null) {
      throw StateError('Please log in before creating a support ticket.');
    }

    try {
      final companyId = await client.rpc('current_company_id');
      final clientId = await _findClientIdForUser(userId);
      final row = await client
          .from('support_tickets')
          .insert({
            'company_id': companyId,
            'client_id': clientId,
            'created_by': userId,
            'project_id': _emptyToNull(draft.projectId),
            'category': draft.category,
            'subject': draft.subject.trim(),
            'description': draft.description.trim(),
            'priority': draft.priority,
            'status': 'open',
            'sla_deadline': _slaDeadline(draft.priority).toIso8601String(),
            'attachment_name': _emptyToNull(draft.attachmentName),
          })
          .select(
            '*, clients(name, company_name), projects(name), profiles(full_name)',
          )
          .single();

      final ticket = SupportTicket.fromMap(Map<String, dynamic>.from(row));
      await sendTicketMessage(
        TicketMessageDraft(
          ticketId: ticket.id,
          content: draft.description,
          attachmentName: draft.attachmentName,
        ),
      );
      return ticket;
    } catch (error) {
      throw StateError('Support ticket could not be created: $error');
    }
  }

  Future<TicketMessage> sendTicketMessage(TicketMessageDraft draft) async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      throw StateError('Please log in before sending a support reply.');
    }

    try {
      final content = draft.attachmentName == null
          ? draft.content.trim()
          : '${draft.content.trim()}\n\nAttached: ${draft.attachmentName}';
      final row = await client
          .from('ticket_messages')
          .insert({
            'ticket_id': draft.ticketId,
            'user_id': user.id,
            'content': content,
            'is_internal': draft.isInternal,
            'is_ai_generated': false,
          })
          .select('*, profiles(full_name, role)')
          .single();

      try {
        await client
            .from('support_tickets')
            .update({'updated_at': DateTime.now().toIso8601String()})
            .eq('id', draft.ticketId);
      } catch (_) {}

      final message = TicketMessage.fromMap(
        Map<String, dynamic>.from(row),
        currentUserId: user.id,
      );
      await _notifyTicketMessage(ticketId: draft.ticketId, content: content);
      return message;
    } catch (error) {
      throw StateError('Support reply could not be sent: $error');
    }
  }

  Future<void> updateTicketStatus({
    required String ticketId,
    required String status,
  }) async {
    final now = DateTime.now();
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return;

    try {
      await client
          .from('support_tickets')
          .update({
            'status': status,
            'resolved_at': status == 'resolved' ? now.toIso8601String() : null,
            'updated_at': now.toIso8601String(),
          })
          .eq('id', ticketId);
    } catch (error) {
      throw StateError('Support status could not update: $error');
    }
  }

  Future<void> assignTicketToMe(String ticketId) async {
    final client = SupabaseService.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return;

    try {
      await client
          .from('support_tickets')
          .update({
            'assigned_to': user.id,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', ticketId);
    } catch (error) {
      throw StateError('Support ticket could not be assigned: $error');
    }
  }

  Future<List<KnowledgeArticle>> getKnowledgeArticles() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    try {
      final rows = await client
          .from('knowledge_articles')
          .select()
          .eq('is_published', true)
          .order('view_count', ascending: false);
      return rows
          .map(
            (row) => KnowledgeArticle.fromMap(Map<String, dynamic>.from(row)),
          )
          .toList();
    } catch (error) {
      throw StateError('Knowledge base could not load: $error');
    }
  }

  Future<KnowledgeArticle?> getKnowledgeArticle(String id) async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return null;

    try {
      final row = await client
          .from('knowledge_articles')
          .select()
          .eq('id', id)
          .maybeSingle();
      if (row == null) return null;
      return KnowledgeArticle.fromMap(Map<String, dynamic>.from(row));
    } catch (error) {
      throw StateError('Knowledge article could not load: $error');
    }
  }

  Future<List<SupportProjectOption>> getProjectOptions() async {
    final client = SupabaseService.client;
    if (client == null || client.auth.currentUser == null) return const [];

    try {
      final rows = await client
          .from('projects')
          .select('id, name')
          .order('name', ascending: true);
      return rows
          .map(
            (row) => SupportProjectOption(
              id: row['id']?.toString() ?? '',
              name: row['name']?.toString() ?? 'Project',
            ),
          )
          .where((option) => option.id.isNotEmpty)
          .toList();
    } catch (error) {
      throw StateError('Support projects could not load: $error');
    }
  }

  Future<String?> _findClientIdForUser(String? userId) async {
    if (userId == null) return null;
    final client = SupabaseService.client;
    if (client == null) return null;

    try {
      final row = await client
          .from('clients')
          .select('id')
          .eq('profile_id', userId)
          .maybeSingle();
      return row?['id']?.toString();
    } catch (_) {
      return null;
    }
  }

  DateTime _slaDeadline(String priority) {
    final now = DateTime.now();
    final hours = switch (priority) {
      'urgent' => 6,
      'high' => 24,
      'medium' => 48,
      _ => 72,
    };
    return now.add(Duration(hours: hours));
  }

  Future<void> _notifyTicketMessage({
    required String ticketId,
    required String content,
  }) async {
    final client = SupabaseService.client;
    final currentUserId = client?.auth.currentUser?.id;
    if (client == null || currentUserId == null) return;

    try {
      final role = (await client.rpc('current_role'))?.toString();
      final row = await client
          .from('support_tickets')
          .select('created_by, assigned_to, subject')
          .eq('id', ticketId)
          .maybeSingle();
      if (row == null) return;

      final subject = row['subject']?.toString() ?? 'Support ticket';
      final preview = content.trim().replaceAll(RegExp(r'\s+'), ' ');
      final body = preview.length > 90
          ? '${preview.substring(0, 90)}...'
          : preview;
      final route = '/support/$ticketId';
      final isInternal =
          role == 'admin' ||
          role == 'support_agent' ||
          role == 'project_manager' ||
          role == 'team_member';

      if (isInternal) {
        final createdBy = row['created_by']?.toString();
        if (createdBy != null) {
          await InAppNotificationService.notifyUser(
            profileId: createdBy,
            type: 'support_ticket',
            title: 'Support reply',
            body: '$subject: $body',
            route: route,
          );
        }
        return;
      }

      final assignedTo = row['assigned_to']?.toString();
      if (assignedTo != null && assignedTo.isNotEmpty) {
        await InAppNotificationService.notifyUser(
          profileId: assignedTo,
          type: 'support_ticket',
          title: 'Customer reply',
          body: '$subject: $body',
          route: route,
        );
      } else {
        await InAppNotificationService.notifyRoles(
          type: 'support_ticket',
          title: 'Support ticket updated',
          body: '$subject: $body',
          route: route,
          roles: const ['admin', 'support_agent'],
        );
      }
    } catch (_) {}
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
