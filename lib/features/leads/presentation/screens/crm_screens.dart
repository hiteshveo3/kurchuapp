import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_empty_state.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_search_bar.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../../../core/widgets/k_text_field.dart';
import '../../domain/crm_models.dart';
import '../providers/crm_providers.dart';

class LeadsListScreen extends ConsumerStatefulWidget {
  const LeadsListScreen({super.key});

  @override
  ConsumerState<LeadsListScreen> createState() => _LeadsListScreenState();
}

class _LeadsListScreenState extends ConsumerState<LeadsListScreen> {
  var _query = '';
  var _status = 'all';

  @override
  Widget build(BuildContext context) {
    final leads = ref.watch(leadsProvider);

    return Scaffold(
      appBar: KAppBar(
        title: 'Leads',
        actions: [
          IconButton(
            tooltip: 'Pipeline',
            icon: const Icon(Iconsax.chart, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/leads/pipeline'),
          ),
          IconButton(
            tooltip: 'Add Lead',
            icon: const Icon(Iconsax.add_circle, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/leads/new'),
          ),
        ],
      ),
      body: leads.when(
        data: (items) {
          final filtered = _filterLeads(items);
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              KSearchBar(
                hint: 'Search leads',
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: AppSpacing.sm),
              _StatusFilter(
                value: _status,
                options: leadFilterOptions,
                onChanged: (value) => setState(() => _status = value),
              ),
              const SizedBox(height: AppSpacing.md),
              if (filtered.isEmpty)
                KEmptyState(
                  icon: Iconsax.profile_2user,
                  title: 'No leads found',
                  subtitle: 'Add a lead or clear the active filter.',
                  actionLabel: 'Add Lead',
                  onAction: () => context.push('/leads/new'),
                )
              else
                for (final lead in filtered) ...[
                  _LeadCard(lead: lead),
                  const SizedBox(height: AppSpacing.sm),
                ],
            ],
          );
        },
        loading: () => const _CrmLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Leads could not load',
          onRetry: () => ref.invalidate(leadsProvider),
        ),
      ),
    );
  }

  List<CrmLead> _filterLeads(List<CrmLead> leads) {
    final normalizedQuery = _query.trim().toLowerCase();
    return leads.where((lead) {
      final statusMatches = _status == 'all' || lead.status == _status;
      final queryMatches =
          normalizedQuery.isEmpty ||
          lead.name.toLowerCase().contains(normalizedQuery) ||
          lead.displayCompany.toLowerCase().contains(normalizedQuery) ||
          (lead.serviceType ?? '').toLowerCase().contains(normalizedQuery);
      return statusMatches && queryMatches;
    }).toList();
  }
}

class LeadPipelineScreen extends ConsumerWidget {
  const LeadPipelineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leads = ref.watch(leadsProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Lead Pipeline', showBack: true),
      body: leads.when(
        data: (items) {
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            scrollDirection: Axis.horizontal,
            children: [
              for (final status in pipelineStatuses)
                _PipelineColumn(
                  status: status,
                  leads: items.where((lead) => lead.status == status).toList(),
                ),
            ],
          );
        },
        loading: () => const _CrmLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Pipeline could not load',
          onRetry: () => ref.invalidate(leadsProvider),
        ),
      ),
    );
  }
}

class AddLeadScreen extends ConsumerStatefulWidget {
  const AddLeadScreen({super.key});

  @override
  ConsumerState<AddLeadScreen> createState() => _AddLeadScreenState();
}

