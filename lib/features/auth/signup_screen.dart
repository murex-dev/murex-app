import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import 'auth_provider.dart';
import '../../shared/widgets/auth_scaffold.dart';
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
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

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
    final l10n = AppLocalizations.of(context);
    await ref.read(authControllerProvider.notifier).signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          // the database only stores lowercase usernames, so the app does not
          // let a capital letter become a surprise failure at submit
          username: _usernameController.text.trim().toLowerCase(),
          displayName: _displayNameController.text.trim(),
        );
    if (!mounted) return;
    final state = ref.read(authControllerProvider);
    if (state.hasError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t(state.error.toString()))),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.t('accountCreated'))),
    );
    if (mounted) context.go('/verify-email');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return AuthShell(
      title: l10n.t('createAccount'),
      subtitle: l10n.t('signupSubtitle'),
      showBack: true,
      onBack: () => context.pop(),
      footer: Center(
        child: TextButton(
          onPressed: isLoading ? null : () => context.push('/login'),
          child: Text(l10n.t('alreadyHaveAccount')),
        ),
      ),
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
