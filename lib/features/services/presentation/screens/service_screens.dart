import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/currency_utils.dart';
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
import '../../domain/service_models.dart';
import '../providers/service_providers.dart';

class ServicesListScreen extends ConsumerStatefulWidget {
  const ServicesListScreen({super.key});

  @override
  ConsumerState<ServicesListScreen> createState() => _ServicesListScreenState();
}

class _ServicesListScreenState extends ConsumerState<ServicesListScreen> {
  var _query = '';
  var _category = 'All';

  @override
  Widget build(BuildContext context) {
    final services = ref.watch(servicesProvider);

    return Scaffold(
      appBar: KAppBar(
        title: 'Our Services',
        actions: [
          IconButton(
            tooltip: 'My bookings',
            icon: const Icon(Iconsax.calendar, size: 20),
            color: AppColors.mediumGray,
            onPressed: () => context.push('/bookings'),
          ),
        ],
      ),
      body: services.when(
        data: (items) {
          final filtered = _filterServices(items);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(servicesProvider),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KSearchBar(
                  hint: 'Search services',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: AppSpacing.md),
                _CategoryFilter(
                  value: _category,
                  onChanged: (value) => setState(() => _category = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  const KEmptyState(
                    icon: Iconsax.box,
                    title: 'No services found',
                    subtitle: 'Try another search or category.',
                  )
                else
                  for (final service in filtered) ...[
                    _ServiceCard(service: service),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
        loading: () => const _ServiceLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Services could not load',
          onRetry: () => ref.invalidate(servicesProvider),
        ),
      ),
    );
  }

  List<ServiceOffering> _filterServices(List<ServiceOffering> items) {
    final query = _query.trim().toLowerCase();
    return items.where((service) {
      final matchesCategory =
          _category == 'All' || service.category == _category;
      final matchesQuery =
          query.isEmpty ||
          service.name.toLowerCase().contains(query) ||
          service.description.toLowerCase().contains(query) ||
          service.category.toLowerCase().contains(query);
      return matchesCategory && matchesQuery;
    }).toList();
  }
}

class ServiceDetailScreen extends ConsumerWidget {
  const ServiceDetailScreen({super.key, required this.serviceId});

  final String serviceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(serviceDetailProvider(serviceId));

    return Scaffold(
      appBar: const KAppBar(title: 'Service Detail', showBack: true),
      body: service.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.box,
              title: 'Service not found',
              subtitle: 'This service is not available.',
            );
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              _ServiceHero(service: item),
              const SizedBox(height: AppSpacing.md),
              KCard(
                child: Text(
                  item.description,
                  style: AppTypography.body.copyWith(
                    color: AppColors.mediumGray,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _IncludedSection(items: item.included),
              const SizedBox(height: AppSpacing.md),
              Text('Packages', style: AppTypography.subtitle),
              const SizedBox(height: AppSpacing.sm),
              for (final package in item.packages.take(3)) ...[
                _PackagePreviewCard(package: package),
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.md),
              _FaqSection(faqs: item.faqs),
              const SizedBox(height: AppSpacing.md),
              _PortfolioSection(items: item.portfolioExamples),
              const SizedBox(height: 88),
            ],
          );
        },
        loading: () => const _ServiceLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Service detail could not load',
          onRetry: () => ref.invalidate(serviceDetailProvider(serviceId)),
        ),
      ),
      bottomNavigationBar: service.maybeWhen(
        data: (item) => item == null
            ? null
            : SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    border: Border(
                      top: BorderSide(color: AppColors.borderGray),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: KButton(
                          label: 'Book Consultation',
                          icon: Iconsax.calendar,
                          type: KButtonType.secondary,
                          onTap: () => context.push(
                            '/bookings/new?serviceId=${Uri.encodeComponent(item.id)}',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: KButton(
                          label: 'Get a Quote',
                          icon: Iconsax.document_text,
                          onTap: () =>
                              context.push('/services/${item.id}/requirements'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        orElse: () => null,
      ),
    );
  }
}

class PackageSelectionScreen extends ConsumerWidget {
  const PackageSelectionScreen({super.key, required this.serviceId});

  final String serviceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(serviceDetailProvider(serviceId));

    return Scaffold(
      appBar: const KAppBar(title: 'Select Package', showBack: true),
      body: service.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.box,
              title: 'Service not found',
              subtitle: 'This package list is not available.',
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Text(item.name, style: AppTypography.title),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Choose a package or request a custom quote.',
                style: AppTypography.body.copyWith(color: AppColors.mediumGray),
              ),
              const SizedBox(height: AppSpacing.md),
              for (final package in item.packages) ...[
                _PackageCard(
                  package: package,
                  onSelected: () => context.push(
                    '/services/${item.id}/requirements?package=${Uri.encodeComponent(package.id)}',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.md),
              KButton(
                label: 'Request Custom Quote',
                icon: Iconsax.document_text,
                type: KButtonType.ghost,
                onTap: () => context.push('/services/${item.id}/requirements'),
              ),
            ],
          );
        },
        loading: () => const _ServiceLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Packages could not load',
          onRetry: () => ref.invalidate(serviceDetailProvider(serviceId)),
        ),
      ),
    );
  }
}

