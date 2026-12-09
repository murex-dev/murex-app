import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/routing/app_router.dart';
import 'auth_provider.dart';
import 'widgets/password_updated_panel.dart';
import '../../shared/widgets/gradient_button.dart';
import '../../shared/widgets/auth_scaffold.dart';

/// Reset-password screen (spec §9): set a new password after following the
/// email recovery link.
///
/// The recovery email links to com.murex.app://auth-callback; supabase_flutter
/// turns that into a recovery session and [RouterNotifier] keeps the user on
/// this screen until the new password is saved. Without a session (opened
/// directly) updatePassword fails and the friendly error is shown.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _done = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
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
    await ref.read(authControllerProvider.notifier).updatePassword(
          _passwordController.text,
        );
    if (!mounted) return;
    final state = ref.read(authControllerProvider);
    if (state.hasError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t(state.error.toString()))),
      );
      return;
    }
    // the confirmation stays on the screen: a toast raised here would be
    // cleared the moment the route changed, so the person would land on the
    // login screen with no idea whether it worked
    setState(() => _done = true);
  }

  Future<void> _finish() async {
    // the recovery session is only for choosing a new password: sign out and
    // let the user log in with it, which also ends recovery mode
    await ref.read(authControllerProvider.notifier).signOut();
    if (!mounted) return;
    ref.read(routerNotifierProvider).endPasswordRecovery();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return AuthShell(
      title: l10n.t('resetPassword'),
      subtitle: l10n.t('resetPasswordDesc'),
      showBack: true,
      onBack: () => context.pop(),
      children: [
        if (_done) ...[
          const PasswordUpdatedPanel(),
          const SizedBox(height: 14),
          GradientButton(
            pill: true,
            onPressed: _finish,
            child: Text(l10n.t('login')),
          ),
        ] else
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthField(
                controller: _passwordController,
                label: l10n.t('newPassword'),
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
                child: Text(l10n.t('updatePassword')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