class _AddLeadScreenState extends ConsumerState<AddLeadScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _companyController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _countryController = TextEditingController();
  final _budgetController = TextEditingController();
  final _notesController = TextEditingController();
  var _serviceType = 'Website';
  var _status = 'new';
  var _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _companyController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _countryController.dispose();
    _budgetController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const KAppBar(title: 'Add Lead', showBack: true),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            KTextField(
              label: 'Lead Name',
              hint: 'Client name',
              controller: _nameController,
              leadingIcon: Iconsax.user,
              validator: (value) =>
                  Validators.required(value, label: 'Lead name'),
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Company',
              hint: 'Business name',
              controller: _companyController,
              leadingIcon: Iconsax.building,
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Email',
              hint: 'name@company.com',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              leadingIcon: Iconsax.sms,
              validator: Validators.email,
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Phone',
              hint: '+1 555 000 0000',
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              leadingIcon: Iconsax.call,
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'City',
              hint: 'Karachi, Dubai, London',
              controller: _countryController,
              leadingIcon: Iconsax.location,
            ),
            const SizedBox(height: AppSpacing.md),
            _KDropdown(
              label: 'Service Type',
              value: _serviceType,
              values: serviceTypes,
              onChanged: (value) => setState(() => _serviceType = value),
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Budget',
              hint: '5000',
              controller: _budgetController,
              keyboardType: TextInputType.number,
              leadingIcon: Iconsax.money,
              trailingIcon: const Padding(
                padding: EdgeInsets.only(top: 14),
                child: Text('USD', style: AppTypography.caption),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _KDropdown(
              label: 'Stage',
              value: _status,
              values: leadStatusValues,
              labelFor: leadStatusLabel,
              onChanged: (value) => setState(() => _status = value),
            ),
            const SizedBox(height: AppSpacing.md),
            KTextField(
              label: 'Internal Notes',
              hint: 'Requirement, urgency, next action',
              controller: _notesController,
              maxLines: 4,
              leadingIcon: Iconsax.document_text,
            ),
            const SizedBox(height: AppSpacing.xl),
            KButton(
              label: 'Save Lead',
              icon: Iconsax.tick_circle,
              isLoading: _isSaving,
              onTap: _saveLead,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveLead() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);

    final draft = LeadDraft(
      name: _nameController.text,
      companyName: _companyController.text,
      email: _emailController.text,
      phone: _phoneController.text,
      country: _countryController.text,
      serviceType: _serviceType,
      budget: num.tryParse(_budgetController.text.trim()),
      status: _status,
      notes: _notesController.text,
    );

    try {
      final lead = await ref.read(crmRepositoryProvider).createLead(draft);
      ref.invalidate(leadsProvider);

      if (!mounted) return;
      context.go('/leads/${lead.id}');
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Bad state: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class LeadDetailScreen extends ConsumerWidget {
  const LeadDetailScreen({super.key, required this.leadId});

  final String leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lead = ref.watch(leadProvider(leadId));

    return Scaffold(
      appBar: KAppBar(
        title: 'Lead Detail',
        showBack: true,
        actions: [
          IconButton(
            tooltip: 'Follow-Up',
            icon: const Icon(Iconsax.calendar, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/leads/$leadId/follow-up'),
          ),
        ],
      ),
      body: lead.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.profile_2user,
              title: 'Lead not found',
              subtitle: 'This lead is no longer available.',
            );
          }

          return DefaultTabController(
            length: 3,
            child: Column(
              children: [
                const _CrmTabBar(tabs: ['Overview', 'Activity', 'Notes']),
                Expanded(
                  child: TabBarView(
                    children: [
                      _LeadOverviewTab(lead: item),
                      _LeadActivityTab(lead: item),
                      _LeadNotesTab(lead: item),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const _CrmLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Lead could not load',
          onRetry: () => ref.invalidate(leadProvider(leadId)),
        ),
      ),
    );
  }
}

class FollowUpScreen extends ConsumerStatefulWidget {
  const FollowUpScreen({super.key, required this.leadId});

  final String leadId;

  @override
  ConsumerState<FollowUpScreen> createState() => _FollowUpScreenState();
}

class _FollowUpScreenState extends ConsumerState<FollowUpScreen> {
  final _noteController = TextEditingController();
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  var _isSaving = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final followUpAt = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _time.hour,
      _time.minute,
    );

    return Scaffold(
      appBar: const KAppBar(title: 'Schedule Follow-Up', showBack: true),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          KCard(
            child: Column(
              children: [
                _ActionRow(
                  icon: Iconsax.calendar,
                  label: 'Date',
                  value: KDateUtils.shortDate(_date),
                  onTap: _pickDate,
                ),
                const Divider(),
                _ActionRow(
                  icon: Iconsax.clock,
                  label: 'Time',
                  value: _time.format(context),
                  onTap: _pickTime,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          KTextField(
            label: 'Follow-Up Notes',
            hint: 'What should the sales team do next?',
            controller: _noteController,
            maxLines: 4,
            leadingIcon: Iconsax.document_text,
          ),
          const SizedBox(height: AppSpacing.xl),
          KButton(
            label: 'Save Follow-Up',
            icon: Iconsax.tick_circle,
            isLoading: _isSaving,
            onTap: () => _save(followUpAt),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _save(DateTime followUpAt) async {
    setState(() => _isSaving = true);
    await ref
        .read(crmRepositoryProvider)
        .scheduleFollowUp(
          leadId: widget.leadId,
          followUpAt: followUpAt,
          note: _noteController.text,
        );
    ref.invalidate(leadsProvider);
    ref.invalidate(leadProvider(widget.leadId));

    if (!mounted) return;
    setState(() => _isSaving = false);
    context.go('/leads/${widget.leadId}');
  }
}

class ClientsListScreen extends ConsumerStatefulWidget {
  const ClientsListScreen({super.key});

  @override
  ConsumerState<ClientsListScreen> createState() => _ClientsListScreenState();
}

class _ClientsListScreenState extends ConsumerState<ClientsListScreen> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final clients = ref.watch(clientsProvider);

    return Scaffold(
      appBar: const KAppBar(title: 'Clients'),
      body: clients.when(
        data: (items) {
          final filtered = _filterClients(items);
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              KSearchBar(
                hint: 'Search clients',
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: AppSpacing.md),
              if (filtered.isEmpty)
                const KEmptyState(
                  icon: Iconsax.people,
                  title: 'No clients found',
                  subtitle:
                      'Converted leads and registered clients appear here.',
                )
              else
                for (final client in filtered) ...[
                  _ClientCard(client: client),
                  const SizedBox(height: AppSpacing.sm),
                ],
            ],
          );
        },
        loading: () => const _CrmLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Clients could not load',
          onRetry: () => ref.invalidate(clientsProvider),
        ),
      ),
    );
  }

  List<CrmClient> _filterClients(List<CrmClient> clients) {
    final normalizedQuery = _query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return clients;

    return clients.where((client) {
      return client.name.toLowerCase().contains(normalizedQuery) ||
          client.displayCompany.toLowerCase().contains(normalizedQuery) ||
          (client.email ?? '').toLowerCase().contains(normalizedQuery);
    }).toList();
  }
}

class ClientDetailScreen extends ConsumerWidget {
  const ClientDetailScreen({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final client = ref.watch(clientProvider(clientId));

    return Scaffold(
      appBar: KAppBar(
        title: 'Client Detail',
        showBack: true,
        actions: [
          IconButton(
            tooltip: 'Edit Client',
            icon: const Icon(Iconsax.edit_2, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/clients/$clientId/edit'),
          ),
        ],
      ),
      body: client.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.people,
              title: 'Client not found',
              subtitle: 'This client record is no longer available.',
            );
          }

          return DefaultTabController(
            length: 3,
            child: Column(
              children: [
                const _CrmTabBar(tabs: ['Profile', 'Projects', 'Notes']),
                Expanded(
                  child: TabBarView(
                    children: [
                      _ClientProfileTab(client: item),
                      _ClientProjectsTab(client: item),
                      _ClientNotesTab(client: item),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const _CrmLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Client could not load',
          onRetry: () => ref.invalidate(clientProvider(clientId)),
        ),
      ),
    );
  }
}

class ClientProfileEditScreen extends ConsumerStatefulWidget {
  const ClientProfileEditScreen({super.key, required this.clientId});

  final String clientId;

  @override
  ConsumerState<ClientProfileEditScreen> createState() =>
      _ClientProfileEditScreenState();
}

class _ClientProfileEditScreenState
    extends ConsumerState<ClientProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _companyController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _countryController = TextEditingController();
  final _notesController = TextEditingController();
  var _status = 'active';
  var _didHydrate = false;
  var _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _companyController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _countryController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final client = ref.watch(clientProvider(widget.clientId));

    return Scaffold(
      appBar: const KAppBar(title: 'Edit Client', showBack: true),
      body: client.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.people,
              title: 'Client not found',
              subtitle: 'This client record is no longer available.',
            );
          }
          _hydrate(item);

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KTextField(
                  label: 'Client Name',
                  controller: _nameController,
                  validator: (value) =>
                      Validators.required(value, label: 'Client name'),
                  leadingIcon: Iconsax.user,
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Company',
                  controller: _companyController,
                  leadingIcon: Iconsax.building,
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Email',
                  controller: _emailController,
                  validator: Validators.email,
                  leadingIcon: Iconsax.sms,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Phone',
                  controller: _phoneController,
                  leadingIcon: Iconsax.call,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'City',
                  controller: _countryController,
                  leadingIcon: Iconsax.location,
                ),
                const SizedBox(height: AppSpacing.md),
                _KDropdown(
                  label: 'Status',
                  value: _status,
                  values: clientStatusValues,
                  labelFor: clientStatusLabel,
                  onChanged: (value) => setState(() => _status = value),
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Notes',
                  controller: _notesController,
                  maxLines: 4,
                  leadingIcon: Iconsax.document_text,
                ),
                const SizedBox(height: AppSpacing.xl),
                KButton(
                  label: 'Save Client',
                  icon: Iconsax.tick_circle,
                  isLoading: _isSaving,
                  onTap: _saveClient,
                ),
              ],
            ),
          );
        },
        loading: () => const _CrmLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Client could not load',
          onRetry: () => ref.invalidate(clientProvider(widget.clientId)),
        ),
      ),
    );
  }

  void _hydrate(CrmClient client) {
    if (_didHydrate) return;
    _didHydrate = true;
    _nameController.text = client.name;
    _companyController.text = client.companyName ?? '';
    _emailController.text = client.email ?? '';
    _phoneController.text = client.phone ?? '';
    _countryController.text = client.country ?? '';
    _notesController.text = client.notes ?? '';
    _status = client.status;
  }

  Future<void> _saveClient() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);

    await ref
        .read(crmRepositoryProvider)
        .updateClient(
          clientId: widget.clientId,
          draft: ClientDraft(
            name: _nameController.text,
            companyName: _companyController.text,
            email: _emailController.text,
            phone: _phoneController.text,
            country: _countryController.text,
            status: _status,
            notes: _notesController.text,
          ),
        );
    ref.invalidate(clientsProvider);
    ref.invalidate(clientProvider(widget.clientId));

    if (!mounted) return;
    setState(() => _isSaving = false);
    context.go('/clients/${widget.clientId}');
  }
}

