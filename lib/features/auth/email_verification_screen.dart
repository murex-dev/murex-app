import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import 'auth_provider.dart';
import '../../shared/widgets/auth_scaffold.dart';
import '../../shared/widgets/gradient_button.dart';

/// Email-verification screen (spec §9): shown after sign-up. The user
/// confirms via the link in their inbox, can resend the email, then
/// continues to complete their profile (or back to login if signed out).
class EmailVerificationScreen extends ConsumerStatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  ConsumerState<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState
    extends ConsumerState<EmailVerificationScreen> {
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _resend() async {
    final l10n = AppLocalizations.of(context);
    final signedInEmail = ref.read(authServiceProvider).currentUser?.email;
    final email = (signedInEmail ?? _emailController.text).trim();
    if (email.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t('emailInvalid'))),
      );
      return;
    }
    await ref.read(authControllerProvider.notifier).resendVerification(email);
    if (!mounted) return;
    final state = ref.read(authControllerProvider);
    // "no account with this email" would tell a stranger which addresses are
    // registered, so every answer is the same except a real network failure.
    final errorKey = state.hasError ? state.error.toString() : '';
    if (errorKey == 'errorNetwork') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.t(errorKey))),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.t('verificationSentNeutral'))),
    );
  }

  void _continue() {
    final isSignedIn = ref.read(authServiceProvider).currentUser != null;
    if (isSignedIn) {
      context.go('/complete-profile');
    } else {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;
    final signedInEmail = ref.watch(authServiceProvider).currentUser?.email;

    return AuthShell(
      title: l10n.t('verifyEmail'),
      subtitle: l10n.t('checkYourEmail'),
      children: [
        if (signedInEmail != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Icon(Icons.mark_email_read_outlined,
                    color: theme.colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    signedInEmail,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          )
        else
          AuthField(
            controller: _emailController,
            label: l10n.email,
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
          ),
        const SizedBox(height: 18),
        GradientButton(
              pill: true,
          onPressed: isLoading ? null : _continue,
          child: Text(l10n.continueLabel),
        ),
        const SizedBox(height: 12),
        AuthSecondaryButton(
          onPressed: isLoading ? null : _resend,
          label: l10n.t('resendEmail'),
          icon: Icons.refresh_rounded,
        ),
      ],
      footer: Center(
        child: TextButton(
          onPressed: isLoading ? null : () => context.go('/login'),
          child: Text(l10n.login),
        ),
      ),
    );
  }
}
