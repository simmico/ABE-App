import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/services/firebase_backend_service.dart';
import '../../../../core/uac/uac_permission_matrix.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../../../legal/presentation/screens/legal_document_screen.dart';

/// Welcome, Sign In, and Registration screen for Aqeelah's Beauty Empire (ABE).
///
/// Built to the Warm Luxury ("Dusty Rose & Alabaster Studio") specification
/// using UK/South African English and zero em-dashes.
class WelcomeAuthScreen extends StatefulWidget {
  const WelcomeAuthScreen({
    super.key,
    required this.onAuthenticated,
    this.onBrowseFeedDirectly,
    this.submitAuthOverride,
    this.enableAppleSso,
    this.googleSignInOverride,
    this.appleSignInOverride,
  });

  final void Function({
    required String fullName,
    required String email,
    required bool isNewRegistration,
    required AbeUacGroupId selectedRole,
  }) onAuthenticated;

  final VoidCallback? onBrowseFeedDirectly;
  final Future<FirebaseAuthResult> Function({
    required bool isRegisterMode,
    required String fullName,
    required String email,
    required String password,
    required String roleCode,
  })? submitAuthOverride;
  final bool? enableAppleSso;
  final Future<FirebaseAuthResult> Function({required String roleCode})?
      googleSignInOverride;
  final Future<FirebaseAuthResult> Function({required String roleCode})?
      appleSignInOverride;

  @override
  State<WelcomeAuthScreen> createState() => _WelcomeAuthScreenState();
}

