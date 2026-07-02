import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/route_guards.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_avatar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_error_state.dart';
import '../../../../core/widgets/k_shimmer.dart';
import '../../../../core/widgets/k_text_field.dart';
import '../../../auth/domain/auth_user.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../domain/settings_models.dart';
import '../providers/settings_providers.dart';

class SettingsMenuScreen extends ConsumerWidget {
  const SettingsMenuScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider).state;
    final user = authState.user;

    return Scaffold(
      appBar: const KAppBar(title: 'Settings'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (user != null)
            KCard(
              child: Row(
                children: [
                  KAvatar(initials: user.initials, imageUrl: user.avatarUrl),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name, style: AppTypography.subtitle),
                        const SizedBox(height: 2),
                        Text(
                          user.email,
                          style: AppTypography.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  KBadge(label: user.role.label, type: KBadgeType.info),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          _SettingsLink(
            icon: Iconsax.user,
            title: 'Profile Settings',
            subtitle: 'Name, email, phone, password',
            route: '/settings/profile',
          ),
          if (user?.role == UserRole.admin)
            _SettingsLink(
              icon: Iconsax.setting_2,
              title: 'Company Settings',
              subtitle: 'Currency, timezone, invoice prefix',
              route: '/settings/company',
            ),
          _SettingsLink(
            icon: Iconsax.mobile,
            title: 'App Settings',
            subtitle: 'Theme, language, shortcuts',
            route: '/settings/app',
          ),
          _SettingsLink(
            icon: Iconsax.lock,
            title: 'Security Settings',
            subtitle: 'Password, 2FA, devices',
            route: '/settings/security',
          ),
          _SettingsLink(
            icon: Iconsax.notification,
            title: 'Notification Settings',
            subtitle: 'Push and email preferences',
            route: '/settings/notifications',
          ),
          const SizedBox(height: AppSpacing.md),
          KButton(
            label: 'Log Out',
            type: KButtonType.destructive,
            icon: Iconsax.logout,
            onTap: () async {
              await ref.read(authControllerProvider).signOut();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
    );
  }
}

class ProfileSettingsScreen extends ConsumerStatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  ConsumerState<ProfileSettingsScreen> createState() =>
      _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends ConsumerState<ProfileSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late Future<ProfileSettings> _profileFuture;
  final _imagePicker = ImagePicker();
  var _hydrated = false;
  var _isSaving = false;
  var _isUploadingAvatar = false;
  String? _avatarUrl;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).state.user;
    if (user == null) {
      return const Scaffold(
        appBar: KAppBar(title: 'Profile Settings', showBack: true),
        body: KErrorState(message: 'Profile is not available'),
      );
    }

    return Scaffold(
      appBar: const KAppBar(title: 'Profile Settings', showBack: true),
      body: FutureBuilder<ProfileSettings>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const _SettingsLoadingList();
          }
          if (snapshot.hasError) {
            return KErrorState(
              message: 'Profile settings could not load',
              onRetry: _reloadProfile,
            );
          }

          _hydrateProfile(snapshot.data ?? ProfileSettings.fromUser(user));

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KCard(
                  child: Row(
                    children: [
                      KAvatar(
                        initials: _initials(_nameController.text),
                        imageUrl: _avatarUrl,
                        size: KAvatarSize.large,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Avatar', style: AppTypography.subtitle),
                            Text(
                              'Used across dashboard, messages, and support.',
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                      ),
                      KButton(
                        label: 'Change',
                        icon: Iconsax.image,
                        type: KButtonType.ghost,
                        isFullWidth: false,
                        isLoading: _isUploadingAvatar,
                        onTap: _isUploadingAvatar
                            ? null
                            : () => _pickAndUploadAvatar(user),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Name',
                  hint: 'Full name',
                  controller: _nameController,
                  validator: (value) =>
                      Validators.required(value, label: 'Name'),
                  leadingIcon: Iconsax.user,
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Email',
                  hint: 'name@company.com',
                  controller: _emailController,
                  validator: Validators.email,
                  leadingIcon: Iconsax.sms,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Phone',
                  hint: '+92 300 000 0000',
                  controller: _phoneController,
                  leadingIcon: Iconsax.call,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: AppSpacing.lg),
                const _SectionTitle('Change Password'),
                const SizedBox(height: AppSpacing.sm),
                KTextField(
                  label: 'Current Password',
                  hint: 'Current password',
                  controller: _currentPasswordController,
                  leadingIcon: Iconsax.lock,
                  obscureText: true,
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'New Password',
                  hint: 'New password',
                  controller: _newPasswordController,
                  leadingIcon: Iconsax.lock,
                  obscureText: true,
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Confirm Password',
                  hint: 'Confirm password',
                  controller: _confirmPasswordController,
                  leadingIcon: Iconsax.lock,
                  obscureText: true,
                ),
                const SizedBox(height: AppSpacing.xl),
                KButton(
                  label: 'Save Profile',
                  icon: Iconsax.tick_circle,
                  isLoading: _isSaving,
                  onTap: _isSaving ? null : () => _saveProfile(user),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<ProfileSettings> _loadProfile() async {
    final user = ref.read(authControllerProvider).state.user;
    if (user == null) throw StateError('No authenticated user');
    return ref.read(settingsRepositoryProvider).getProfile(user);
  }

  void _reloadProfile() {
    setState(() {
      _hydrated = false;
      _profileFuture = _loadProfile();
    });
  }

  void _hydrateProfile(ProfileSettings profile) {
    if (_hydrated) return;
    _nameController.text = profile.name;
    _emailController.text = profile.email;
    _phoneController.text = profile.phone ?? '';
    _avatarUrl = profile.avatarUrl;
    _hydrated = true;
  }

  Future<void> _pickAndUploadAvatar(AuthUser user) async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 92,
      maxWidth: 1200,
      maxHeight: 1200,
    );
    if (picked == null) return;

    setState(() => _isUploadingAvatar = true);
    try {
      final url = await ref
          .read(settingsRepositoryProvider)
          .uploadProfileAvatar(user: user, file: picked);
      await ref
          .read(authControllerProvider)
          .updateCurrentUser(
            name: _nameController.text,
            email: _emailController.text,
            phone: _phoneController.text,
            avatarUrl: url,
          );
      if (!mounted) return;
      setState(() => _avatarUrl = url);
      _showMessage('Profile photo updated');
    } catch (error) {
      if (!mounted) return;
      _showMessage(error.toString().replaceFirst('AuthException: ', ''));
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  Future<void> _saveProfile(AuthUser user) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final newPassword = _newPasswordController.text.trim();
    if (newPassword.isNotEmpty) {
      if (_currentPasswordController.text.trim().isEmpty) {
        _showMessage('Enter current password');
        return;
      }
      if (newPassword.length < 6) {
        _showMessage('New password must be at least 6 characters');
        return;
      }
      if (newPassword != _confirmPasswordController.text.trim()) {
        _showMessage('New passwords do not match');
        return;
      }
    }

    setState(() => _isSaving = true);
    final profile = ProfileSettings(
      name: _nameController.text.trim(),
      email: _emailController.text.trim().toLowerCase(),
      phone: _phoneController.text.trim(),
      avatarUrl: _avatarUrl,
    );

    await ref
        .read(settingsRepositoryProvider)
        .saveProfile(user: user, profile: profile);
    if (newPassword.isNotEmpty) {
      await ref.read(settingsRepositoryProvider).changePassword(newPassword);
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
    }
    await ref
        .read(authControllerProvider)
        .updateCurrentUser(
          name: profile.name,
          email: profile.email,
          phone: profile.phone,
          avatarUrl: profile.avatarUrl,
        );

    if (!mounted) return;
    setState(() => _isSaving = false);
    _showMessage('Profile saved');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class CompanySettingsScreen extends ConsumerStatefulWidget {
  const CompanySettingsScreen({super.key});

  @override
  ConsumerState<CompanySettingsScreen> createState() =>
      _CompanySettingsScreenState();
}

class _CompanySettingsScreenState extends ConsumerState<CompanySettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _invoicePrefixController = TextEditingController();

  late Future<CompanySettings> _companyFuture;
  var _currency = CompanySettings.defaults.currency;
  var _timezone = CompanySettings.defaults.timezone;
  var _hydrated = false;
  var _isSaving = false;

  @override
  void initState() {
    super.initState();
    _companyFuture = ref.read(settingsRepositoryProvider).getCompanySettings();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _invoicePrefixController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const KAppBar(title: 'Company Settings', showBack: true),
      body: FutureBuilder<CompanySettings>(
        future: _companyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const _SettingsLoadingList();
          }
          if (snapshot.hasError) {
            return KErrorState(
              message: 'Company settings could not load',
              onRetry: _reloadCompany,
            );
          }

          _hydrateCompany(snapshot.data ?? CompanySettings.defaults);

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                KCard(
                  child: Row(
                    children: [
                      const KAvatar(initials: 'KU'),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Company Logo', style: AppTypography.subtitle),
                            Text(
                              'Kurchu brand mark',
                              style: AppTypography.caption,
                            ),
                          ],
                        ),
                      ),
                      KButton(
                        label: 'Change',
                        icon: Iconsax.image,
                        type: KButtonType.ghost,
                        isFullWidth: false,
                        onTap: () =>
                            _showMessage('Logo picker ready for storage setup'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Company Name',
                  hint: 'Kurchu',
                  controller: _nameController,
                  validator: (value) =>
                      Validators.required(value, label: 'Company name'),
                  leadingIcon: Iconsax.setting_2,
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Email',
                  hint: 'company@email.com',
                  controller: _emailController,
                  validator: Validators.email,
                  leadingIcon: Iconsax.sms,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Phone',
                  hint: '+92 300 000 0000',
                  controller: _phoneController,
                  leadingIcon: Iconsax.call,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Address',
                  hint: 'Office address',
                  controller: _addressController,
                  leadingIcon: Iconsax.location,
                  maxLines: 3,
                ),
                const SizedBox(height: AppSpacing.md),
                _DropdownSetting(
                  label: 'Currency',
                  icon: Iconsax.wallet,
                  value: _currency,
                  options: supportedCurrencies,
                  onChanged: (value) => setState(() => _currency = value),
                ),
                const SizedBox(height: AppSpacing.md),
                _DropdownSetting(
                  label: 'Timezone',
                  icon: Iconsax.clock,
                  value: _timezone,
                  options: supportedTimezones,
                  onChanged: (value) => setState(() => _timezone = value),
                ),
                const SizedBox(height: AppSpacing.md),
                KTextField(
                  label: 'Invoice Prefix',
                  hint: 'INV-',
                  controller: _invoicePrefixController,
                  validator: (value) =>
                      Validators.required(value, label: 'Invoice prefix'),
                  leadingIcon: Iconsax.receipt_2,
                ),
                const SizedBox(height: AppSpacing.xl),
                KButton(
                  label: 'Save Company',
                  icon: Iconsax.tick_circle,
                  isLoading: _isSaving,
                  onTap: _isSaving ? null : _saveCompany,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _reloadCompany() {
    setState(() {
      _hydrated = false;
      _companyFuture = ref
          .read(settingsRepositoryProvider)
          .getCompanySettings();
    });
  }

  void _hydrateCompany(CompanySettings settings) {
    if (_hydrated) return;
    _nameController.text = settings.name;
    _emailController.text = settings.email;
    _phoneController.text = settings.phone;
    _addressController.text = settings.address;
    _invoicePrefixController.text = settings.invoicePrefix;
    _currency = settings.currency;
    _timezone = settings.timezone;
    _hydrated = true;
  }

  Future<void> _saveCompany() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);

    final settings = CompanySettings(
      name: _nameController.text.trim(),
      email: _emailController.text.trim().toLowerCase(),
      phone: _phoneController.text.trim(),
      address: _addressController.text.trim(),
      currency: _currency,
      timezone: _timezone,
      invoicePrefix: _invoicePrefixController.text.trim(),
    );
    await ref.read(settingsRepositoryProvider).saveCompanySettings(settings);

    if (!mounted) return;
    setState(() => _isSaving = false);
    _showMessage('Company settings saved');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class AppSettingsScreen extends ConsumerStatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  ConsumerState<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends ConsumerState<AppSettingsScreen> {
  late Future<AppSettings> _settingsFuture;
  var _theme = AppSettings.defaults.theme;
  var _palette = AppSettings.defaults.palette;
  var _language = AppSettings.defaults.language;
  var _compactMode = AppSettings.defaults.compactMode;
  var _hydrated = false;
  var _isSaving = false;

  @override
  void initState() {
    super.initState();
    _settingsFuture = ref.read(settingsRepositoryProvider).getAppSettings();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const KAppBar(title: 'App Settings', showBack: true),
      body: FutureBuilder<AppSettings>(
        future: _settingsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const _SettingsLoadingList();
          }
          if (snapshot.hasError) {
            return KErrorState(
              message: 'App settings could not load',
              onRetry: _reloadSettings,
            );
          }

          _hydrateSettings(snapshot.data ?? AppSettings.defaults);

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              const _SectionTitle('Theme'),
              const SizedBox(height: AppSpacing.sm),
              _ThemeSelector(
                value: _theme,
                onChanged: (value) => setState(() => _theme = value),
              ),
              const SizedBox(height: AppSpacing.md),
              const _SectionTitle('Palette'),
              const SizedBox(height: AppSpacing.sm),
              _PaletteSelector(
                value: _palette,
                onChanged: (value) => setState(() => _palette = value),
              ),
              const SizedBox(height: AppSpacing.md),
              _DropdownSetting(
                label: 'Language',
                icon: Iconsax.global,
                value: _language,
                options: const ['English'],
                onChanged: (value) => setState(() => _language = value),
              ),
              const SizedBox(height: AppSpacing.md),
              _SwitchSetting(
                icon: Iconsax.mobile,
                title: 'Compact Mode',
                subtitle: 'Denser lists and cards',
                value: _compactMode,
                onChanged: (value) => setState(() => _compactMode = value),
              ),
              const SizedBox(height: AppSpacing.md),
              _SettingsLink(
                icon: Iconsax.notification,
                title: 'Notification Preferences',
                subtitle: 'Push and email alerts',
                route: '/settings/notifications',
              ),
              _SettingsLink(
                icon: Iconsax.lock,
                title: 'Security Settings',
                subtitle: 'Password and active devices',
                route: '/settings/security',
              ),
              const SizedBox(height: AppSpacing.md),
              KButton(
                label: 'Save App Settings',
                icon: Iconsax.tick_circle,
                isLoading: _isSaving,
                onTap: _isSaving ? null : _saveSettings,
              ),
            ],
          );
        },
      ),
    );
  }

  void _reloadSettings() {
    setState(() {
      _hydrated = false;
      _settingsFuture = ref.read(settingsRepositoryProvider).getAppSettings();
    });
  }

  void _hydrateSettings(AppSettings settings) {
    if (_hydrated) return;
    _theme = supportedThemes.contains(settings.theme)
        ? settings.theme
        : AppSettings.defaults.theme;
    _palette = supportedPalettes.containsKey(settings.palette)
        ? settings.palette
        : AppSettings.defaults.palette;
    _language = settings.language;
    _compactMode = settings.compactMode;
    _hydrated = true;
  }

  Future<void> _saveSettings() async {
    setState(() => _isSaving = true);
    await ref
        .read(settingsRepositoryProvider)
        .saveAppSettings(
          AppSettings(
            theme: _theme,
            palette: _palette,
            language: _language,
            compactMode: _compactMode,
          ),
        );
    ref.invalidate(appSettingsProvider);
    if (!mounted) return;
    setState(() => _isSaving = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('App settings saved')));
  }
}

class _PaletteSelector extends StatelessWidget {
  const _PaletteSelector({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final entry in supportedPalettes.entries)
            _PaletteChip(
              value: entry.key,
              label: entry.value,
              isSelected: value == entry.key,
              onTap: () => onChanged(entry.key),
            ),
        ],
      ),
    );
  }
}

class _ThemeSelector extends StatelessWidget {
  const _ThemeSelector({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          Expanded(
            child: _ThemeChoice(
              label: 'Light',
              icon: Iconsax.sun_1,
              isSelected: value == 'light',
              onTap: () => onChanged('light'),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _ThemeChoice(
              label: 'Dark',
              icon: Iconsax.moon,
              isSelected: value == 'dark',
              onTap: () => onChanged('dark'),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _ThemeChoice(
              label: 'System',
              icon: Iconsax.mobile,
              isSelected: value == 'system',
              onTap: () => onChanged('system'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeChoice extends StatelessWidget {
  const _ThemeChoice({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Ink(
        height: 76,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.lightBlue : AppColors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? AppColors.primaryBlue : AppColors.borderGray,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? AppColors.primaryBlue : AppColors.mediumGray,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? AppColors.primaryBlue : AppColors.darkNavy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaletteChip extends StatelessWidget {
  const _PaletteChip({
    required this.value,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String value;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = switch (value) {
      'emerald' => const [AppColors.successGreen, AppColors.primaryBlue],
      'royal' => const [AppColors.infoPurple, AppColors.successGreen],
      'graphite' => const [AppColors.darkNavy, AppColors.warningAmber],
      _ => const [AppColors.primaryBlue, AppColors.infoPurple],
    };

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Ink(
        width: 132,
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.lightBlue : AppColors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? colors.first : AppColors.borderGray,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final color in colors)
              Container(
                width: 18,
                height: 18,
                margin: const EdgeInsets.only(right: 4),
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.white, width: 2),
                ),
              ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: isSelected ? colors.first : AppColors.mediumGray,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late Future<SecuritySettings> _securityFuture;
  var _twoFactorEnabled = false;
  var _hydrated = false;
  var _isSaving = false;

  @override
  void initState() {
    super.initState();
    _securityFuture = ref
        .read(settingsRepositoryProvider)
        .getSecuritySettings();
  }

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const KAppBar(title: 'Security Settings', showBack: true),
      body: FutureBuilder<SecuritySettings>(
        future: _securityFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const _SettingsLoadingList();
          }
          if (snapshot.hasError) {
            return KErrorState(
              message: 'Security settings could not load',
              onRetry: _reloadSecurity,
            );
          }

          final settings = snapshot.data!;
          _hydrateSecurity(settings);

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              const _SectionTitle('Change Password'),
              const SizedBox(height: AppSpacing.sm),
              KTextField(
                label: 'Current Password',
                hint: 'Current password',
                controller: _currentPasswordController,
                leadingIcon: Iconsax.lock,
                obscureText: true,
              ),
              const SizedBox(height: AppSpacing.md),
              KTextField(
                label: 'New Password',
                hint: 'New password',
                controller: _newPasswordController,
                leadingIcon: Iconsax.lock,
                obscureText: true,
              ),
              const SizedBox(height: AppSpacing.md),
              KTextField(
                label: 'Confirm Password',
                hint: 'Confirm password',
                controller: _confirmPasswordController,
                leadingIcon: Iconsax.lock,
                obscureText: true,
              ),
              const SizedBox(height: AppSpacing.md),
              KButton(
                label: 'Update Password',
                icon: Iconsax.tick_circle,
                isLoading: _isSaving,
                onTap: _isSaving ? null : _changePassword,
              ),
              const SizedBox(height: AppSpacing.lg),
              _SwitchSetting(
                icon: Iconsax.shield,
                title: 'Two-Factor Authentication',
                subtitle: 'Coming soon - Supabase MFA setup required',
                value: _twoFactorEnabled,
                onChanged: _toggleTwoFactor,
              ),
              const SizedBox(height: AppSpacing.lg),
              const _SectionTitle('Active Device Sessions'),
              const SizedBox(height: AppSpacing.sm),
              for (final session in settings.sessions) ...[
                _DeviceSessionCard(
                  session: session,
                  onRevoke: session.isCurrent
                      ? null
                      : () => _revokeSession(session.id),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.md),
              const _SectionTitle('Login History'),
              const SizedBox(height: AppSpacing.sm),
              for (final entry in settings.loginHistory.take(10)) ...[
                _LoginHistoryCard(entry: entry),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          );
        },
      ),
    );
  }

  void _reloadSecurity() {
    setState(() {
      _hydrated = false;
      _securityFuture = ref
          .read(settingsRepositoryProvider)
          .getSecuritySettings();
    });
  }

  void _hydrateSecurity(SecuritySettings settings) {
    if (_hydrated) return;
    _twoFactorEnabled = settings.twoFactorEnabled;
    _hydrated = true;
  }

  Future<void> _toggleTwoFactor(bool value) async {
    await ref.read(settingsRepositoryProvider).setTwoFactorEnabled(value);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('2FA setup is coming soon')));
  }

  Future<void> _changePassword() async {
    final current = _currentPasswordController.text.trim();
    final next = _newPasswordController.text.trim();
    final confirm = _confirmPasswordController.text.trim();

    if (current.isEmpty || next.isEmpty || confirm.isEmpty) {
      _showMessage('Fill all password fields');
      return;
    }
    if (next.length < 6) {
      _showMessage('New password must be at least 6 characters');
      return;
    }
    if (next != confirm) {
      _showMessage('New passwords do not match');
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ref.read(settingsRepositoryProvider).changePassword(next);
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      if (!mounted) return;
      _showMessage('Password updated');
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        error
            .toString()
            .replaceFirst('AuthException(message: ', '')
            .replaceFirst(')', ''),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _revokeSession(String id) async {
    await ref.read(settingsRepositoryProvider).revokeSession(id);
    if (!mounted) return;
    _showMessage('Session logged out');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _SettingsLink extends StatelessWidget {
  const _SettingsLink({
    required this.icon,
    required this.title,
    required this.route,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String route;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: KCard(
        onTap: () => context.push(route),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primaryBlue),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTypography.body),
                  if (subtitle != null) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(subtitle!, style: AppTypography.caption),
                  ],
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
      ),
    );
  }
}

class _DropdownSetting extends StatelessWidget {
  const _DropdownSetting({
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

class _SwitchSetting extends StatelessWidget {
  const _SwitchSetting({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primaryBlue),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.body),
                Text(subtitle, style: AppTypography.caption),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _DeviceSessionCard extends StatelessWidget {
  const _DeviceSessionCard({required this.session, this.onRevoke});

  final DeviceSession session;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          const Icon(Iconsax.mobile, size: 20, color: AppColors.primaryBlue),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(session.device, style: AppTypography.body),
                    ),
                    if (session.isCurrent) ...[
                      const SizedBox(width: AppSpacing.xs),
                      const KBadge(label: 'Current', type: KBadgeType.success),
                    ],
                  ],
                ),
                Text(
                  '${session.location} • ${_formatDate(session.lastActiveAt)}',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          if (onRevoke != null)
            IconButton(
              tooltip: 'Log out',
              onPressed: onRevoke,
              icon: const Icon(Iconsax.logout, size: 18),
            ),
        ],
      ),
    );
  }
}

class _LoginHistoryCard extends StatelessWidget {
  const _LoginHistoryCard({required this.entry});

  final LoginHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          const Icon(Iconsax.shield, size: 20, color: AppColors.successGreen),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.device, style: AppTypography.body),
                Text(
                  '${entry.location} • ${_formatDate(entry.loggedInAt)}',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          KBadge(label: entry.status, type: KBadgeType.success),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(title, style: AppTypography.subtitle);
  }
}

class _SettingsLoadingList extends StatelessWidget {
  const _SettingsLoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: const [
        KShimmer(child: SizedBox(height: 84, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 72, width: double.infinity)),
        SizedBox(height: AppSpacing.sm),
        KShimmer(child: SizedBox(height: 72, width: double.infinity)),
      ],
    );
  }
}

String _formatDate(DateTime value) {
  return DateFormat('MMM d, h:mm a').format(value);
}

String _initials(String value) {
  final parts = value
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'KU';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
      .toUpperCase();
}