class RequirementFormScreen extends ConsumerStatefulWidget {
  const RequirementFormScreen({
    super.key,
    required this.serviceId,
    this.selectedPackageId,
  });

  final String serviceId;
  final String? selectedPackageId;

  @override
  ConsumerState<RequirementFormScreen> createState() =>
      _RequirementFormScreenState();
}

class _RequirementFormScreenState extends ConsumerState<RequirementFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _businessNameController = TextEditingController();
  final _countryController = TextEditingController(text: 'United States');
  final _websiteController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _notesController = TextEditingController();

  var _step = 0;
  var _businessType = 'Startup';
  var _budget = 2500.0;
  var _timeline = 'This month';
  var _preferredContact = 'Email';
  var _isSubmitting = false;

  @override
  void dispose() {
    _businessNameController.dispose();
    _countryController.dispose();
    _websiteController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(serviceDetailProvider(widget.serviceId));

    return Scaffold(
      appBar: const KAppBar(title: 'Project Requirements', showBack: true),
      body: service.when(
        data: (item) {
          if (item == null) {
            return const KEmptyState(
              icon: Iconsax.document_text,
              title: 'Service not found',
              subtitle: 'The requirement form is not available.',
            );
          }

          final selectedPackage = _selectedPackage(item);
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _StepIndicator(step: _step),
                const SizedBox(height: AppSpacing.md),
                KCard(
                  child: Row(
                    children: [
                      _ServiceIcon(category: item.category, size: 28),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.name, style: AppTypography.subtitle),
                            Text(
                              selectedPackage?.name ?? 'Custom quote',
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_step == 0)
                  _BusinessStep(
                    businessNameController: _businessNameController,
                    countryController: _countryController,
                    websiteController: _websiteController,
                    businessType: _businessType,
                    onBusinessTypeChanged: (value) =>
                        setState(() => _businessType = value),
                  ),
                if (_step == 1)
                  _ScopeStep(
                    budget: _budget,
                    timeline: _timeline,
                    descriptionController: _descriptionController,
                    onBudgetChanged: (value) => setState(() => _budget = value),
                    onTimelineChanged: (value) =>
                        setState(() => _timeline = value),
                  ),
                if (_step == 2)
                  _ContactStep(
                    preferredContact: _preferredContact,
                    notesController: _notesController,
                    onContactChanged: (value) =>
                        setState(() => _preferredContact = value),
                  ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: [
                    if (_step > 0) ...[
                      Expanded(
                        child: KButton(
                          label: 'Back',
                          icon: Iconsax.arrow_left,
                          type: KButtonType.secondary,
                          onTap: _isSubmitting
                              ? null
                              : () => setState(() => _step--),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Expanded(
                      child: KButton(
                        label: _step == 2 ? 'Submit' : 'Next',
                        icon: _step == 2
                            ? Iconsax.tick_circle
                            : Iconsax.arrow_right,
                        isLoading: _isSubmitting,
                        onTap: _isSubmitting
                            ? null
                            : () => _step == 2
                                  ? _submit(item, selectedPackage)
                                  : _nextStep(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
        loading: () => const _ServiceLoadingList(),
        error: (_, _) => KErrorState(
          message: 'Requirement form could not load',
          onRetry: () =>
              ref.invalidate(serviceDetailProvider(widget.serviceId)),
        ),
      ),
    );
  }

  ServicePackage? _selectedPackage(ServiceOffering service) {
    final packageId = widget.selectedPackageId;
    if (packageId == null || packageId.isEmpty) return null;
    return service.packages
        .where((package) => package.id == packageId)
        .firstOrNull;
  }

  void _nextStep() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _step++);
  }

  Future<void> _submit(
    ServiceOffering service,
    ServicePackage? selectedPackage,
  ) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSubmitting = true);

    final result = await ref
        .read(serviceRepositoryProvider)
        .submitRequirements(
          RequirementDraft(
            serviceId: service.id,
            serviceName: service.name,
            packageId: selectedPackage?.id,
            packageName: selectedPackage?.name,
            businessName: _businessNameController.text,
            businessType: _businessType,
            country: _countryController.text,
            website: _websiteController.text,
            budget: _budget,
            timeline: _timeline,
            description: _descriptionController.text,
            preferredContact: _preferredContact,
            notes: _notesController.text,
          ),
        );

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Requirement submitted: ${result.leadId}')),
    );
    context.go('/services/${service.id}');
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service});

  final ServiceOffering service;

  @override
  Widget build(BuildContext context) {
    return KCard(
      onTap: () => context.push('/services/${service.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _ServiceIcon(category: service.category),
              const SizedBox(width: AppSpacing.sm),
              KBadge(label: service.category, type: KBadgeType.info),
              const Spacer(),
              KBadge(
                label: '${service.deliveryDays} days',
                type: KBadgeType.draft,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(service.name, style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.xs),
          Text(
            service.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.body.copyWith(color: AppColors.mediumGray),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  'From ${_money(service.startingPrice, service.currency)}',
                  style: AppTypography.body.copyWith(
                    color: AppColors.primaryBlue,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              KButton(
                label: 'View Details',
                icon: Iconsax.arrow_right,
                type: KButtonType.ghost,
                isFullWidth: false,
                onTap: () => context.push('/services/${service.id}'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ServiceHero extends StatelessWidget {
  const _ServiceHero({required this.service});

  final ServiceOffering service;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.lightBlue,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: _ServiceIcon(category: service.category, size: 32),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(service.name, style: AppTypography.title),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    KBadge(label: service.category),
                    KBadge(
                      label:
                          'From ${_money(service.startingPrice, service.currency)}',
                      type: KBadgeType.success,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IncludedSection extends StatelessWidget {
  const _IncludedSection({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("What's included", style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.sm),
          for (final item in items) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Iconsax.tick_circle,
                  size: 18,
                  color: AppColors.successGreen,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(item, style: AppTypography.body)),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _PackagePreviewCard extends StatelessWidget {
  const _PackagePreviewCard({required this.package});

  final ServicePackage package;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: package.isRecommended
          ? AppColors.primaryBlue
          : AppColors.borderGray,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(package.name, style: AppTypography.body),
                    ),
                    if (package.isRecommended) ...[
                      const SizedBox(width: AppSpacing.xs),
                      const KBadge(label: 'Most Popular', type: KBadgeType.ai),
                    ],
                  ],
                ),
                Text(
                  '${_money(package.price, package.currency)} • ${package.deliveryDays} days',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          const Icon(
            Iconsax.arrow_right,
            size: 18,
            color: AppColors.mediumGray,
          ),
        ],
      ),
    );
  }
}

class _PackageCard extends StatelessWidget {
  const _PackageCard({required this.package, required this.onSelected});

  final ServicePackage package;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return KCard(
      accentColor: package.isRecommended
          ? AppColors.primaryBlue
          : AppColors.borderGray,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(package.name, style: AppTypography.title)),
              if (package.isRecommended)
                const KBadge(label: 'Most Popular', type: KBadgeType.ai),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(package.description, style: AppTypography.caption),
          const SizedBox(height: AppSpacing.md),
          Text(
            _money(package.price, package.currency),
            style: AppTypography.title.copyWith(color: AppColors.primaryBlue),
          ),
          const SizedBox(height: AppSpacing.xs),
          KBadge(label: '${package.deliveryDays} days', type: KBadgeType.draft),
          const SizedBox(height: AppSpacing.md),
          for (final feature in package.features) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Iconsax.tick_circle,
                  size: 18,
                  color: AppColors.successGreen,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(feature, style: AppTypography.body)),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          const SizedBox(height: AppSpacing.md),
          KButton(
            label: 'Select',
            icon: Iconsax.tick_circle,
            onTap: onSelected,
          ),
        ],
      ),
    );
  }
}

class _FaqSection extends StatelessWidget {
  const _FaqSection({required this.faqs});

  final List<ServiceFaq> faqs;

  @override
  Widget build(BuildContext context) {
    if (faqs.isEmpty) return const SizedBox.shrink();
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('FAQs', style: AppTypography.subtitle),
          const SizedBox(height: AppSpacing.sm),
          for (final faq in faqs)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(faq.question, style: AppTypography.body),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(faq.answer, style: AppTypography.caption),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PortfolioSection extends StatelessWidget {
  const _PortfolioSection({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Portfolio Examples', style: AppTypography.subtitle),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 116,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemBuilder: (context, index) =>
                _PortfolioCard(title: items[index]),
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemCount: items.length,
          ),
        ),
      ],
    );
  }
}

class _PortfolioCard extends StatelessWidget {
  const _PortfolioCard({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 172,
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Iconsax.folder, color: AppColors.primaryBlue),
            const Spacer(),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body,
            ),
          ],
        ),
      ),
    );
  }
}