class _WelcomeAuthScreenState extends State<WelcomeAuthScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  bool _isRegisterMode = true;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  AbeUacGroupId _selectedRole = AbeUacGroupId.client;
  String? _statusMessage;

  bool get _isAppleSsoEnabled =>
      widget.enableAppleSso ??
      const bool.fromEnvironment('ENABLE_APPLE_SSO', defaultValue: false);

  static String _sanitiseAuthError(String? raw, {required String fallback}) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    var clean = raw
        .replaceFirst(
          RegExp(r'^(FirebaseAuthException|Exception|StateError|Error):\s*'),
          '',
        )
        .replaceAll(RegExp(r'\[[^\]]+\]\s*'), '')
        .replaceAll(RegExp(r'\s*\([a-z0-9_-]+\)'), '')
        .trim();
    if (clean.isEmpty ||
        clean.toLowerCase().contains('firebase') ||
        clean.toLowerCase().contains('stacktrace')) {
      return fallback;
    }
    return clean;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (_isSubmitting) return;
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    final cleanName = _isRegisterMode
        ? InputSanitiser.sanitiseText(_nameController.text, maxLength: 100)
        : 'Glossit Member';
    final cleanEmail =
        InputSanitiser.sanitiseText(_emailController.text, maxLength: 140);
    final password = _passwordController.text;

    setState(() {
      _isSubmitting = true;
      _statusMessage = null;
    });

    final FirebaseAuthResult result;
    if (widget.submitAuthOverride != null) {
      result = await widget.submitAuthOverride!(
        isRegisterMode: _isRegisterMode,
        fullName: cleanName.isEmpty ? 'Glossit Member' : cleanName,
        email: cleanEmail,
        password: password,
        roleCode: _selectedRole.code,
      );
    } else {
      result = _isRegisterMode
          ? await FirebaseBackendService.instance.registerWithEmail(
              fullName: cleanName.isEmpty ? 'Glossit Member' : cleanName,
              email: cleanEmail,
              password: password,
              roleCode: _selectedRole.code,
            )
          : await FirebaseBackendService.instance.signInWithEmail(
              email: cleanEmail,
              password: password,
            );
    }

    if (!mounted) return;
    if (!result.success) {
      setState(() {
        _isSubmitting = false;
        _statusMessage = _sanitiseAuthError(
          result.errorMessage,
          fallback:
              'We could not sign you in right now. Please check your details and try again.',
        );
      });
      return;
    }

    setState(() {
      _isSubmitting = false;
      _statusMessage = null;
    });

    widget.onAuthenticated(
      fullName: result.displayName?.isNotEmpty == true
          ? result.displayName!
          : (cleanName.isEmpty ? 'Glossit Member' : cleanName),
      email: result.email ?? cleanEmail,
      isNewRegistration: _isRegisterMode,
      selectedRole: _selectedRole,
    );
  }

  Future<void> _submitSso({required bool isApple}) async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _statusMessage = null;
    });

    final FirebaseAuthResult result;
    try {
      if (isApple) {
        result = widget.appleSignInOverride != null
            ? await widget.appleSignInOverride!(roleCode: _selectedRole.code)
            : await FirebaseBackendService.instance.signInWithApple(
                roleCode: _selectedRole.code,
                enabled: _isAppleSsoEnabled,
              );
      } else {
        result = widget.googleSignInOverride != null
            ? await widget.googleSignInOverride!(roleCode: _selectedRole.code)
            : await FirebaseBackendService.instance.signInWithGoogle(
                roleCode: _selectedRole.code,
              );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _statusMessage = _sanitiseAuthError(
          e.toString(),
          fallback:
              'We could not complete sign-in right now. Please try again.',
        );
      });
      return;
    }

    if (!mounted) return;
    if (!result.success) {
      setState(() {
        _isSubmitting = false;
        _statusMessage = _sanitiseAuthError(
          result.errorMessage,
          fallback:
              'We could not complete sign-in right now. Please try again.',
        );
      });
      return;
    }

    setState(() {
      _isSubmitting = false;
      _statusMessage = null;
    });

    final cleanName = result.displayName?.trim();
    final resolvedName = (cleanName != null && cleanName.isNotEmpty)
        ? cleanName
        : 'Glossit Member';

    widget.onAuthenticated(
      fullName: resolvedName,
      email: (result.email ?? '').trim(),
      isNewRegistration: result.isNewUser,
      selectedRole: _selectedRole,
    );
  }

  Future<void> _showForgotPasswordDialog() async {
    if (_isSubmitting) return;
    final resetController = TextEditingController(
      text: _emailController.text.trim(),
    );
    String? dialogError;

    final sentEmail = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: BrandConfig.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
              ),
              title: const Text('Reset Your Password'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Enter the email address linked to your account and we will send you a password reset link.',
                    style: TextStyle(fontSize: 13, color: BrandConfig.textMuted),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    key: const Key('forgot_password_email_field'),
                    controller: resetController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email Address',
                      hintText: 'you@example.co.za',
                      errorText: dialogError,
                    ),
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  key: const Key('forgot_password_submit_button'),
                  onPressed: () {
                    final clean = InputSanitiser.sanitiseText(
                      resetController.text,
                      maxLength: 140,
                    );
                    if (!_emailRegex.hasMatch(clean)) {
                      setDialogState(() {
                        dialogError = 'Please enter a valid email address.';
                      });
                      return;
                    }
                    Navigator.of(dialogContext).pop(clean);
                  },
                  child: const Text('Send Reset Link'),
                ),
              ],
            );
          },
        );
      },
    );

    resetController.dispose();

    if (sentEmail != null && mounted) {
      final err =
          await FirebaseBackendService.instance.sendPasswordResetEmail(sentEmail);
      if (!mounted) return;
      final cleanErr = err == null
          ? null
          : _sanitiseAuthError(
              err,
              fallback: 'Could not send the password reset email right now.',
            );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            cleanErr ??
                'If an account exists for $sentEmail, we have sent a password reset link.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildBrandHeader(textTheme),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: BrandConfig.surfaceCard,
                      borderRadius:
                          BorderRadius.circular(BrandConfig.largeCardRadius),
                      border: Border.all(color: BrandConfig.borderWarm),
                      boxShadow: BrandConfig.softCardShadow,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _buildModeSwitcher(),
                          const SizedBox(height: 24),
                          if (_isRegisterMode) ...<Widget>[
                            _buildRolePicker(textTheme),
                            const SizedBox(height: 18),
                            TextFormField(
                              key: const Key('auth_full_name_field'),
                              controller: _nameController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Full Name',
                                hintText: 'e.g. Zanele Ndlovu',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (value) {
                                final clean = InputSanitiser.sanitiseText(
                                  value ?? '',
                                  maxLength: 100,
                                );
                                if (clean.length < 2) {
                                  return 'Please enter your full name.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            key: const Key('auth_email_field'),
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Email Address',
                              hintText: 'you@example.co.za',
                              prefixIcon: Icon(Icons.mail_outline),
                            ),
                            validator: (value) {
                              final clean = InputSanitiser.sanitiseText(
                                value ?? '',
                                maxLength: 140,
                              );
                              if (!_emailRegex.hasMatch(clean)) {
                                return 'Please enter a valid email address.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            key: const Key('auth_password_field'),
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submitForm(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              hintText: 'Minimum 8 characters',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                key: const Key('auth_toggle_password_visibility'),
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: BrandConfig.textMuted,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if ((value ?? '').trim().length < 8) {
                                return 'Password must be at least 8 characters.';
                              }
                              return null;
                            },
                          ),
                          if (!_isRegisterMode) ...<Widget>[
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                key: const Key('auth_forgot_password_button'),
                                onPressed: _isSubmitting
                                    ? null
                                    : _showForgotPasswordDialog,
                                child: const Text('Forgot password?'),
                              ),
                            ),
                          ],
                          if (_statusMessage != null) ...<Widget>[
                            const SizedBox(height: 12),
                            Text(
                              _statusMessage!,
                              key: const Key('auth_status_message'),
                              style: textTheme.bodyMedium?.copyWith(
                                color: BrandConfig.errorTerracotta,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),
                          ElevatedButton(
                            key: const Key('auth_submit_button'),
                            onPressed: _isSubmitting ? null : _submitForm,
                            child: _isSubmitting
                                ? const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: Colors.white,
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Text('Please wait...'),
                                    ],
                                  )
                                : Text(
                                    _isRegisterMode ? 'Continue Setup' : 'Sign In',
                                  ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: <Widget>[
                              const Expanded(
                                child: Divider(
                                  color: BrandConfig.borderWarm,
                                  thickness: 1,
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  'or continue with',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: BrandConfig.textMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Expanded(
                                child: Divider(
                                  color: BrandConfig.borderWarm,
                                  thickness: 1,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            key: const Key('auth_google_sso_button'),
                            onPressed: _isSubmitting
                                ? null
                                : () => _submitSso(isApple: false),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: BrandConfig.surfaceCard,
                              foregroundColor: BrandConfig.espresso,
                              side: const BorderSide(
                                color: BrandConfig.borderWarm,
                                width: 1.2,
                              ),
                              minimumSize: const Size(double.infinity, 50),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  BrandConfig.inputRadius,
                                ),
                              ),
                            ),
                            icon: Container(
                              width: 22,
                              height: 22,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: BrandConfig.blushSoft,
                                borderRadius: BorderRadius.circular(
                                  BrandConfig.pillRadius,
                                ),
                                border: Border.all(
                                  color: BrandConfig.borderWarm,
                                ),
                              ),
                              child: const Text(
                                'G',
                                style: TextStyle(
                                  fontFamily: BrandConfig.bodyFontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: BrandConfig.espresso,
                                ),
                              ),
                            ),
                            label: const Text('Continue with Google'),
                          ),
                          if (_isAppleSsoEnabled) ...<Widget>[
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              key: const Key('auth_apple_sso_button'),
                              onPressed: _isSubmitting
                                  ? null
                                  : () => _submitSso(isApple: true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: BrandConfig.espresso,
                                foregroundColor: BrandConfig.surfaceCard,
                                disabledBackgroundColor: BrandConfig.borderWarm,
                                disabledForegroundColor: BrandConfig.textMuted,
                                elevation: 0,
                                minimumSize: const Size(double.infinity, 50),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    BrandConfig.inputRadius,
                                  ),
                                ),
                              ),
                              icon: const Icon(Icons.apple, size: 20),
                              label: const Text('Continue with Apple'),
                            ),
                          ],
                          if (widget.onBrowseFeedDirectly != null) ...<Widget>[
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              key: const Key('auth_browse_feed_button'),
                              onPressed: _isSubmitting
                                  ? null
                                  : widget.onBrowseFeedDirectly,
                              icon: const Icon(
                                Icons.auto_awesome_outlined,
                                size: 18,
                              ),
                              label: const Text(
                                'Browse Nail Portfolios (CPT & JHB)',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildSafetyAssuranceBanner(textTheme),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: <Widget>[
                      TextButton(
                        key: const Key('auth_privacy_policy_link'),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const LegalDocumentScreen(
                                documentType: LegalDocumentType.privacyPolicy,
                              ),
                            ),
                          );
                        },
                        child: const Text('Privacy Policy (POPIA)'),
                      ),
                      Text(
                        '•',
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.textMuted,
                        ),
                      ),
                      TextButton(
                        key: const Key('auth_terms_of_service_link'),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const LegalDocumentScreen(
                                documentType: LegalDocumentType.termsOfService,
                              ),
                            ),
                          );
                        },
                        child: const Text('Terms of Service'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRolePicker(TextTheme textTheme) {
    const roles = <(AbeUacGroupId, String, IconData)>[
      (
        AbeUacGroupId.client,
        'I want to get my nails done',
        Icons.spa_outlined,
      ),
      (
        AbeUacGroupId.tech,
        "I'm a nail tech",
        Icons.brush_outlined,
      ),
      (
        AbeUacGroupId.salonPartner,
        'I own a nail bar or salon',
        Icons.storefront_outlined,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Who are you signing up as?',
          style: textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        ...roles.map((entry) {
          final roleId = entry.$1;
          final label = entry.$2;
          final icon = entry.$3;
          final selected = _selectedRole == roleId;

          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              button: true,
              selected: selected,
              child: InkWell(
                key: Key('auth_role_${roleId.name}'),
                onTap: _isSubmitting
                    ? null
                    : () => setState(() => _selectedRole = roleId),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? BrandConfig.blushSoft
                        : BrandConfig.bgCream,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected
                          ? BrandConfig.rosePrimary
                          : BrandConfig.borderWarm,
                      width: selected ? 1.6 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        icon,
                        size: 18,
                        color: selected
                            ? BrandConfig.roseDark
                            : BrandConfig.espresso,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontFamily: BrandConfig.bodyFontFamily,
                            fontSize: 13,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: BrandConfig.espresso,
                          ),
                        ),
                      ),
                      Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        size: 18,
                        color: selected
                            ? BrandConfig.roseDark
                            : BrandConfig.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBrandHeader(TextTheme textTheme) {
    return Column(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: BrandConfig.blushSoft,
            borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
            border: Border.all(color: BrandConfig.borderWarm),
          ),
          child: const Text(
            'CAPE TOWN (CPT) • JOHANNESBURG (JHB)',
            style: TextStyle(
              fontFamily: BrandConfig.bodyFontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: BrandConfig.roseDark,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          BrandConfig.appName,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: BrandConfig.signatureFontFamily,
            fontSize: 58,
            fontWeight: FontWeight.w400,
            height: 1.05,
            color: BrandConfig.espresso,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          BrandConfig.tagline,
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget _buildModeSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: BrandConfig.bgCream,
        borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _ModeTabButton(
              key: const Key('auth_tab_register'),
              label: 'Create Account',
              isSelected: _isRegisterMode,
              onTap: _isSubmitting
                  ? null
                  : () => setState(() {
                        _isRegisterMode = true;
                        _statusMessage = null;
                      }),
            ),
          ),
          Expanded(
            child: _ModeTabButton(
              key: const Key('auth_tab_sign_in'),
              label: 'Sign In',
              isSelected: !_isRegisterMode,
              onTap: _isSubmitting
                  ? null
                  : () => setState(() {
                        _isRegisterMode = false;
                        _statusMessage = null;
                      }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSafetyAssuranceBanner(TextTheme textTheme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.blushSoft,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.verified_user_outlined,
            color: BrandConfig.sageSuccess,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              BrandConfig.venueSafetyStatement,
              style: textTheme.bodyMedium?.copyWith(
                color: BrandConfig.espresso,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? BrandConfig.surfaceCard : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: BrandConfig.bodyFontFamily,
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? BrandConfig.espresso : BrandConfig.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
