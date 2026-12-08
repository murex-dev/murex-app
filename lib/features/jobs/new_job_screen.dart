import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure_text.dart';
import '../../core/theme/app_theme.dart';

/// Posting a job should take half a minute: five fields, no steps.
class NewJobScreen extends StatefulWidget {
  const NewJobScreen({super.key});

  @override
  State<NewJobScreen> createState() => _NewJobScreenState();
}

class _NewJobScreenState extends State<NewJobScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _budget = TextEditingController();
  final _duration = TextEditingController();
  String _specialty = 'developer';
  bool _saving = false;

  static const _specialties = <String, String>{
    'developer': 'تطوير',
    'designer': 'تصميم',
    'marketing': 'تسويق',
    'content': 'محتوى',
  };

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _budget.dispose();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final me = Supabase.instance.client.auth.currentUser;
    if (me == null) return;
    setState(() => _saving = true);
    try {
      await Supabase.instance.client.from('jobs').insert({
        'client_id': me.id,
        'title': _title.text.trim(),
        'description':
            _description.text.trim().isEmpty ? null : _description.text.trim(),
        'specialty': _specialty,
        'budget': int.tryParse(_budget.text.trim()),
        'duration': int.tryParse(_duration.text.trim()),
        'status': 'open',
      });
      if (!mounted) return;
      context.pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightTint,
      appBar: AppBar(
        title: const Text('انشر فرصة'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward_rounded),
          tooltip: 'رجوع',
          onPressed: () => context.pop(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            TextFormField(
              controller: _title,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'عنوان الفرصة',
                hintText: 'مثال: مطلوب مطور Flutter لتطبيق توصيل',
              ),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.length < 4) return 'اكتب عنوان واضح للفرصة';
                if (text.length > 140) return 'العنوان طويل، اختصره';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'تفاصيل الشغل',
                hintText: 'اكتب اللي محتاجه في سطرين',
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'التخصص',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in _specialties.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _specialty == entry.key,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _specialty = entry.key),
                    backgroundColor: Colors.white,
                    selectedColor: const Color(0xFF2563EB),
                    side: BorderSide(
                      color: _specialty == entry.key
                          ? const Color(0xFF2563EB)
                          : const Color(0xFFE2E8F0),
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _specialty == entry.key
                          ? Colors.white
                          : const Color(0xFF475569),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    labelPadding: EdgeInsets.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _budget,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الميزانية (ج.م)',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _duration,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'المدة (أيام)',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('انشر الفرصة'),
            ),
          ],
        ),
      ),
    );
  }
}