class _BusinessStep extends StatelessWidget {
  const _BusinessStep({
    required this.businessNameController,
    required this.countryController,
    required this.websiteController,
    required this.businessType,
    required this.onBusinessTypeChanged,
  });

  final TextEditingController businessNameController;
  final TextEditingController countryController;
  final TextEditingController websiteController;
  final String businessType;
  final ValueChanged<String> onBusinessTypeChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        KTextField(
          label: 'Business Name',
          hint: 'Your business name',
          controller: businessNameController,
          validator: (value) =>
              Validators.required(value, label: 'Business name'),
          leadingIcon: Iconsax.profile_2user,
        ),
        const SizedBox(height: AppSpacing.md),
        _DropdownInput(
          label: 'Business Type',
          icon: Iconsax.box,
          value: businessType,
          options: const [
            'Startup',
            'Small Business',
            'Agency',
            'Ecommerce',
            'Healthcare',
            'Education',
            'Custom',
          ],
          onChanged: onBusinessTypeChanged,
        ),
        const SizedBox(height: AppSpacing.md),
        KTextField(
          label: 'Country',
          hint: 'Country',
          controller: countryController,
          validator: (value) => Validators.required(value, label: 'Country'),
          leadingIcon: Iconsax.location,
        ),
        const SizedBox(height: AppSpacing.md),
        KTextField(
          label: 'Website',
          hint: 'https://example.com',
          controller: websiteController,
          leadingIcon: Iconsax.global,
          keyboardType: TextInputType.url,
        ),
      ],
    );
  }
}

