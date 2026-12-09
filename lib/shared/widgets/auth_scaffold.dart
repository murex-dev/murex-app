import 'package:flutter/material.dart';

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
    this.markInTile = false,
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
    // the header holds the mark and two lines of type: when the phone enlarges
    // text it has to grow with it, or the subtitle is the first thing cut off
    final scale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
    final headerHeight =
        (widget.headerHeight < 200 ? 200.0 : widget.headerHeight) +
            (scale - 1.0) * 90;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          PositionedDirectional(
            top: 0,
            start: 0,
            end: 0,
            height: headerHeight + 30,
            child: _header(context, headerHeight),
          ),
          // the sheet rises over the coloured field on a free curve
          Positioned.fill(
            top: headerHeight - 34,
            child: ClipPath(
              clipper: const _SheetCurveClipper(),
              child: ColoredBox(
                color: Colors.white,
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(24, 46, 24, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...widget.children,
                      if (widget.footer != null) ...[
                        const SizedBox(height: 22),
                        widget.footer!,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, double height) {
    final tone = widget.headerTone;
    final onLight = tone == AuthHeaderTone.light;
    final foreground = onLight ? const Color(0xFF11162B) : Colors.white;
    // on a light field the shapes are a brand tint, never grey
    final soft = onLight
        ? const Color(0x142563EB)
        : const Color(0x1AFFFFFF);

    final BoxDecoration decoration;
    switch (tone) {
      case AuthHeaderTone.gradient:
        decoration = const BoxDecoration(gradient: AppColors.brandGradient);
      case AuthHeaderTone.deep:
        decoration = const BoxDecoration(color: Color(0xFF101534));
      case AuthHeaderTone.light:
        decoration = const BoxDecoration(color: Colors.white);
    }

    final mark = widget.markInTile
        ? Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: onLight ? const Color(0xFFF2F5FF) : Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: AppLogo(size: 46, tint: onLight ? null : Colors.white),
          )
        : AppLogo(size: 56, tint: onLight ? null : Colors.white);

    return Container(
      decoration: decoration,
      child: Stack(
        children: [
          // soft organic shapes, not a flat panel
          Positioned.fill(
            child: CustomPaint(painter: _OrganicPainter(color: soft)),
          ),
          SafeArea(
            bottom: false,
            child: Stack(
              children: [
                PositionedDirectional(
                  top: 2,
                  start: 6,
                  child: widget.showBack
                      ? IconButton(
                          tooltip:
                              MaterialLocalizations.of(context).backButtonTooltip,
                          icon: Icon(Icons.arrow_forward_rounded,
                              color: foreground),
                          onPressed: widget.onBack ??
                              () => Navigator.of(context).maybePop(),
                        )
                      : const SizedBox(width: 48),
                ),
                if (widget.headerTrailing != null)
                  PositionedDirectional(
                      top: 2, end: 8, child: widget.headerTrailing!),
                Align(
                  alignment: AlignmentDirectional.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 34, 24, 0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        mark,
                        const SizedBox(height: 14),
                        Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                            color: foreground,
                          ),
                        ),
                        if (widget.subtitle.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            widget.subtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.45,
                              color: onLight
                                  ? const Color(0xFF5B6478)
                                  : Colors.white.withValues(alpha: 0.82),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The sheet's top edge: a free curve that starts low on one side and sweeps
/// up across the width, so the white surface cuts into the colour above it.
class _SheetCurveClipper extends CustomClipper<Path> {
  const _SheetCurveClipper();

  @override
  Path getClip(Size size) {
    final h = size.height;
    final w = size.width;
    final path = Path()
      ..moveTo(0, 42)
      ..cubicTo(w * 0.22, -6, w * 0.46, 26, w * 0.62, 10)
      ..cubicTo(w * 0.78, -4, w * 0.9, 18, w, 0)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(_SheetCurveClipper oldClipper) => false;
}

/// Two soft ellipses and a large arc, painted at low alpha: the field reads as
/// a shape with depth rather than a rectangle of colour.
class _OrganicPainter extends CustomPainter {
  const _OrganicPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.78, size.height * 0.30),
        width: size.width * 0.72,
        height: size.height * 0.62,
      ),
      paint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.12, size.height * 0.78),
      size.width * 0.30,
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.42, size.height * 0.08),
        width: size.width * 0.5,
        height: size.height * 0.28,
      ),
      Paint()..color = color.withValues(alpha: color.a * 0.7),
    );
  }

  @override
  bool shouldRepaint(_OrganicPainter old) => old.color != color;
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
          labelStyle: const TextStyle(fontSize: 13.5, color: Color(0xFF9AA2B5)),
          floatingLabelBehavior: FloatingLabelBehavior.never,
          filled: false,
          isDense: true,
          prefixIcon: Icon(icon, size: 19, color: const Color(0xFF6E7891)),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 34, minHeight: 0),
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
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
          border: const UnderlineInputBorder(
            borderSide: BorderSide(color: Color(0xFFE3E7F2)),
          ),
          enabledBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: Color(0xFFE3E7F2)),
          ),
          focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: AppColors.lightAccent, width: 1.4),
          ),
          errorBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: Color(0xFFDC2626)),
          ),
          focusedErrorBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: Color(0xFFDC2626), width: 1.4),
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
          shape: const StadiumBorder(),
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
