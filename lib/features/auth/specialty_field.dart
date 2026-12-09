import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import 'specialties.dart';

/// The specialty, chosen from a grouped list instead of a row of four pills.
///
/// The list is grouped because thirty entries in one column is a wall; the
/// groups are the way people describe their work. The last row is the way out
/// for a job the list does not have: a typed specialty, length-limited, checked
/// here and again on the server.
class SpecialtyField extends StatelessWidget {
  const SpecialtyField({
    super.key,
    required this.slug,
    required this.other,
    required this.onChanged,
  });

  final String? slug;
  final String? other;

  /// Called with the picked slug and, for "تخصص آخر", the typed text.
  final void Function(String slug, String? other) onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = specialtyOtherLabel(slug, other, arabic: l10n.isArabic);
    final filled = value.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              l10n.t('specialtyLabel'),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF5B6478),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              l10n.t('requiredHint'),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.lightAccent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _open(context),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F6FB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE8EBF3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.workspaces_outline,
                      size: 18, color: Color(0xFF6E7891)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      filled ? value : l10n.t('specialtyHint'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: filled ? FontWeight.w700 : FontWeight.w500,
                        color: filled
                            ? const Color(0xFF1B2130)
                            : const Color(0xFF8A93A8),
                      ),
                    ),
                  ),
                  const Icon(Icons.expand_more_rounded,
                      size: 18, color: Color(0xFF8A93A8)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _open(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: Text(
                  l10n.t('specialtyLabel'),
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final group in kSpecialtyGroups) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                        child: Text(
                          l10n.isArabic ? group.ar : group.en,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF8A93A8),
                          ),
                        ),
                      ),
                      for (final item in group.items)
                        ListTile(
                          dense: true,
                          title: Text(l10n.isArabic ? item.ar : item.en),
                          trailing: item.slug == slug
                              ? const Icon(Icons.check_rounded,
                                  color: AppColors.lightAccent)
                              : null,
                          onTap: () => Navigator.of(sheetContext).pop(item.slug),
                        ),
                    ],
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    if (picked == kOtherSpecialty) {
      final typed = await _askOther(context);
      if (typed == null) return;
      onChanged(kOtherSpecialty, typed);
      return;
    }
    onChanged(picked, null);
  }

  Future<String?> _askOther(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(
      text: slug == kOtherSpecialty ? (other ?? '') : '',
    );
    String? error;
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.t('specialtyOtherTitle')),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 40,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              hintText: l10n.t('specialtyOtherHint'),
              errorText: error == null ? null : l10n.t(error!),
            ),
            onSubmitted: (text) {
              final problem = validateSpecialtyOther(text);
              if (problem != null) {
                setDialogState(() => error = problem);
                return;
              }
              Navigator.of(dialogContext).pop(text.trim());
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.t('cancel')),
            ),
            FilledButton(
              onPressed: () {
                final text = controller.text;
                final problem = validateSpecialtyOther(text);
                if (problem != null) {
                  setDialogState(() => error = problem);
                  return;
                }
                Navigator.of(dialogContext).pop(text.trim());
              },
              child: Text(l10n.t('confirm')),
            ),
          ],
        ),
      ),
    );
    return value;
  }
}