class _ScopeStep extends StatelessWidget {
  const _ScopeStep({
    required this.budget,
    required this.timeline,
    required this.descriptionController,
    required this.onBudgetChanged,
    required this.onTimelineChanged,
  });

  final double budget;
  final String timeline;
  final TextEditingController descriptionController;
  final ValueChanged<double> onBudgetChanged;
  final ValueChanged<String> onTimelineChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        KCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Budget Range', style: AppTypography.caption),
              const SizedBox(height: AppSpacing.xs),
              Text(
                CurrencyUtils.format(budget),
                style: AppTypography.title.copyWith(
                  color: AppColors.primaryBlue,
                ),
              ),
              Slider(
                min: 500,
                max: 20000,
                divisions: 39,
                value: budget,
                label: CurrencyUtils.format(budget),
                onChanged: onBudgetChanged,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _DropdownInput(
          label: 'Timeline',
          icon: Iconsax.clock,
          value: timeline,
          options: const [
            'ASAP',
            'This month',
            '1-2 months',
            '3+ months',
            'Not sure',
          ],
          onChanged: onTimelineChanged,
        ),
        const SizedBox(height: AppSpacing.md),
        KTextField(
          label: 'Service Description',
          hint: 'Tell us what you want to build',
          controller: descriptionController,
          validator: (value) =>
              Validators.required(value, label: 'Description'),
          leadingIcon: Iconsax.document_text,
          maxLines: 5,
        ),
      ],
    );
  }
}

