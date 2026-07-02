class ServiceOffering {
  const ServiceOffering({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.startingPrice,
    required this.currency,
    required this.deliveryDays,
    required this.included,
    required this.packages,
    required this.faqs,
    required this.portfolioExamples,
    this.isActive = true,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final String category;
  final String description;
  final num startingPrice;
  final String currency;
  final int deliveryDays;
  final List<String> included;
  final List<ServicePackage> packages;
  final List<ServiceFaq> faqs;
  final List<String> portfolioExamples;
  final bool isActive;
  final int sortOrder;

  factory ServiceOffering.fromMap(Map<String, dynamic> map) {
    final id = map['id']?.toString() ?? '';
    final nestedPackages = map['service_packages'];
    return ServiceOffering(
      id: id,
      name: map['name']?.toString() ?? 'Service',
      category: map['category']?.toString() ?? 'Custom',
      description: map['description']?.toString() ?? '',
      startingPrice: _number(map['starting_price']),
      currency: map['currency']?.toString() ?? 'USD',
      deliveryDays: _int(map['delivery_days'], fallback: 14),
      included: _stringList(map['included']),
      packages: nestedPackages is List
          ? nestedPackages
                .map(
                  (item) => ServicePackage.fromMap(
                    Map<String, dynamic>.from(item),
                    fallbackServiceId: id,
                  ),
                )
                .toList()
          : const [],
      faqs: _faqList(map['faqs']),
      portfolioExamples: _stringList(map['portfolio']),
      isActive: map['is_active'] != false,
      sortOrder: _int(map['sort_order']),
    );
  }

  ServiceOffering copyWith({List<ServicePackage>? packages}) {
    return ServiceOffering(
      id: id,
      name: name,
      category: category,
      description: description,
      startingPrice: startingPrice,
      currency: currency,
      deliveryDays: deliveryDays,
      included: included,
      packages: packages ?? this.packages,
      faqs: faqs,
      portfolioExamples: portfolioExamples,
      isActive: isActive,
      sortOrder: sortOrder,
    );
  }
}

class ServicePackage {
  const ServicePackage({
    required this.id,
    required this.serviceId,
    required this.name,
    required this.description,
    required this.price,
    required this.currency,
    required this.deliveryDays,
    required this.features,
    this.isRecommended = false,
    this.sortOrder = 0,
  });

  final String id;
  final String serviceId;
  final String name;
  final String description;
  final num price;
  final String currency;
  final int deliveryDays;
  final List<String> features;
  final bool isRecommended;
  final int sortOrder;

  factory ServicePackage.fromMap(
    Map<String, dynamic> map, {
    String? fallbackServiceId,
  }) {
    return ServicePackage(
      id: map['id']?.toString() ?? '',
      serviceId: map['service_id']?.toString() ?? fallbackServiceId ?? '',
      name: map['name']?.toString() ?? 'Package',
      description: map['description']?.toString() ?? '',
      price: _number(map['price']),
      currency: map['currency']?.toString() ?? 'USD',
      deliveryDays: _int(map['delivery_days'], fallback: 14),
      features: _stringList(map['features']),
      isRecommended: map['is_recommended'] == true,
      sortOrder: _int(map['sort_order']),
    );
  }
}

class ServiceFaq {
  const ServiceFaq({required this.question, required this.answer});

  final String question;
  final String answer;
}

class RequirementDraft {
  const RequirementDraft({
    required this.serviceId,
    required this.serviceName,
    this.packageId,
    this.packageName,
    required this.businessName,
    required this.businessType,
    required this.country,
    required this.website,
    required this.budget,
    required this.timeline,
    required this.description,
    required this.preferredContact,
    required this.notes,
  });

  final String serviceId;
  final String serviceName;
  final String? packageId;
  final String? packageName;
  final String businessName;
  final String businessType;
  final String country;
  final String website;
  final num budget;
  final String timeline;
  final String description;
  final String preferredContact;
  final String notes;
}

class RequirementResult {
  const RequirementResult({required this.leadId});

  final String leadId;
}

const serviceCategories = [
  'All',
  'Mobile App',
  'Web',
  'Marketing',
  'SEO',
  'Branding',
  'Custom',
];

num _number(Object? value) {
  if (value is num) return value;
  return num.tryParse(value?.toString() ?? '') ?? 0;
}

int _int(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

List<String> _stringList(Object? value) {
  if (value is List) {
    return value.map((item) => item.toString()).toList();
  }
  return const [];
}

List<ServiceFaq> _faqList(Object? value) {
  if (value is! List) return const [];
  return value
      .map((item) {
        if (item is Map) {
          final map = Map<String, dynamic>.from(item);
          return ServiceFaq(
            question: map['question']?.toString() ?? '',
            answer: map['answer']?.toString() ?? '',
          );
        }
        return const ServiceFaq(question: '', answer: '');
      })
      .where((item) => item.question.isNotEmpty && item.answer.isNotEmpty)
      .toList();
}
