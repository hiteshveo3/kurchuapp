import '../../auth/domain/auth_user.dart';

class ProfileSettings {
  const ProfileSettings({
    required this.name,
    required this.email,
    this.phone,
    this.avatarUrl,
  });

  final String name;
  final String email;
  final String? phone;
  final String? avatarUrl;

  factory ProfileSettings.fromUser(AuthUser user) {
    return ProfileSettings(
      name: user.name,
      email: user.email,
      phone: user.phone,
      avatarUrl: user.avatarUrl,
    );
  }

  factory ProfileSettings.fromMap(
    Map<String, dynamic> map, {
    required AuthUser fallback,
  }) {
    return ProfileSettings(
      name: map['full_name']?.toString() ?? fallback.name,
      email: map['email']?.toString() ?? fallback.email,
      phone: _stringOrNull(map['phone']),
      avatarUrl: _stringOrNull(map['avatar_url']),
    );
  }
}

class CompanySettings {
  const CompanySettings({
    required this.name,
    required this.email,
    required this.phone,
    required this.address,
    required this.currency,
    required this.timezone,
    required this.invoicePrefix,
    this.logoUrl,
  });

  final String name;
  final String email;
  final String phone;
  final String address;
  final String currency;
  final String timezone;
  final String invoicePrefix;
  final String? logoUrl;

  static const defaults = CompanySettings(
    name: 'Kurchu',
    email: 'thekurchu@gmail.com',
    phone: '',
    address: '',
    currency: 'USD',
    timezone: 'Asia/Karachi',
    invoicePrefix: 'INV-',
  );

  factory CompanySettings.fromMap(Map<String, dynamic> map) {
    return CompanySettings(
      name: map['name']?.toString() ?? defaults.name,
      email: map['email']?.toString() ?? defaults.email,
      phone: map['phone']?.toString() ?? defaults.phone,
      address: map['address']?.toString() ?? defaults.address,
      currency: map['default_currency']?.toString() ?? defaults.currency,
      timezone: map['timezone']?.toString() ?? defaults.timezone,
      invoicePrefix:
          map['invoice_prefix']?.toString() ?? defaults.invoicePrefix,
      logoUrl: _stringOrNull(map['logo_url']),
    );
  }

  Map<String, String> toStorage() {
    return {
      'name': name,
      'email': email,
      'phone': phone,
      'address': address,
      'currency': currency,
      'timezone': timezone,
      'invoicePrefix': invoicePrefix,
      'logoUrl': logoUrl ?? '',
    };
  }

  Map<String, dynamic> toSupabasePayload() {
    return {
      'name': name.trim(),
      'email': _emptyToNull(email),
      'phone': _emptyToNull(phone),
      'address': _emptyToNull(address),
      'default_currency': currency,
      'timezone': timezone,
      'invoice_prefix': invoicePrefix.trim().isEmpty
          ? defaults.invoicePrefix
          : invoicePrefix.trim(),
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  factory CompanySettings.fromStorage(Map<String, String> values) {
    return CompanySettings(
      name: values['name'] ?? defaults.name,
      email: values['email'] ?? defaults.email,
      phone: values['phone'] ?? defaults.phone,
      address: values['address'] ?? defaults.address,
      currency: values['currency'] ?? defaults.currency,
      timezone: values['timezone'] ?? defaults.timezone,
      invoicePrefix: values['invoicePrefix'] ?? defaults.invoicePrefix,
      logoUrl: _stringOrNull(values['logoUrl']),
    );
  }
}

class AppSettings {
  const AppSettings({
    required this.theme,
    required this.palette,
    required this.language,
    required this.compactMode,
  });

  final String theme;
  final String palette;
  final String language;
  final bool compactMode;

  static const defaults = AppSettings(
    theme: 'light',
    palette: 'kurchu',
    language: 'English',
    compactMode: false,
  );

  factory AppSettings.fromStorage(Map<String, String> values) {
    return AppSettings(
      theme: values['theme'] ?? defaults.theme,
      palette: values['palette'] ?? defaults.palette,
      language: values['language'] ?? defaults.language,
      compactMode: values['compactMode'] == 'true',
    );
  }

  Map<String, String> toStorage() {
    return {
      'theme': theme,
      'palette': palette,
      'language': language,
      'compactMode': compactMode.toString(),
    };
  }
}

class SecuritySettings {
  const SecuritySettings({
    required this.twoFactorEnabled,
    required this.sessions,
    required this.loginHistory,
  });

  final bool twoFactorEnabled;
  final List<DeviceSession> sessions;
  final List<LoginHistoryEntry> loginHistory;
}

class DeviceSession {
  const DeviceSession({
    required this.id,
    required this.device,
    required this.location,
    required this.lastActiveAt,
    this.isCurrent = false,
  });

  final String id;
  final String device;
  final String location;
  final DateTime lastActiveAt;
  final bool isCurrent;
}

class LoginHistoryEntry {
  const LoginHistoryEntry({
    required this.device,
    required this.location,
    required this.loggedInAt,
    required this.status,
  });

  final String device;
  final String location;
  final DateTime loggedInAt;
  final String status;
}

const supportedCurrencies = ['USD', 'AED', 'GBP', 'EUR', 'PKR', 'CAD', 'AUD'];
const supportedTimezones = [
  'Asia/Karachi',
  'Asia/Dubai',
  'Europe/London',
  'UTC',
  'America/New_York',
  'America/Toronto',
  'Australia/Sydney',
];
const supportedThemes = ['light', 'dark', 'system'];
const supportedPalettes = {
  'kurchu': 'Kurchu',
  'emerald': 'Emerald',
  'royal': 'Royal',
  'graphite': 'Graphite',
};

String? _stringOrNull(Object? value) {
  final text = value?.toString().trim();
  if (text == null || text.isEmpty) return null;
  return text;
}

String? _emptyToNull(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  return trimmed;
}