class _LeadCard extends StatelessWidget {
  const _LeadCard({required this.lead});

  final CrmLead lead;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/leads/${lead.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(lead.name, style: AppTypography.subtitle)),
              KBadge(label: lead.statusLabel, type: lead.statusBadge),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            lead.displayCompany,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              _MiniMetric(
                icon: Iconsax.box,
                value: lead.serviceType ?? 'Service',
              ),
              const SizedBox(width: AppSpacing.sm),
              _MiniMetric(
                icon: Iconsax.location,
                value: lead.country ?? 'City',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              KBadge(label: lead.scoreLabel, type: KBadgeType.ai),
              const Spacer(),
              if (lead.budget != null)
                Text(
                  CurrencyUtils.format(lead.budget!),
                  style: AppTypography.subtitle,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({required this.client});

  final CrmClient client;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/clients/${client.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(client.name, style: AppTypography.subtitle)),
              KBadge(label: client.statusLabel, type: client.statusBadge),
            ],
          ),
          const SizedBox(height: 2),
          Text(client.displayCompany, style: AppTypography.caption),
          const SizedBox(height: AppSpacing.sm),
          _InfoLine(icon: Iconsax.sms, text: client.email ?? 'No email'),
          const SizedBox(height: AppSpacing.xs),
          _InfoLine(icon: Iconsax.call, text: client.phone ?? 'No phone'),
        ],
      ),
    );
  }
}

