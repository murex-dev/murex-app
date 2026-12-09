import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import 'auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/auth_scaffold.dart';
import '../../shared/widgets/language_switch.dart';
import 'location_fields.dart';
import 'places.dart';
import 'specialties.dart';
import 'specialty_field.dart';
import '../../shared/widgets/gradient_button.dart';

/// Sign-up screen (spec §9): username, display name, email, password,
/// confirm password. On success the user is sent to email verification.
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  static final _usernamePattern = RegExp(r'^[a-zA-Z0-9_]{3,30}$');
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  String _accountType = 'skill';
  String? _country;
  String? _city;
  String? _specialty;
  String? _specialtyOther;
  String? _workKind;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _countryLocked = false;
  bool _detectingCountry = true;

  @override
  void initState() {
    super.initState();
    _detectCountry();
  }

  /// The server decides the country; this call only fetches it so the field
  /// can show the locked value instead of an empty picker. A null answer means
  /// detection is unavailable, and the picker stays usable rather than
  /// blocking sign-up.
  Future<void> _detectCountry() async {
    String? code;
    try {
      code = await ref.read(authServiceProvider).detectCountry();
    } catch (_) {
      code = null;
    }
    if (!mounted) return;
    final place = placeByCode(code);
    setState(() {
      _detectingCountry = false;
      if (place != null) {
        _country = place.name;
        _countryLocked = true;
      }
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _displayNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateUsername(String? value) {
    final l10n = AppLocalizations.of(context);
    final username = value?.trim() ?? '';
    if (username.isEmpty) return l10n.t('usernameRequired');
    if (!_usernamePattern.hasMatch(username)) {
      return l10n.t('usernameInvalid');
    }
    return null;
  }

  String? _validateDisplayName(String? value) {
    final l10n = AppLocalizations.of(context);
    if ((value?.trim() ?? '').isEmpty) {
      return l10n.t('displayNameRequired');
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final l10n = AppLocalizations.of(context);
    final email = value?.trim() ?? '';
    if (email.isEmpty) return l10n.t('emailRequired');
    if (!_emailPattern.hasMatch(email)) return l10n.t('emailInvalid');
    return null;
  }

  String? _validatePassword(String? value) {
    final l10n = AppLocalizations.of(context);
    if ((value ?? '').isEmpty) return l10n.t('passwordRequired');
    if (value!.length < 8) return l10n.t('passwordTooShort');
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    final l10n = AppLocalizations.of(context);
    if ((value ?? '').isEmpty) return l10n.t('passwordRequired');
    if (value != _passwordController.text) {
      return l10n.t('passwordsDoNotMatch');
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final specialtyMissing = _accountType == 'skill' &&
        (_specialty == null ||
            (_specialty == kOtherSpecialty &&
                validateSpecialtyOther(_specialtyOther) != null));
    if (specialtyMissing || _accountType == 'business' && _workKind == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).t('chooseRoleFirst')),
        ),
      );
      return;
    }
    final l10n = AppLocalizations.of(context);
    final needsVerification =
        await ref.read(authControllerProvider.notifier).signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          // the database only stores lowercase usernames, so the app does not
          // let a capital letter become a surprise failure at submit
          username: _usernameController.text.trim().toLowerCase(),
          displayName: _displayNameController.text.trim(),
          // the profile row is created by the database trigger before there is
          // a session, so the branch picked here has to travel in the metadata
          accountType: _accountType,
          specialty: _accountType == 'skill' ? _specialty : null,
          specialtyOther: _accountType == 'skill' ? _specialtyOther : null,
          businessKind: _accountType == 'business' ? _workKind : null,
          country: _country,
          city: _city,
        );
    if (!mounted) return;
    final state = ref.read(authControllerProvider);
    if (state.hasError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t(state.error.toString()))),
      );
      return;
    }
    // the account exists and the next screen is the proof of it: a toast
    // raised here would be cleared by the route change
    // confirmation off in the project: there is a session already, so the
    // only thing left is the profile
    if (mounted) {
      context.go(needsVerification ? '/verify-email' : '/complete-profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return AuthShell(
      headerHeight: 118,
      // always reachable, even before the form scrolls
      headerTrailing: const LanguageSwitch(onDark: true),
      footer: Center(
        child: TextButton(
          onPressed: isLoading ? null : () => context.push('/login'),
          child: Text(l10n.t('alreadyHaveAccount')),
        ),
      ),
      title: l10n.t('createAccount'),
      subtitle: l10n.t('signupSubtitle'),
      showBack: true,
      onBack: () => context.pop(),
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthField(
                controller: _usernameController,
                label: l10n.username,
                icon: Icons.alternate_email_rounded,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                validator: _validateUsername,
              ),
              AuthField(
                controller: _displayNameController,
                label: l10n.displayName,
                icon: Icons.person_outline_rounded,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                validator: _validateDisplayName,
              ),
              _AccountTypePicker(
                type: _accountType,
                specialty: _specialty,
                specialtyOther: _specialtyOther,
                workKind: _workKind,
                onType: (value) => setState(() {
                  _accountType = value;
                  _specialty = null;
                  _specialtyOther = null;
                  _workKind = null;
                }),
                onSpecialty: (slug, other) => setState(() {
                  _specialty = slug;
                  _specialtyOther = other;
                }),
                onWorkKind: (value) => setState(() => _workKind = value),
              ),
              LocationFields(
                country: _country,
                area: _city,
                countryLocked: _countryLocked,
                detecting: _detectingCountry,
                onCountry: (value) => setState(() => _country = value),
                onArea: (value) => setState(() => _city = value),
              ),
              const SizedBox(height: 12),
              AuthField(
                controller: _emailController,
                label: l10n.email,
                icon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: _validateEmail,
              ),
              AuthField(
                controller: _passwordController,
                label: l10n.password,
                icon: Icons.lock_outline_rounded,
                obscure: _obscurePassword,
                onToggleObscure: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                validator: _validatePassword,
              ),
              AuthField(
                controller: _confirmPasswordController,
                label: l10n.confirmPassword,
                icon: Icons.lock_outline_rounded,
                obscure: _obscureConfirmPassword,
                onToggleObscure: () => setState(
                    () => _obscureConfirmPassword = !_obscureConfirmPassword),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                validator: _validateConfirmPassword,
              ),
              const SizedBox(height: 6),
              GradientButton(
                pill: true,
                onPressed: isLoading ? null : _submit,
                busy: isLoading,
                child: Text(l10n.t('signUp')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The distinction the whole network hangs on, asked once and plainly: a
/// business owner needs work done, a skill owner does it. One tap each, and
/// the second row only asks the question that branch needs.
class _AccountTypePicker extends StatelessWidget {
  const _AccountTypePicker({
    required this.type,
    required this.specialty,
    required this.specialtyOther,
    required this.workKind,
    required this.onType,
    required this.onSpecialty,
    required this.onWorkKind,
  });

  final String type;
  final String? specialty;
  final String? specialtyOther;
  final String? workKind;
  final ValueChanged<String> onType;
  final void Function(String slug, String? other) onSpecialty;
  final ValueChanged<String> onWorkKind;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isSkill = type == 'skill';
    const workKinds = [
      ('company', 'workCompany'),
      ('project', 'workProject'),
      ('hiring', 'workHiring'),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.t('accountTypeLabel'),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF5B6478),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _TypeCard(
                  icon: Icons.work_outline_rounded,
                  title: l10n.t('businessOwnerTitle'),
                  hint: l10n.t('businessOwnerHint'),
                  selected: !isSkill,
                  onTap: () => onType('business'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TypeCard(
                  icon: Icons.bolt_rounded,
                  title: l10n.t('skillOwnerTitle'),
                  hint: l10n.t('skillOwnerHint'),
                  selected: isSkill,
                  onTap: () => onType('skill'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isSkill)
            SpecialtyField(
              slug: specialty,
              other: specialtyOther,
              onChanged: onSpecialty,
            )
          else ...[
            Row(
              children: [
                Text(
                  l10n.t('workKindLabel'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF5B6478),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.t('requiredHint'),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightAccent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in workKinds)
                  _ChoicePill(
                    label: l10n.t(option.$2),
                    selected: workKind == option.$1,
                    onTap: () => onWorkKind(option.$1),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.icon,
    required this.title,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.lightAccent.withValues(alpha: 0.08)
                : const Color(0xFFF4F6FB),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.lightAccent : const Color(0xFFE8EBF3),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon,
                      size: 18,
                      color: selected
                          ? AppColors.lightAccent
                          : const Color(0xFF6E7891)),
                  const Spacer(),
                  if (selected)
                    const Icon(Icons.check_circle_rounded,
                        size: 16, color: AppColors.lightAccent),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1B2130),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                hint,
                style: const TextStyle(
                    fontSize: 10.5, height: 1.35, color: Color(0xFF6E7891)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.lightAccent : Colors.white,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected ? AppColors.lightAccent : const Color(0xFFDDE1EC),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : const Color(0xFF3D465C),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
