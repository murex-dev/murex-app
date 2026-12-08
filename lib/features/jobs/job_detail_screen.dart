import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure_text.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/loading_skeleton.dart';
import 'jobs_screen.dart' show moneyLabel, specialtyLabel;

/// One job, and the quick proposal a freelancer sends for it.
///
/// The proposal is three fields on purpose: price, how many days, and a short
/// message. Anything longer turns into a form nobody fills on a phone.
class JobDetailScreen extends StatefulWidget {
  const JobDetailScreen({super.key, required this.jobId});

  final String jobId;

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  Future<Map<String, dynamic>?>? _future;
  final _budget = TextEditingController();
  final _days = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _budget.dispose();
    _days.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>?> _load() async {
    try {
      final row = await Supabase.instance.client
          .from('jobs')
          .select(
              '*, profiles!jobs_client_id_fkey(display_name, username, city)')
          .eq('id', widget.jobId)
          .maybeSingle();
      return row == null ? null : Map<String, dynamic>.from(row);
    } catch (_) {
      return null;
    }
  }

  Future<void> _propose() async {
    final me = Supabase.instance.client.auth.currentUser;
    if (me == null) return;
    setState(() => _sending = true);
    try {
      await Supabase.instance.client.from('job_proposals').insert({
        'job_id': widget.jobId,
        'freelancer_id': me.id,
        'proposed_budget': int.tryParse(_budget.text.trim()),
        'proposed_duration': int.tryParse(_days.text.trim()),
        'cover_letter':
            _message.text.trim().isEmpty ? null : _message.text.trim(),
        'status': 'pending',
      });
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sent = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = Supabase.instance.client.auth.currentUser;

    return Scaffold(
      backgroundColor: AppColors.lightTint,
      appBar: AppBar(
        title: const Text('تفاصيل الفرصة'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward_rounded),
          tooltip: 'رجوع',
          onPressed: () => context.pop(),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton();
          }
          final job = snapshot.data;
          if (job == null) {
            return const Center(child: Text('الفرصة دي مش متاحة.'));
          }
          final title = (job['title'] as String?)?.trim() ?? '';
          final description = (job['description'] as String?)?.trim() ?? '';
          final specialty = (job['specialty'] as String?)?.trim() ?? '';
          final budget = job['budget'];
          final duration = job['duration'];
          final client = job['profiles'];
          final clientName = client is Map
              ? ((client['display_name'] ?? client['username'] ?? '')
                  .toString())
              : '';
          final isMine = me != null && job['client_id'] == me.id;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.lightTintBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1B2130),
                      ),
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        description,
                        style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.7,
                            color: Color(0xFF5B6478)),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      [
                        if (clientName.isNotEmpty) clientName,
                        if (specialty.isNotEmpty) specialtyLabel(specialty),
                        if (budget is num) moneyLabel(budget.toInt()),
                        if (duration != null) '$duration يوم',
                      ].join(' · '),
                      style: const TextStyle(
                          fontSize: 11.5, color: Color(0xFF8A93A8)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (isMine)
                const Text(
                  'دي فرصتك انت. العروض اللي بتوصلك هتظهر هنا.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF8A93A8)),
                )
              else if (_sent)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.lightTintBorder),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded,
                          color: Color(0xFF16A34A)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text('وصل عرضك لصاحب العمل.'),
                      ),
                    ],
                  ),
                )
              else ...[
                const Text(
                  'ابعت عرضك',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _budget,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'السعر (ج.م)'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _days,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'المدة (أيام)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _message,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'رسالة قصيرة',
                    hintText: 'قول لصاحب العمل ليه انت المناسب',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _sending ? null : _propose,
                  child: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('إبعت عرضك'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