class _PipelineColumn extends StatelessWidget {
  const _PipelineColumn({required this.status, required this.leads});

  final String status;
  final List<CrmLead> leads;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 280,
      child: Padding(
        padding: const EdgeInsets.only(right: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    leadStatusLabel(status),
                    style: AppTypography.subtitle,
                  ),
                ),
                KBadge(label: leads.length.toString(), type: KBadgeType.draft),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: leads.isEmpty
                  ? const KCard(
                      child: Text(
                        'No leads',
                        textAlign: TextAlign.center,
                        style: AppTypography.caption,
                      ),
                    )
                  : ListView.separated(
                      itemCount: leads.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final lead = leads[index];
                        return KCard(
                          onTap: () => context.push('/leads/${lead.id}'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(lead.name, style: AppTypography.body),
                              const SizedBox(height: 2),
                              Text(
                                lead.displayCompany,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  KBadge(
                                    label: lead.scoreLabel,
                                    type: KBadgeType.ai,
                                  ),
                                  const Spacer(),
                                  if (lead.budget != null)
                                    Text(
                                      CurrencyUtils.format(lead.budget!),
                                      style: AppTypography.caption.copyWith(
                                        color: AppColors.darkNavy,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeadOverviewTab extends StatelessWidget {
  const _LeadOverviewTab({required this.lead});

  final CrmLead lead;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        KCard(
          accentColor: AppColors.primaryBlue,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(lead.name, style: AppTypography.title)),
                  KBadge(label: lead.statusLabel, type: lead.statusBadge),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(lead.displayCompany, style: AppTypography.caption),
              const SizedBox(height: AppSpacing.md),
              _DetailRow(icon: Iconsax.sms, label: 'Email', value: lead.email),
              _DetailRow(icon: Iconsax.call, label: 'Phone', value: lead.phone),
              _DetailRow(
                icon: Iconsax.location,
                label: 'City',
                value: lead.country,
              ),
              _DetailRow(
                icon: Iconsax.box,
                label: 'Service',
                value: lead.serviceType,
              ),
              _DetailRow(
                icon: Iconsax.money,
                label: 'Budget',
                value: lead.budget == null
                    ? null
                    : CurrencyUtils.format(lead.budget!),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KCard(
          accentColor: AppColors.infoPurple,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Iconsax.cpu, size: 20, color: AppColors.infoPurple),
                  SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text('AI Summary', style: AppTypography.subtitle),
                  ),
                  KBadge(label: 'Review', type: KBadgeType.ai),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                lead.aiSummary ?? 'AI summary will appear after scoring.',
                style: AppTypography.body.copyWith(color: AppColors.mediumGray),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Next Action', style: AppTypography.subtitle),
              const SizedBox(height: AppSpacing.sm),
              _DetailRow(
                icon: Iconsax.calendar,
                label: 'Follow-Up',
                value: lead.nextFollowUpAt == null
                    ? 'Not scheduled'
                    : KDateUtils.shortDate(lead.nextFollowUpAt!),
              ),
              const SizedBox(height: AppSpacing.sm),
              KButton(
                label: 'Schedule Follow-Up',
                icon: Iconsax.calendar,
                type: KButtonType.secondary,
                onTap: () => context.push('/leads/${lead.id}/follow-up'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LeadActivityTab extends StatelessWidget {
  const _LeadActivityTab({required this.lead});

  final CrmLead lead;

  @override
  Widget build(BuildContext context) {
    final items = [
      _TimelineItem(
        icon: Iconsax.profile_2user,
        title: 'Lead created',
        subtitle: 'Source: ${lead.source}',
        time: KDateUtils.shortDate(lead.createdAt),
      ),
      _TimelineItem(
        icon: Iconsax.cpu,
        title: 'AI score prepared',
        subtitle: lead.scoreLabel,
        time: 'Ready',
      ),
      if (lead.nextFollowUpAt != null)
        _TimelineItem(
          icon: Iconsax.calendar,
          title: 'Follow-up scheduled',
          subtitle: KDateUtils.shortDate(lead.nextFollowUpAt!),
          time: 'Next',
        ),
    ];

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        for (final item in items) ...[
          _TimelineCard(item: item),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _LeadNotesTab extends StatelessWidget {
  const _LeadNotesTab({required this.lead});

  final CrmLead lead;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        KCard(
          child: Text(
            lead.internalNotes == null || lead.internalNotes!.isEmpty
                ? 'No internal notes yet.'
                : lead.internalNotes!,
            style: AppTypography.body.copyWith(color: AppColors.mediumGray),
          ),
        ),
      ],
    );
  }
}

class _ClientProfileTab extends StatelessWidget {
  const _ClientProfileTab({required this.client});

  final CrmClient client;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        KCard(
          accentColor: AppColors.successGreen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(client.name, style: AppTypography.title),
                  ),
                  KBadge(label: client.statusLabel, type: client.statusBadge),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(client.displayCompany, style: AppTypography.caption),
              const SizedBox(height: AppSpacing.md),
              _DetailRow(
                icon: Iconsax.sms,
                label: 'Email',
                value: client.email,
              ),
              _DetailRow(
                icon: Iconsax.call,
                label: 'Phone',
                value: client.phone,
              ),
              _DetailRow(
                icon: Iconsax.location,
                label: 'City',
                value: client.country,
              ),
              _DetailRow(
                icon: Iconsax.calendar,
                label: 'Client Since',
                value: KDateUtils.shortDate(client.createdAt),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: KButton(
                label: 'Message',
                icon: Iconsax.message,
                type: KButtonType.secondary,
                onTap: () => context.push('/messages'),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: KButton(
                label: 'Invoice',
                icon: Iconsax.receipt_2,
                type: KButtonType.ghost,
                onTap: () => context.push('/invoices/new'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ClientProjectsTab extends StatelessWidget {
  const _ClientProjectsTab({required this.client});

  final CrmClient client;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _ProjectSnapshot(
          name: '${client.displayCompany} Website',
          status: 'Active',
          progress: 0.68,
          route: '/projects/client-project',
        ),
        const SizedBox(height: AppSpacing.sm),
        _ProjectSnapshot(
          name: 'Monthly Growth Plan',
          status: 'Planning',
          progress: 0.24,
          route: '/projects/growth-plan',
        ),
      ],
    );
  }
}

class _ClientNotesTab extends StatelessWidget {
  const _ClientNotesTab({required this.client});

  final CrmClient client;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        KCard(
          child: Text(
            client.notes == null || client.notes!.isEmpty
                ? 'No client notes yet.'
                : client.notes!,
            style: AppTypography.body.copyWith(color: AppColors.mediumGray),
          ),
        ),
      ],
    );
  }
}

class _ProjectSnapshot extends StatelessWidget {
  const _ProjectSnapshot({
    required this.name,
    required this.status,
    required this.progress,
    required this.route,
  });

  final String name;
  final String status;
  final double progress;
  final String route;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push(route),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(name, style: AppTypography.subtitle)),
              KBadge(label: status, type: KBadgeType.info),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: AppColors.lightGray,
              valueColor: const AlwaysStoppedAnimation(AppColors.primaryBlue),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusFilter extends StatelessWidget {
  const _StatusFilter({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final entry = options.entries.elementAt(index);
          final isSelected = value == entry.key;
          return ChoiceChip(
            label: Text(entry.value),
            selected: isSelected,
            onSelected: (_) => onChanged(entry.key),
          );
        },
      ),
    );
  }
}

class _KDropdown extends StatelessWidget {
  const _KDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
    this.labelFor,
  });

  final String label;
  final String value;
  final List<String> values;
  final ValueChanged<String> onChanged;
  final String Function(String value)? labelFor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          initialValue: value,
          items: [
            for (final item in values)
              DropdownMenuItem(
                value: item,
                child: Text(labelFor?.call(item) ?? item),
              ),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
        ),
      ],
    );
  }
}

class _CrmTabBar extends StatelessWidget {
  const _CrmTabBar({required this.tabs});

  final List<String> tabs;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.borderGray)),
      ),
      child: TabBar(
        labelColor: AppColors.primaryBlue,
        unselectedLabelColor: AppColors.mediumGray,
        indicatorColor: AppColors.primaryBlue,
        labelStyle: AppTypography.caption.copyWith(fontWeight: FontWeight.w500),
        unselectedLabelStyle: AppTypography.caption,
        tabs: [for (final tab in tabs) Tab(text: tab)],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primaryBlue),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(label, style: AppTypography.caption)),
          Expanded(
            flex: 2,
            child: Text(
              value == null || value!.isEmpty ? 'Not set' : value!,
              textAlign: TextAlign.right,
              style: AppTypography.body,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.mediumGray),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption,
          ),
        ),
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: _InfoLine(icon: icon, text: value),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primaryBlue),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(label, style: AppTypography.body)),
            Text(value, style: AppTypography.caption),
            const SizedBox(width: AppSpacing.xs),
            const Icon(
              Iconsax.arrow_right_3,
              size: 16,
              color: AppColors.mediumGray,
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineItem {
  const _TimelineItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.time,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String time;
}

class _TimelineCard extends StatelessWidget {
  const _TimelineCard({required this.item});

  final _TimelineItem item;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(item.icon, size: 20, color: AppColors.primaryBlue),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: AppTypography.body),
                Text(item.subtitle, style: AppTypography.caption),
              ],
            ),
          ),
          Text(item.time, style: AppTypography.micro),
        ],
      ),
    );
  }
}

