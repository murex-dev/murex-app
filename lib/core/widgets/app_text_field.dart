import 'package:flutter/material.dart';

/// Which side a field starts on, decided by the script of what it holds.
///
/// An Arabic app puts text on the right, but a handle, a link or a number is
/// Latin and has to start on the left or it reads backwards. The rule lives
/// here once: every field asks this, instead of each screen deciding again and
/// one of them drifting back to the right.
bool fieldStartsLatin(String? value, String? hint, {bool number = false}) {
  if (number) return true;
  // the isolate marks are not text: they must not decide which side a field
  // starts on
  final sample = (value == null || value.trim().isEmpty ? (hint ?? '') : value)
      .replaceAll(RegExp('[\u2066-\u2069\u200e\u200f]'), '')
      .trimLeft();
  if (sample.isEmpty) return false;
  return RegExp(r'^[A-Za-z0-9@._\-/:]').hasMatch(sample);
}

/// The app's text field: one border, drawn by this widget, and an alignment
/// that follows the script of the value or its hint.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    this.hint,
    this.error,
    this.minLines = 1,
    this.maxLines = 1,
    this.number = false,
    this.obscure = false,
    this.onChanged,
    this.textInputAction,
    this.focusNode,
  });

  final TextEditingController controller;
  final String? hint;
  final String? error;
  final int minLines;
  final int maxLines;
  final bool number;
  final bool obscure;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF737373) : const Color(0xFFA3A3A3);
    final line = error != null
        ? theme.colorScheme.error
        : (isDark ? const Color(0xFF292929) : const Color(0xFFE5E5E5));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF171C2C) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: line),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final latin = fieldStartsLatin(value.text, hint, number: number);
              return TextField(
                controller: controller,
                focusNode: focusNode,
                minLines: minLines,
                maxLines: obscure ? 1 : maxLines,
                obscureText: obscure,
                onChanged: onChanged,
                textInputAction: textInputAction,
                keyboardType: number ? TextInputType.number : TextInputType.text,
                textAlign: latin ? TextAlign.left : TextAlign.right,
                textDirection:
                    latin ? TextDirection.ltr : TextDirection.rtl,
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  // one field, one border: the box above draws it, and every
                  // state of the input is told to draw nothing
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  filled: false,
                  hintText: hint,
                  hintStyle: TextStyle(fontSize: 12.5, color: muted),
                  hintTextDirection:
                      latin ? TextDirection.ltr : TextDirection.rtl,
                ),
              );
            },
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 4, left: 4),
            child: Text(
              error!,
              style: TextStyle(
                  fontSize: 11.5, color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}
