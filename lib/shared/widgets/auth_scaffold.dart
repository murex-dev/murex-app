import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import 'app_logo.dart';

/// How the auth header is painted. The gradient is what ships today; the other
/// two are the calm alternatives, kept so a choice can be seen rather than
/// argued about.
enum AuthHeaderTone {
  /// Brand gradient, the current default.
  gradient,

  /// One deep tone, no gradient.
  deep,

  /// Light surface, dark text, the mark in its own colours.
  light,
}

/// One surface for the whole auth family: splash, onboarding, login, signup,
/// forgot, verify, reset and complete profile.
///
/// The identity is the gradient at the top, the mark and the wordmark sit in
/// it, and the form lives on a white sheet with a soft top radius. Every auth
/// screen looks like the same app instead of a white page with a form on it.
class AuthShell extends StatefulWidget {
  const AuthShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.showBack = false,
    this.onBack,
    this.headerTrailing,
    this.footer,
    this.headerHeight = 160,
    this.headerTone = AuthHeaderTone.gradient,
    this.markInTile = true,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool showBack;
  final VoidCallback? onBack;
  final Widget? headerTrailing;
  final Widget? footer;
  final double headerHeight;
  final AuthHeaderTone headerTone;

  /// The white rounded tile behind the mark. It is optional because the tile
  /// can be what makes the mark read as a sticker instead of a logo.
  final bool markInTile;

  @override
  State<AuthShell> createState() => _AuthShellState();
}

class _AuthShellState extends State<AuthShell> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          AnimatedBuilder(
            animation: _scroll,
            builder: (context, _) {
              final t = _scroll.hasClients
                  ? (_scroll.offset / 90).clamp(0.0, 1.0)
                  : 0.0;
              return _header(context, t);
            },
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1B2130),
                    ),
                  ),
                  if (widget.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      widget.subtitle,
                      style: const TextStyle(
                          fontSize: 13, height: 1.4, color: Color(0xFF6E7891)),
                    ),
                  ],
                  const SizedBox(height: 22),
                  ...widget.children,
                  if (widget.footer != null) ...[
                    const SizedBox(height: 22),
                    widget.footer!,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, double t) {
    final height = lerpDouble(widget.headerHeight, 96, t)!;
    final tile = lerpDouble(44, 28, t)!;
    final tilePad = lerpDouble(10, 5, t)!;
    final tone = widget.headerTone;
    final onLight = tone == AuthHeaderTone.light;
    final foreground = onLight ? const Color(0xFF11162B) : Colors.white;

    final BoxDecoration decoration;
    switch (tone) {
      case AuthHeaderTone.gradient:
        decoration = const BoxDecoration(gradient: AppColors.brandGradient);
      case AuthHeaderTone.deep:
        decoration = const BoxDecoration(color: Color(0xFF101534));
      case AuthHeaderTone.light:
        decoration = const BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: Color(0xFFE9EDFB))),
        );
    }

    final mark = widget.markInTile
        ? Container(
            padding: EdgeInsets.all(tilePad),
            decoration: BoxDecoration(
              color: onLight
                  ? const Color(0xFFF2F5FF)
                  : Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(18),
            ),
            child: AppLogo(size: tile),
          )
        : AppLogo(size: lerpDouble(58, 34, t)!);

    return Container(
      height: height,
      width: double.infinity,
      decoration: decoration,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            PositionedDirectional(
              top: 6,
              start: 8,
              child: widget.showBack
                  ? IconButton(
                      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                      icon: Icon(Icons.arrow_forward_rounded, color: foreground),
                      onPressed: widget.onBack ??
                          () => Navigator.of(context).maybePop(),
                    )
                  : const SizedBox(width: 48),
            ),
            if (widget.headerTrailing != null)
              PositionedDirectional(
                  top: 6, end: 8, child: widget.headerTrailing!),
            Align(
              alignment: AlignmentDirectional.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  mark,
                  SizedBox(
                    height: lerpDouble(10, 0, t),
                  ),
                  Opacity(
                    opacity: (1 - t).clamp(0.0, 1.0),
                    child: Text(
                      AppConstants.appName,
                      style: TextStyle(
                        fontSize: lerpDouble(19, 15, t),
                        fontWeight: FontWeight.w800,
                        color: foreground,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The one field in the app's forms: same height, same radius, same filled
/// surface, one icon on the leading side, and an optional trailing control
/// (the password eye) that never fights the leading icon.
class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.obscure = false,
    this.onToggleObscure,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.validator,
    this.onSubmitted,
    this.maxLines = 1,
    this.readOnly = false,
    this.onTap,
    this.initialValue,
  });

  final TextEditingController? controller;
  final String label;
  final IconData icon;
  final bool obscure;
  final VoidCallback? onToggleObscure;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final String? Function(String?)? validator;
  final void Function(String)? onSubmitted;
  final int maxLines;
  final bool readOnly;
  final VoidCallback? onTap;
  final String? initialValue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        initialValue: controller == null ? initialValue : null,
        obscureText: obscure,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        autofillHints: autofillHints,
        validator: validator,
        onFieldSubmitted: onSubmitted,
        maxLines: maxLines,
        readOnly: readOnly,
        onTap: onTap,
        style: const TextStyle(
            fontSize: 14.5, fontWeight: FontWeight.w600, color: Color(0xFF1B2130)),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontSize: 13.5, color: Color(0xFF8A93A8)),
          floatingLabelBehavior: FloatingLabelBehavior.never,
          filled: true,
          fillColor: const Color(0xFFF4F6FB),
          prefixIcon: Icon(icon, size: 19, color: const Color(0xFF6E7891)),
          suffixIcon: onToggleObscure == null
              ? null
              : IconButton(
                  icon: Icon(
                    obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 19,
                    color: const Color(0xFF6E7891),
                  ),
                  onPressed: onToggleObscure,
                ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE8EBF3)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.brandViolet, width: 1.4),
          ),
        ),
      ),
    );
  }
}

/// The quiet secondary action under a form: a bordered pill the same height
/// as the primary one, so the two read as a pair.
class AuthSecondaryButton extends StatelessWidget {
  const AuthSecondaryButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.icon,
  });

  final VoidCallback? onPressed;
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Color(0xFFDDE1EC)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          foregroundColor: const Color(0xFF1B2130),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20),
              const SizedBox(width: 8),
            ],
            Text(label,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
