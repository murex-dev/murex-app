import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../providers/locale_provider.dart';

/// The language control: both languages on screen at once with the current one
/// filled, so it reads as a switch you can see rather than a word you have to
/// guess at. Used on the sign-in screens, where a new user meets it first, and
/// in settings.
class LanguageSwitch extends ConsumerWidget {
  const LanguageSwitch({super.key, this.onDark = false});

  /// True when the control sits on a dark or coloured surface.
  final bool onDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = Localizations.localeOf(context).languageCode;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: onDark ? Colors.white.withValues(alpha: 0.18) : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: onDark
              ? Colors.white.withValues(alpha: 0.28)
              : AppColors.lightTintBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _option(ref, 'ar', 'عربي', current == 'ar'),
          _option(ref, 'en', 'English', current == 'en'),
        ],
      ),
    );
  }

  Widget _option(WidgetRef ref, String code, String label, bool selected) {
    final offColor =
        onDark ? Colors.white.withValues(alpha: 0.72) : const Color(0xFF8A93A8);
    return GestureDetector(
      onTap: selected
          ? null
          : () => ref.read(localeProvider.notifier).setLocale(Locale(code)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandViolet : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : offColor,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}
