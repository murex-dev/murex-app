import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/routing/app_router.dart';
import 'auth_provider.dart';
import '../../shared/widgets/auth_scaffold.dart';
import '../../shared/widgets/gradient_button.dart';

/// Email verification (spec §9): shown after sign-up.
///
/// Two ways in, because the link alone is not reliable on a phone: the link in
/// the email opens the app through the deep link, and the 6-digit code in the
/// same email can be typed here. The resend button waits a minute between
/// attempts, since Supabase rate-limits the endpoint and a second tap within
/// the window only produces an error the user cannot act on.
class EmailVerificationScreen extends ConsumerStatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  ConsumerState<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState
    extends ConsumerState<EmailVerificationScreen> {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  Timer? _ticker;
  int _waitSeconds = 0;
  bool _verifying = false;

  @override
  void dispose() {
    _ticker?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  String get _email {
    final signedIn = ref.read(authServiceProvider).currentUser?.email;
    return (signedIn ?? _emailController.text).trim();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _startWait() {
    _ticker?.cancel();
    setState(() => _waitSeconds = 60);
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _waitSeconds = _waitSeconds > 0 ? _waitSeconds - 1 : 0);
      if (_waitSeconds == 0) timer.cancel();
    });
  }

  Future<void> _resend() async {
    final l10n = AppLocalizations.of(context);
    if (_waitSeconds > 0) {
      _toast(l10n.t('resendWait'));
      return;
    }
    final email = _email;
    if (email.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _toast(l10n.t('emailInvalid'));
      return;
    }
    await ref.read(authControllerProvider.notifier).resendVerification(email);
    if (!mounted) return;
    final state = ref.read(authControllerProvider);
    // "no account with this email" would tell a stranger which addresses are
    // registered, so every answer is the same except a real network failure.
    final errorKey = state.hasError ? state.error.toString() : '';
    if (errorKey == 'errorNetwork') {
      _toast(l10n.t(errorKey));
      return;
    }
    _startWait();
    _toast(l10n.t('verificationSentNeutral'));
  }

  Future<void> _verify() async {
    final l10n = AppLocalizations.of(context);
    final code = _codeController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (code.length < 6) {
      _toast(l10n.t('codeInvalid'));
      return;
    }
    setState(() => _verifying = true);
    final service = ref.read(authServiceProvider);
    final ok = await ref
        .read(authControllerProvider.notifier)
        .verifyEmailCode(email: _email, code: code);
    if (!mounted) return;
    setState(() => _verifying = false);
    if (!ok) {
      _toast(l10n.t('codeInvalid'));
      return;
    }
    ref.read(routerNotifierProvider).refreshAuth();
    // the profile row is written by the database trigger at sign-up, so the
    // only question left is whether the person finished filling it in
    var complete = false;
    try {
      complete = await service.isProfileComplete();
    } catch (_) {
      complete = false;
    }
    if (!mounted) return;
    _toast(l10n.t('emailConfirmedNow'));
    context.go(complete ? '/home' : '/complete-profile');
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
    final isLoading = authState.isLoading || _verifying;
    final signedInEmail = ref.watch(authServiceProvider).currentUser?.email;

    return AuthShell(
      title: l10n.t('verifyEmail'),
      subtitle: l10n.t('checkYourEmail'),
      footer: Center(
        child: TextButton(
          onPressed: isLoading ? null : () => context.go('/login'),
          child: Text(l10n.login),
        ),
      ),
      children: [
        if (signedInEmail != null)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Color(0xFFE3E7F2)),
              ),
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
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
          ),
        const SizedBox(height: 18),
        Text(
          l10n.t('codeEntryTitle'),
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        AuthField(
          controller: _codeController,
          label: l10n.t('codeField'),
          icon: Icons.pin_outlined,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          onSubmitted: (_) => isLoading ? null : _verify(),
        ),
        const SizedBox(height: 18),
        GradientButton(
          pill: true,
          busy: isLoading,
          onPressed: isLoading ? null : _verify,
          child: Text(l10n.t('verifyCodeButton')),
        ),
        const SizedBox(height: 12),
        AuthSecondaryButton(
          onPressed: isLoading ? null : _resend,
          label: _waitSeconds > 0
              ? '${l10n.t('resendEmail')} ($_waitSeconds)'
              : l10n.t('resendEmail'),
          icon: Icons.refresh_rounded,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: isLoading ? null : _continue,
          child: Text(l10n.continueLabel),
        ),
      ],
    );
  }
}
