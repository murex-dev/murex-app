import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import 'auth_provider.dart';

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

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Icon(
                Icons.mark_email_read_outlined,
                size: 72,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 24),
              Text(
                l10n.t('emailVerification'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.t('checkYourEmail'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              if (signedInEmail != null)
                Text(
                  signedInEmail,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                )
              else
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.email],
                  decoration: InputDecoration(
                    labelText: l10n.email,
                    prefixIcon: const Icon(Icons.email_outlined),
                    border: const OutlineInputBorder(),
                  ),
                ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: isLoading ? null : _continue,
                child: Text(l10n.continueLabel),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: isLoading ? null : _resend,
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.t('resendEmail')),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: isLoading ? null : () => context.go('/login'),
                  child: Text(l10n.login),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
