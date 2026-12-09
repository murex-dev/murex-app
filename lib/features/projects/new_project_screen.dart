import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/data/local_projects_store.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../shell/murex_top_bar.dart';

/// The form behind the projects tab.
///
/// It writes to the device first (see [LocalProjects]), so saving always
/// succeeds: no migration, no error toast, and the project is on the list by
/// the time the screen closes.
class NewProjectScreen extends ConsumerStatefulWidget {
  const NewProjectScreen({super.key});

  @override
  ConsumerState<NewProjectScreen> createState() => _NewProjectScreenState();
}

class _NewProjectScreenState extends ConsumerState<NewProjectScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _link = TextEditingController();
  String _imagePath = '';
  bool _saving = false;
  bool _titleMissing = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked != null && mounted) {
        setState(() => _imagePath = picked.path);
      }
    } catch (_) {
      // no gallery on this device: the project still saves without a picture
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).t('imageUnavailable')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _titleMissing = true);
      return;
    }
    setState(() => _saving = true);
    await ref.read(localProjectsProvider.notifier).add(
          title: title,
          description: _description.text.trim(),
          link: _link.text.trim(),
          imagePath: _imagePath,
        );
    if (!mounted) return;
    // no toast here: this screen closes on save, and a toast does not outlive
    // the screen that raised it. The project on the list is the confirmation.
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkTint : AppColors.lightTint,
      appBar: MurexTopBar(
        showBack: true,
        title: Text(l10n.t('addProject')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          _field(
            label: l10n.t('projectTitle'),
            controller: _title,
            hint: l10n.t('projectTitleHint'),
            error: _titleMissing ? l10n.t('projectTitleRequired') : null,
            onChanged: (_) {
              if (_titleMissing) setState(() => _titleMissing = false);
            },
          ),
          _field(
            label: l10n.t('projectDescription'),
            controller: _description,
            hint: l10n.t('projectDescriptionHint'),
            lines: 3,
          ),
          _field(
            label: l10n.t('projectLink'),
            controller: _link,
            hint: 'github.com/yourname/project',
            latin: true,
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              l10n.t('projectImage'),
              style: TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w700, color: muted),
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: _pickImage,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              height: 120,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF171C2C) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: isDark
                        ? const Color(0xFF2A3147)
                        : AppColors.lightTintBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: _imagePath.isEmpty
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined,
                            size: 20, color: muted),
                        const SizedBox(width: 8),
                        Text(l10n.t('addImage'),
                            style: TextStyle(fontSize: 12.5, color: muted)),
                      ],
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(File(_imagePath), fit: BoxFit.cover),
                        PositionedDirectional(
                          end: 8,
                          top: 8,
                          child: Material(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: const CircleBorder(),
                            child: IconButton(
                              onPressed: () =>
                                  setState(() => _imagePath = ''),
                              icon: const Icon(Icons.close_rounded,
                                  size: 18, color: Colors.white),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        color: isDark ? const Color(0xFF0F1320) : Colors.white,
        padding: EdgeInsets.fromLTRB(
            18, 12, 18, 12 + MediaQuery.viewPaddingOf(context).bottom),
        child: SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l10n.t('save')),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    String? hint,
    String? error,
    int lines = 1,
    bool latin = false,
    ValueChanged<String>? onChanged,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    final line =
        isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              label,
              style: TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w700, color: muted),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF171C2C) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: error != null
                      ? Theme.of(context).colorScheme.error
                      : line),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
              controller: controller,
              minLines: lines,
              maxLines: lines,
              onChanged: onChanged,
              textAlign:
                  latin ? TextAlign.start : TextAlign.start,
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
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 4, left: 4),
              child: Text(
                error,
                style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}
