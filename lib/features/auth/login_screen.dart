import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/routing/app_router.dart';
import '../../core/localization/app_localizations.dart';
import '../../shared/providers/locale_provider.dart';
import '../../shared/widgets/auth_scaffold.dart';
import 'auth_provider.dart';
import '../../shared/widgets/gradient_button.dart';

/// Login screen (spec §9): email + password, plus optional Google sign-in.
/// Shows the approved mark (AppLogo) and a language switch, because the user
/// must be able to read this screen before they have an account.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    this.headerTone = AuthHeaderTone.gradient,
    this.markInTile = false,
  });

  /// Presentation of the header, so the same screen can be seen with the
  /// alternative treatments before one is chosen.
  final AuthHeaderTone headerTone;
  final bool markInTile;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final l10n = AppLocalizations.of(context);
    final email = value?.trim() ?? '';
    if (email.isEmpty) return l10n.t('emailRequired');
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return l10n.t('emailInvalid');
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final l10n = AppLocalizations.of(context);
    if ((value ?? '').isEmpty) return l10n.t('passwordRequired');
    return null;
  }

  void _showError(String key) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.t(key))),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await ref.read(authControllerProvider.notifier).signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
    if (!mounted) return;
    final state = ref.read(authControllerProvider);
    if (state.hasError) {
      _showError(state.error.toString());
      return;
    }
    ref.read(routerNotifierProvider).refreshAuth();
    if (mounted) context.go('/home');
  }

  Future<void> _signInWithGoogle() async {
    await ref.read(authControllerProvider.notifier).signInWithGoogle();
    if (!mounted) return;
    final state = ref.read(authControllerProvider);
    if (state.hasError) {
      _showError(state.error.toString());
      return;
    }
    // Google signs in inside the browser and comes back through the deep
    // link; the router moves to /home on the auth event. Navigating here
    // would show /home before the sign-in has actually finished.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context).t('googleContinueInBrowser'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return AuthShell(
      headerTone: widget.headerTone,
      markInTile: widget.markInTile,
      title: l10n.t('welcomeBack'),
      subtitle: l10n.t('loginToContinue'),
      headerTrailing: TextButton(
        onPressed: () {
          ref.read(localeProvider.notifier).setLocale(
                Locale(isArabic ? 'en' : 'ar'),
              );
        },
        child: Text(
          isArabic ? 'English' : 'العربية',
          style: TextStyle(
            color: widget.headerTone == AuthHeaderTone.light
                ? const Color(0xFF11162B)
                : Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      footer: Center(
        child: TextButton(
          onPressed: isLoading ? null : () => context.push('/signup'),
          child: Text(l10n.t('dontHaveAccount')),
        ),
      ),
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthField(
                controller: _emailController,
                label: l10n.email,
                icon: Icons.alternate_email_rounded,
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
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _submit(),
                validator: _validatePassword,
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed:
                      isLoading ? null : () => context.push('/forgot-password'),
                  child: Text(l10n.t('forgotPassword')),
                ),
              ),
              const SizedBox(height: 2),
              GradientButton(
              pill: true,
                onPressed: isLoading ? null : _submit,
                busy: isLoading,
                child: Text(l10n.login),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Expanded(child: Divider(color: Color(0xFFE8EBF3))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      l10n.t('orContinueWith'),
                      style: const TextStyle(
                          fontSize: 11.5, color: Color(0xFF8A93A8)),
                    ),
                  ),
                  const Expanded(child: Divider(color: Color(0xFFE8EBF3))),
                ],
              ),
              const SizedBox(height: 14),
              AuthSecondaryButton(
                onPressed: isLoading ? null : _signInWithGoogle,
                label: l10n.t('googleSignIn'),
                icon: Icons.g_mobiledata,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