class _CrmLoadingList extends StatelessWidget {
  const _CrmLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        KShimmer.leadCard(),
        const SizedBox(height: AppSpacing.md),
        KShimmer.leadCard(),
        const SizedBox(height: AppSpacing.md),
        KShimmer.leadCard(),
      ],
    );
  }
}

const leadFilterOptions = {
  'all': 'All',
  'new': 'New',
  'qualified': 'Qualified',
  'proposal': 'Proposal',
  'follow_up': 'Follow-Up',
  'won': 'Won',
};

const pipelineStatuses = ['new', 'contacted', 'qualified', 'proposal', 'won'];
const leadStatusValues = [
  'new',
  'contacted',
  'qualified',
  'proposal',
  'follow_up',
  'won',
  'lost',
];
const clientStatusValues = ['active', 'paused', 'inactive'];
const serviceTypes = [
  'Website',
  'Mobile App',
  'SEO',
  'Ecommerce Growth',
  'CRM Setup',
  'AI Automation',
];

String leadStatusLabel(String value) {
  return switch (value) {
    'new' => 'New',
    'contacted' => 'Contacted',
    'qualified' => 'Qualified',
    'proposal' => 'Proposal',
    'follow_up' => 'Follow-Up',
    'won' => 'Won',
    'lost' => 'Lost',
    _ => value,
  };
}

String clientStatusLabel(String value) {
  return switch (value) {
    'active' => 'Active',
    'paused' => 'Paused',
    'inactive' => 'Inactive',
    _ => value,
  };
}