class _ContactStep extends StatelessWidget {
  const _ContactStep({
    required this.preferredContact,
    required this.notesController,
    required this.onContactChanged,
  });

  final String preferredContact;
  final TextEditingController notesController;
  final ValueChanged<String> onContactChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        KCard(
          child: Row(
            children: [
              const Icon(
                Iconsax.document_upload,
                size: 20,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Upload Files', style: AppTypography.body),
                    Text(
                      'Optional file upload will use document storage.',
                      style: AppTypography.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _DropdownInput(
          label: 'Preferred Contact Method',
          icon: Iconsax.message,
          value: preferredContact,
          options: const ['Email', 'Phone', 'WhatsApp', 'In-app Message'],
          onChanged: onContactChanged,
        ),
        const SizedBox(height: AppSpacing.md),
        KTextField(
          label: 'Notes',
          hint: 'Anything else we should know?',
          controller: notesController,
          leadingIcon: Iconsax.document_text,
          maxLines: 4,
        ),
      ],
    );
  }
}

class _DropdownInput extends StatelessWidget {
  const _DropdownInput({
    required this.label,
    required this.icon,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final IconData icon;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          key: ValueKey(value),
          initialValue: options.contains(value) ? value : options.first,
          items: [
            for (final option in options)
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
          decoration: InputDecoration(prefixIcon: Icon(icon, size: 18)),
        ),
      ],
    );
  }
}

class _CategoryFilter extends StatelessWidget {
  const _CategoryFilter({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final category in serviceCategories) ...[
            ChoiceChip(
              label: Text(category),
              selected: value == category,
              onSelected: (_) => onChanged(category),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < 3; index++) ...[
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 6,
              decoration: BoxDecoration(
                color: index <= step
                    ? AppColors.primaryBlue
                    : AppColors.borderGray,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          if (index < 2) const SizedBox(width: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _ServiceIcon extends StatelessWidget {
  const _ServiceIcon({required this.category, this.size = 22});

  final String category;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      _iconForCategory(category),
      size: size,
      color: AppColors.primaryBlue,
    );
  }

  IconData _iconForCategory(String value) {
    return switch (value) {
      'Mobile App' => Iconsax.mobile,
      'Web' => Iconsax.global,
      'Marketing' => Iconsax.chart,
      'SEO' => Iconsax.search_normal,
      'Branding' => Iconsax.star,
      _ => Iconsax.box,
    };
  }
}

class _ServiceLoadingList extends StatelessWidget {
  const _ServiceLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        KShimmer(child: SizedBox(height: 52, width: double.infinity)),
        SizedBox(height: AppSpacing.md),
        KShimmer(child: SizedBox(height: 176, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 176, width: double.infinity)),
      ],
    );
  }
}

String _money(num amount, String currency) {
  final symbol = switch (currency.toUpperCase()) {
    'AED' => 'AED ',
    'GBP' => 'GBP ',
    'EUR' => 'EUR ',
    'PKR' => 'PKR ',
    _ => r'$',
  };
  return CurrencyUtils.format(amount, symbol: symbol);
}
