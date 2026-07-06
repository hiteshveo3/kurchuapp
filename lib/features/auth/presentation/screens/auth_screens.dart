import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax/iconsax.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../app/router/route_guards.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/brand_assets.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/k_app_bar.dart';
import '../../../../core/widgets/k_badge.dart';
import '../../../../core/widgets/k_button.dart';
import '../../../../core/widgets/k_card.dart';
import '../../../../core/widgets/k_text_field.dart';
import '../../../settings/presentation/providers/settings_providers.dart';
import '../providers/auth_controller.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider).state;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: BrandAssets.hasAppFavicon
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.file(
                          File(BrandAssets.appFaviconPath),
                          width: 96,
                          height: 96,
                          fit: BoxFit.cover,
                        ),
                      )
                    : Text('Kurchu', style: AppTypography.display),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Kurchu',
                textAlign: TextAlign.center,
                style: AppTypography.display,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Business operating system',
                textAlign: TextAlign.center,
                style: AppTypography.body.copyWith(color: AppColors.mediumGray),
              ),
              const Spacer(),
              if (authState.isChecking)
                const Center(
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else ...[
                KButton(
                  label: 'Continue',
                  icon: Iconsax.arrow_right,
                  onTap: () => context.go('/onboarding'),
                ),
                const SizedBox(height: AppSpacing.sm),
                KButton(
                  label: 'Log In',
                  type: KButtonType.ghost,
                  onTap: () => context.go('/login'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  var _index = 0;

  static const _slides = [
    _OnboardingData(
      svgPath: 'assets/svgs/crm.svg',
      icon: Iconsax.profile_2user,
      title: 'CRM',
      text: 'Track leads, clients, proposals, and follow-ups.',
    ),
    _OnboardingData(
      svgPath: 'assets/svgs/delivery.svg',
      icon: Iconsax.task_square,
      title: 'Delivery',
      text: 'Keep projects, milestones, files, and tasks together.',
    ),
    _OnboardingData(
      svgPath: 'assets/svgs/messages.svg',
      icon: Iconsax.message,
      title: 'Messages',
      text: 'Move client and team communication into one audit trail.',
    ),
    _OnboardingData(
      svgPath: 'assets/svgs/ai.svg',
      icon: Iconsax.cpu,
      title: 'AI',
      text: 'Prepare reviewed drafts for summaries, replies, and proposals.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                child: TextButton(
                  onPressed: () => context.go('/login'),
                  child: Text(
                    'Skip',
                    style: AppTypography.body.copyWith(
                      color: AppColors.mediumGray,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (value) => setState(() => _index = value),
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return Center(
                    child: _OnboardingCard(
                      svgPath: slide.svgPath,
                      icon: slide.icon,
                      title: slide.title,
                      text: slide.text,
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < _slides.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: i == _index ? 24 : 8,
                          height: 8,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: i == _index
                                ? AppColors.primaryBlue
                                : AppColors.borderGray,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                  FloatingActionButton(
                    backgroundColor: AppColors.primaryBlue,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    onPressed: () {
                      if (_index == _slides.length - 1) {
                        context.go('/login');
                      } else {
                        _controller.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                    child: const Icon(Iconsax.arrow_right_1, color: AppColors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
  }
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final authState = auth.state;

    return Scaffold(
      backgroundColor: AppColors.lightGray,
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Image.asset(
                        'assets/appicon.png',
                        width: 96,
                        height: 96,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      'Welcome Back',
                      textAlign: TextAlign.center,
                      style: AppTypography.display.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Sign in to continue to Kurchu',
                      textAlign: TextAlign.center,
                      style: AppTypography.body.copyWith(
                        color: AppColors.mediumGray,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.darkNavy.withOpacity(0.04),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          KTextField(
                            label: 'Email Address',
                            hint: 'name@company.com',
                            controller: _emailController,
                            validator: Validators.email,
                            leadingIcon: Iconsax.sms,
                            keyboardType: TextInputType.emailAddress,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          KTextField(
                            label: 'Password',
                            hint: 'Enter your password',
                            controller: _passwordController,
                            validator: (value) =>
                                Validators.required(value, label: 'Password'),
                            leadingIcon: Iconsax.lock,
                            obscureText: true,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: authState.isBusy
                                  ? null
                                  : () => context.push('/forgot-password'),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                  vertical: AppSpacing.sm,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                'Forgot password?',
                                style: AppTypography.body.copyWith(
                                  color: AppColors.primaryBlue,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          KButton(
                            label: 'Log In',
                            icon: Iconsax.login,
                            isLoading: authState.isBusy,
                            onTap: () async {
                              if (!(_formKey.currentState?.validate() ?? false)) return;
                              final success = await ref
                                  .read(authControllerProvider)
                                  .signInWithEmail(
                                    email: _emailController.text,
                                    password: _passwordController.text,
                                    fallbackRole: UserRole.client,
                                  );
                              if (!context.mounted) return;
                              if (!success) {
                                _showMessage(
                                  context,
                                  ref.read(authControllerProvider).state.message,
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Don't have an account? ",
                          style: AppTypography.body.copyWith(
                            color: AppColors.mediumGray,
                          ),
                        ),
                        GestureDetector(
                          onTap: authState.isBusy ? null : () => context.go('/register'),
                          child: Text(
                            'Create one',
                            style: AppTypography.body.copyWith(
                              color: AppColors.primaryBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _cityController = TextEditingController();
  final _companyController = TextEditingController();
  final _websiteController = TextEditingController();
  final _serviceInterestController = TextEditingController();
  final _projectBriefController = TextEditingController();
  final _audienceController = TextEditingController();
  final _imagePicker = ImagePicker();
  var _role = UserRole.client;
  var _preferredContact = 'WhatsApp';
  var _budgetRange = 'Not sure yet';
  var _payoutMethod = 'Crypto';
  XFile? _avatarFile;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _cityController.dispose();
    _companyController.dispose();
    _websiteController.dispose();
    _serviceInterestController.dispose();
    _projectBriefController.dispose();
    _audienceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider).state;

    return Scaffold(
      backgroundColor: AppColors.lightGray,
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Image.asset(
                        'assets/appicon.png',
                        width: 80,
                        height: 80,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Join Kurchu',
                      textAlign: TextAlign.center,
                      style: AppTypography.display.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Create an account to get started',
                      textAlign: TextAlign.center,
                      style: AppTypography.body.copyWith(
                        color: AppColors.mediumGray,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.darkNavy.withOpacity(0.04),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _RoleSelector(
                            title: 'Account Type',
                            selectedRole: _role,
                            roles: const [UserRole.client, UserRole.referralPartner],
                            onChanged: (role) => setState(() => _role = role),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _RegisterPhotoCard(
                            file: _avatarFile,
                            onPick: authState.isBusy ? null : _pickAvatar,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          KTextField(
                            label: 'Full Name',
                            hint: 'Your name',
                            controller: _nameController,
                            validator: (value) =>
                                Validators.required(value, label: 'Full name'),
                            leadingIcon: Iconsax.user,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          KTextField(
                            label: 'Email Address',
                            hint: 'name@company.com',
                            controller: _emailController,
                            validator: Validators.email,
                            leadingIcon: Iconsax.sms,
                            keyboardType: TextInputType.emailAddress,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          KTextField(
                            label: 'Phone',
                            hint: '+1 555 000 0000',
                            controller: _phoneController,
                            validator: (value) => Validators.required(value, label: 'Phone'),
                            leadingIcon: Iconsax.call,
                            keyboardType: TextInputType.phone,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          KTextField(
                            label: 'Password',
                            hint: 'Create password',
                            controller: _passwordController,
                            validator: (value) =>
                                Validators.required(value, label: 'Password'),
                            leadingIcon: Iconsax.lock,
                            obscureText: true,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          KTextField(
                            label: 'City',
                            hint: 'Karachi',
                            controller: _cityController,
                            validator: (value) => Validators.required(value, label: 'City'),
                            leadingIcon: Iconsax.location,
                            keyboardType: TextInputType.streetAddress,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          KTextField(
                            label: 'Business / Company',
                            hint: 'Your brand or company name',
                            controller: _companyController,
                            validator: _role == UserRole.client
                                ? (value) =>
                                      Validators.required(value, label: 'Business name')
                                : null,
                            leadingIcon: Iconsax.building,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          KTextField(
                            label: 'Website or Social Link',
                            hint: 'https://example.com or Instagram page',
                            controller: _websiteController,
                            leadingIcon: Iconsax.global,
                            keyboardType: TextInputType.url,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _RegisterDropdown(
                            label: 'Preferred Contact',
                            icon: Iconsax.messages_2,
                            value: _preferredContact,
                            values: const ['WhatsApp', 'Email', 'Phone Call'],
                            onChanged: (value) => setState(() => _preferredContact = value),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          if (_role == UserRole.client)
                            _CustomerOnboardingFields(
                              serviceController: _serviceInterestController,
                              briefController: _projectBriefController,
                              budgetRange: _budgetRange,
                              onBudgetChanged: (value) => setState(() {
                                _budgetRange = value;
                              }),
                            )
                          else
                            _PartnerOnboardingFields(
                              audienceController: _audienceController,
                              payoutMethod: _payoutMethod,
                              onPayoutChanged: (value) => setState(() {
                                _payoutMethod = value;
                              }),
                            ),
                          const SizedBox(height: AppSpacing.xl),
                          KButton(
                            label: _role == UserRole.client
                                ? 'Register as Customer'
                                : 'Register as Partner',
                            icon: Iconsax.user_add,
                            isLoading: authState.isBusy,
                            onTap: () async {
                              if (!(_formKey.currentState?.validate() ?? false)) return;
                              if (_avatarFile == null) {
                                _showMessage(context, 'Add a profile photo to continue.');
                                return;
                              }
                              final success = await ref
                                  .read(authControllerProvider)
                                  .register(
                                    name: _nameController.text,
                                    email: _emailController.text,
                                    password: _passwordController.text,
                                    phone: _phoneController.text,
                                    role: _role,
                                    city: _cityController.text,
                                    companyName: _companyController.text,
                                    websiteUrl: _websiteController.text,
                                    serviceInterest: _serviceInterestController.text,
                                    budgetRange: _budgetRange,
                                    projectBrief: _projectBriefController.text,
                                    preferredContact: _preferredContact,
                                    audienceDescription: _audienceController.text,
                                    preferredPayoutMethod: _payoutMethod,
                                  );
                              if (!context.mounted) return;
                              if (success) {
                                final user = ref.read(authControllerProvider).state.user;
                                if (user != null && _avatarFile != null) {
                                  try {
                                    final url = await ref
                                        .read(settingsRepositoryProvider)
                                        .uploadProfileAvatar(user: user, file: _avatarFile!);
                                    await ref
                                        .read(authControllerProvider)
                                        .updateCurrentUser(
                                          name: user.name,
                                          email: user.email,
                                          phone: user.phone,
                                          avatarUrl: url,
                                        );
                                  } catch (_) {
                                    if (!context.mounted) return;
                                    _showMessage(
                                      context,
                                      'Account created. Add your photo from Profile Settings.',
                                    );
                                  }
                                }
                              } else {
                                _showMessage(
                                  context,
                                  ref.read(authControllerProvider).state.message,
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Already have an account? ",
                          style: AppTypography.body.copyWith(
                            color: AppColors.mediumGray,
                          ),
                        ),
                        GestureDetector(
                          onTap: authState.isBusy ? null : () => context.go('/login'),
                          child: Text(
                            'Log in',
                            style: AppTypography.body.copyWith(
                              color: AppColors.primaryBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickAvatar() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 92,
      maxWidth: 1200,
      maxHeight: 1200,
    );
    if (picked == null) return;
    setState(() => _avatarFile = picked);
  }
}

class _CustomerOnboardingFields extends StatelessWidget {
  const _CustomerOnboardingFields({
    required this.serviceController,
    required this.briefController,
    required this.budgetRange,
    required this.onBudgetChanged,
  });

  final TextEditingController serviceController;
  final TextEditingController briefController;
  final String budgetRange;
  final ValueChanged<String> onBudgetChanged;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Iconsax.task_square,
                size: 18,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text('Project Intake', style: AppTypography.caption),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          KTextField(
            label: 'Service Needed',
            hint: 'Website, app, SEO, branding...',
            controller: serviceController,
            validator: (value) =>
                Validators.required(value, label: 'Service needed'),
            leadingIcon: Iconsax.box,
          ),
          const SizedBox(height: AppSpacing.md),
          _RegisterDropdown(
            label: 'Budget Range',
            icon: Iconsax.money,
            value: budgetRange,
            values: const [
              'Not sure yet',
              'Under \$500',
              '\$500 - \$1,000',
              '\$1,000 - \$3,000',
              '\$3,000+',
            ],
            onChanged: onBudgetChanged,
          ),
          const SizedBox(height: AppSpacing.md),
          KTextField(
            label: 'Project Brief',
            hint: 'Tell us what you want to build, improve, or automate.',
            controller: briefController,
            validator: (value) =>
                Validators.required(value, label: 'Project brief'),
            leadingIcon: Iconsax.document_text,
            maxLines: 4,
            keyboardType: TextInputType.multiline,
          ),
        ],
      ),
    );
  }
}

class _PartnerOnboardingFields extends StatelessWidget {
  const _PartnerOnboardingFields({
    required this.audienceController,
    required this.payoutMethod,
    required this.onPayoutChanged,
  });

  final TextEditingController audienceController;
  final String payoutMethod;
  final ValueChanged<String> onPayoutChanged;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Iconsax.profile_2user,
                size: 18,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text('Partner Intake', style: AppTypography.caption),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          KTextField(
            label: 'Audience or Network',
            hint: 'Who can you refer to Kurchu?',
            controller: audienceController,
            validator: (value) =>
                Validators.required(value, label: 'Audience or network'),
            leadingIcon: Iconsax.people,
            maxLines: 3,
            keyboardType: TextInputType.multiline,
          ),
          const SizedBox(height: AppSpacing.md),
          _RegisterDropdown(
            label: 'Preferred Payout',
            icon: Iconsax.wallet,
            value: payoutMethod,
            values: const ['Crypto', 'Bank Transfer', 'Wise', 'PayPal'],
            onChanged: onPayoutChanged,
          ),
        ],
      ),
    );
  }
}

class _RegisterDropdown extends StatelessWidget {
  const _RegisterDropdown({
    required this.label,
    required this.icon,
    required this.value,
    required this.values,
    required this.onChanged,
  });

  final String label;
  final IconData icon;
  final String value;
  final List<String> values;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final effectiveValue = values.contains(value) ? value : values.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<String>(
          initialValue: effectiveValue,
          isExpanded: true,
          items: [
            for (final item in values)
              DropdownMenuItem<String>(value: item, child: Text(item)),
          ],
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
          decoration: InputDecoration(
            prefixIcon: Icon(icon, size: 18, color: AppColors.mediumGray),
          ),
        ),
      ],
    );
  }
}

class _RegisterPhotoCard extends StatelessWidget {
  const _RegisterPhotoCard({required this.file, required this.onPick});

  final XFile? file;
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Row(
        children: [
          ClipOval(
            child: SizedBox.square(
              dimension: 56,
              child: file == null
                  ? const DecoratedBox(
                      decoration: BoxDecoration(color: AppColors.lightBlue),
                      child: Icon(Iconsax.user, color: AppColors.primaryBlue),
                    )
                  : Image.file(File(file!.path), fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Profile Photo', style: AppTypography.subtitle),
                Text(
                  'Required for your Kurchu account.',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
          KButton(
            label: file == null ? 'Add' : 'Change',
            icon: Iconsax.image,
            type: KButtonType.ghost,
            isFullWidth: false,
            onTap: onPick,
          ),
        ],
      ),
    );
  }
}

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider).state;

    return Scaffold(
      backgroundColor: AppColors.lightGray,
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Image.asset(
                        'assets/appicon.png',
                        width: 96,
                        height: 96,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      'Reset Password',
                      textAlign: TextAlign.center,
                      style: AppTypography.display.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Enter your account email and Kurchu will send a password reset link.',
                      textAlign: TextAlign.center,
                      style: AppTypography.body.copyWith(color: AppColors.mediumGray),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.darkNavy.withOpacity(0.04),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          KTextField(
                            label: 'Email',
                            hint: 'name@company.com',
                            controller: _emailController,
                            validator: Validators.email,
                            leadingIcon: Iconsax.sms,
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          KButton(
                            label: 'Send Reset Link',
                            isLoading: authState.isBusy,
                            onTap: () async {
                              if (!(_formKey.currentState?.validate() ?? false)) return;
                              final success = await ref
                                  .read(authControllerProvider)
                                  .resetPassword(_emailController.text);
                              if (!context.mounted) return;
                              _showMessage(
                                context,
                                ref.read(authControllerProvider).state.message,
                              );
                              if (success) context.go('/login');
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "Remember your password? ",
                          style: AppTypography.body.copyWith(
                            color: AppColors.mediumGray,
                          ),
                        ),
                        GestureDetector(
                          onTap: authState.isBusy ? null : () => context.go('/login'),
                          child: Text(
                            'Log in',
                            style: AppTypography.body.copyWith(
                              color: AppColors.primaryBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SetNewPasswordScreen extends ConsumerStatefulWidget {
  const SetNewPasswordScreen({super.key});

  @override
  ConsumerState<SetNewPasswordScreen> createState() =>
      _SetNewPasswordScreenState();
}

class _SetNewPasswordScreenState extends ConsumerState<SetNewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider).state;
    final hasRecoverySession =
        authState.isAuthenticated && authState.isPasswordRecovery;

    return Scaffold(
      appBar: const KAppBar(title: 'Set New Password', showBack: false),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            KCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    hasRecoverySession
                        ? Iconsax.shield_tick
                        : Iconsax.info_circle,
                    color: hasRecoverySession
                        ? AppColors.successGreen
                        : AppColors.warningAmber,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      hasRecoverySession
                          ? 'Enter a new password for your Kurchu account.'
                          : 'This reset link is expired or was opened outside the app. Send a fresh reset link from the app.',
                      style: AppTypography.body.copyWith(
                        color: AppColors.mediumGray,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (hasRecoverySession) ...[
              KTextField(
                label: 'New Password',
                hint: 'Create a secure password',
                controller: _passwordController,
                validator: _validatePassword,
                leadingIcon: Iconsax.lock,
                obscureText: true,
              ),
              const SizedBox(height: AppSpacing.md),
              KTextField(
                label: 'Confirm Password',
                hint: 'Re-enter password',
                controller: _confirmController,
                validator: (value) {
                  final requiredMessage = Validators.required(
                    value,
                    label: 'Confirm password',
                  );
                  if (requiredMessage != null) return requiredMessage;
                  if (value != _passwordController.text) {
                    return 'Passwords do not match';
                  }
                  return null;
                },
                leadingIcon: Iconsax.lock_1,
                obscureText: true,
              ),
              const SizedBox(height: AppSpacing.xl),
              KButton(
                label: 'Update Password',
                icon: Iconsax.shield_tick,
                isLoading: authState.isBusy,
                onTap: () async {
                  if (!(_formKey.currentState?.validate() ?? false)) return;
                  final success = await ref
                      .read(authControllerProvider)
                      .completePasswordRecovery(_passwordController.text);
                  if (!context.mounted) return;
                  _showMessage(
                    context,
                    ref.read(authControllerProvider).state.message,
                  );
                  if (success) {
                    final user = ref.read(authControllerProvider).state.user;
                    context.go(user?.role.dashboardRoute ?? '/login');
                  }
                },
              ),
            ] else ...[
              const SizedBox(height: AppSpacing.md),
              KButton(
                label: 'Send New Reset Link',
                icon: Iconsax.sms,
                onTap: () => context.go('/forgot-password'),
              ),
              const SizedBox(height: AppSpacing.sm),
              KButton(
                label: 'Log In',
                type: KButtonType.ghost,
                onTap: () => context.go('/login'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String? _validatePassword(String? value) {
    final requiredMessage = Validators.required(value, label: 'Password');
    if (requiredMessage != null) return requiredMessage;
    if (value!.length < 6) return 'Password must be at least 6 characters';
    return null;
  }
}

class _RoleSelector extends StatelessWidget {
  const _RoleSelector({
    required this.title,
    required this.selectedRole,
    required this.roles,
    required this.onChanged,
  });

  final String title;
  final UserRole selectedRole;
  final List<UserRole> roles;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Iconsax.shield,
                size: 18,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(title, style: AppTypography.caption),
              const Spacer(),
              KBadge(label: selectedRole.label, type: KBadgeType.info),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final role in roles)
                _RoleChip(
                  role: role,
                  isSelected: role == selectedRole,
                  onTap: () => onChanged(role),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({
    required this.role,
    required this.isSelected,
    required this.onTap,
  });

  final UserRole role;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          decoration: BoxDecoration(
            color: isSelected ? AppColors.lightBlue : AppColors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isSelected ? AppColors.primaryBlue : AppColors.borderGray,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              role.label,
              style: AppTypography.caption.copyWith(
                color: isSelected
                    ? AppColors.primaryBlue
                    : AppColors.mediumGray,
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingCard extends StatelessWidget {
  const _OnboardingCard({
    required this.svgPath,
    required this.icon,
    required this.title,
    required this.text,
  });

  final String svgPath;
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
          height: 250,
          child: SvgPicture.asset(
            svgPath,
            fit: BoxFit.contain,
            placeholderBuilder: (context) {
              return Container(
                width: 120,
                height: 120,
                decoration: const BoxDecoration(
                  color: AppColors.lightBlue,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: AppColors.primaryBlue, size: 48),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTypography.display.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: AppTypography.body.copyWith(
              color: AppColors.mediumGray,
              fontSize: 16,
            ),
          ),
        ),
      ],
      ),
    );
  }
}

class _OnboardingData {
  const _OnboardingData({
    required this.svgPath,
    required this.icon,
    required this.title,
    required this.text,
  });

  final String svgPath;
  final IconData icon;
  final String title;
  final String text;
}

void _showMessage(BuildContext context, String? message) {
  if (message == null || message.isEmpty) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: AppTypography.body.copyWith(color: AppColors.white),
      ),
    ),
  );
}
