import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/local_jobs_store.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/gradient_button.dart';
import '../auth/auth_provider.dart';
import '../auth/specialty_field.dart';

/// Posting a job: one column, labels above the fields, the details in their
/// own block, and the button always where the thumb already is.
///
/// Two rules came out of the first pilot build and shape this screen:
///  * nothing about the database reaches the person. The posting is written to
///    the phone first, so it lands on the list even when the table behind it is
///    not there yet;
///  * a problem is said under the field that caused it, never in a floating bar
///    over the form, which with the keyboard open lands in the middle of the
///    screen and covers the budget and the button.
class NewJobScreen extends ConsumerStatefulWidget {
  const NewJobScreen({super.key});

  @override
  ConsumerState<NewJobScreen> createState() => _NewJobScreenState();
}

class _NewJobScreenState extends ConsumerState<NewJobScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _budget = TextEditingController();
  final _duration = TextEditingController();

  String? _specialty;
  String? _specialtyOther;
  String? _titleError;
  String? _specialtyError;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _budget.dispose();
    _duration.dispose();
    super.dispose();
  }

  Color _ink() => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFF2F4FA)
      : const Color(0xFF1B2130);

  Color _muted() => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF9AA3B7)
      : const Color(0xFF5B6478);

  Color _card() => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF171C2C)
      : Colors.white;

  Color _line() => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF2A3147)
      : AppColors.lightTintBorder;

  Future<void> _submit() async {
    final title = _title.text.trim();
    final titleError = title.length < 4
        ? 'اكتب عنوان واضح، 4 حروف على الأقل.'
        : (title.length > 140 ? 'العنوان طويل، اختصره لـ 140 حرف.' : null);
    final specialtyError =
        _specialty == null ? 'اختار التخصص المطلوب للشغل.' : null;
    setState(() {
      _titleError = titleError;
      _specialtyError = specialtyError;
    });
    if (titleError != null || specialtyError != null) return;

    setState(() => _saving = true);

    String clientName = '';
    String city = '';
    try {
      final profile = await ref.read(myProfileProvider.future);
      clientName = (profile?['display_name'] as String?)?.trim() ?? '';
      city = (profile?['city'] as String?)?.trim() ?? '';
    } catch (_) {
      // no profile read: the posting still goes through, with no name on it
    }

    final row = await ref.read(localJobsProvider.notifier).add(
          title: title,
          description: _description.text.trim(),
          specialty: _specialtyOther?.trim().isNotEmpty == true
              ? _specialtyOther!.trim()
              : (_specialty ?? 'other'),
          budget: int.tryParse(_budget.text.trim()),
          duration: int.tryParse(_duration.text.trim()),
          clientName: clientName,
          city: city,
        );

    // The posting is on the phone now. Hand it to the database if the table is
    // there; if it is not, nothing about that reaches the person.
    try {
      final me = Supabase.instance.client.auth.currentUser;
      if (me != null) {
        final inserted = await Supabase.instance.client
            .from('jobs')
            .insert({
              'client_id': me.id,
              'title': title,
              'description': _description.text.trim().isEmpty
                  ? null
                  : _description.text.trim(),
              'specialty': _specialty ?? 'other',
              'budget': int.tryParse(_budget.text.trim()),
              'duration': int.tryParse(_duration.text.trim()),
              'status': 'open',
            })
            .select('id')
            .maybeSingle();
        final remoteId = inserted?['id'] as String?;
        if (remoteId != null) {
          await ref
              .read(localJobsProvider.notifier)
              .markSynced(row['id'] as String, remoteId);
        }
      }
    } catch (_) {
      // stays on the phone, and the list already shows it
    }

    if (!mounted) return;
    context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.darkBackground
          : AppColors.lightTint,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'انشر فرصة',
          style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.w900, color: _ink()),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_forward_rounded, color: _ink()),
          tooltip: 'رجوع',
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
        children: [
          _Block(
            title: 'الشغل',
            hint: 'اللي محتاجه في سطرين واضحين',
            children: [
              _Field(
                label: 'عنوان الفرصة',
                error: _titleError,
                child: TextField(
                  controller: _title,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) {
                    if (_titleError != null) setState(() => _titleError = null);
                  },
                  style: TextStyle(fontSize: 14, color: _ink()),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    hintText: 'مثال: مطلوب مطور Flutter لتطبيق توصيل',
                    hintStyle: TextStyle(fontSize: 12.5, color: _muted()),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _Field(
                label: 'تفاصيل الشغل',
                child: TextField(
                  controller: _description,
                  minLines: 3,
                  maxLines: 6,
                  style: TextStyle(fontSize: 13.5, color: _ink()),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    hintText: 'المطلوب، المدة، وأي حاجة مهمة',
                    hintStyle: TextStyle(fontSize: 12.5, color: _muted()),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Block(
            title: 'التفاصيل',
            hint: 'التخصص والميزانية والمدة',
            children: [
              SpecialtyField(
                slug: _specialty,
                other: _specialtyOther,
                onChanged: (slug, other) {
                  setState(() {
                    _specialty = slug;
                    _specialtyOther = other;
                    _specialtyError = null;
                  });
                },
              ),
              if (_specialtyError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          size: 14, color: AppColors.lightError),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          _specialtyError!,
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.lightError),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _Field(
                      label: 'الميزانية (ج.م)',
                      child: TextField(
                        controller: _budget,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        textAlign: TextAlign.start,
                        style: TextStyle(fontSize: 14, color: _ink()),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          hintText: '5000',
                          hintStyle: TextStyle(fontSize: 12.5, color: _muted()),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Field(
                      label: 'المدة (أيام)',
                      child: TextField(
                        controller: _duration,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        style: TextStyle(fontSize: 14, color: _ink()),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          hintText: '14',
                          hintStyle: TextStyle(fontSize: 12.5, color: _muted()),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'الفرصة بتظهر لأصحاب المهارات، وتقدر تقفلها في أي وقت.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10.5, color: _muted()),
          ),
        ],
      ),
      // the action rides above the keyboard, so it is never behind it
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: _card(),
          border: Border(top: BorderSide(color: _line())),
        ),
        child: SafeArea(
          top: false,
          child: GradientButton(
            pill: true,
            busy: _saving,
            onPressed: _submit,
            child: const Text(
              'انشر الفرصة',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
  }
}

/// One grouped block: a heading, a line of help, and the fields it holds.
class _Block extends StatelessWidget {
  const _Block({
    required this.title,
    required this.hint,
    required this.children,
  });

  final String title;
  final String hint;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 15),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171C2C) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color:
                isDark ? const Color(0xFF2A3147) : AppColors.lightTintBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: isDark
                      ? const Color(0xFFF2F4FA)
                      : const Color(0xFF1B2130),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: isDark
                        ? const Color(0xFF9AA3B7)
                        : const Color(0xFF8A93A8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

/// A label above the field, the field itself as a quiet surface, and its
/// error directly underneath. No outlined label sitting on a border line.
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child, this.error});

  final String label;
  final Widget child;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final failed = error != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF20263A) : const Color(0xFFF6F8FE),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: failed
                  ? AppColors.lightError
                  : (isDark
                      ? const Color(0xFF2A3147)
                      : const Color(0xFFE6EBF7)),
            ),
          ),
          child: child,
        ),
        if (failed)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    size: 13, color: AppColors.lightError),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    error!,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.lightError),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
