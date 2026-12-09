import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/failure_text.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/loading_skeleton.dart';
import '../../shared/widgets/job_card.dart' show moneyLabel;
import '../auth/specialties.dart';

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
  Future<List<Map<String, dynamic>>>? _proposalsFuture;
  List<Map<String, dynamic>>? _cachedProposals;
  final _budget = TextEditingController();
  final _days = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
    _proposalsFuture = _loadProposals().then((rows) {
      if (mounted) setState(() {});
      return rows;
    });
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
        'status': 'sent',
      });
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sent = true;
        _proposalsFuture = _loadProposals();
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
          final myProposal = (_cachedProposals ?? const <Map<String, dynamic>>[])
              .where((p) => p['freelancer_id'] == me?.id)
              .toList();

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
                        if (specialty.isNotEmpty)
                          specialtyLabel(specialty,
                              arabic: Localizations.localeOf(context)
                                      .languageCode ==
                                  'ar'),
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
              if (isMine) _ownerPanel(context)
              else if (_sent || myProposal.isNotEmpty)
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
                      const Row(
                        children: [
                          Icon(Icons.check_circle_outline_rounded,
                              color: Color(0xFF16A34A)),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text('وصل عرضك لصاحب العمل.'),
                          ),
                        ],
                      ),
                      if (myProposal.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Text('حالة عرضك: ',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF5B6478))),
                            _statusPill(
                                (myProposal.first['status'] ?? 'sent')
                                    .toString()),
                          ],
                        ),
                      ],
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

  /// RLS decides what comes back: the job owner gets every proposal on the
  /// job, anyone else gets only their own.
  Future<List<Map<String, dynamic>>> _loadProposals() async {
    try {
      final rows = await Supabase.instance.client
          .from('job_proposals')
          .select('*, profiles!job_proposals_freelancer_id_fkey('
              'display_name, username, city)')
          .eq('job_id', widget.jobId)
          .order('created_at', ascending: false);
      final list = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      _cachedProposals = list;
      return list;
    } catch (_) {
      return [];
    }
  }

  /// Accept or reject. The database guards the move; the app only offers the
  /// moves that are legal from where the proposal stands.
  Future<void> _setStatus(String id, String status) async {
    try {
      await Supabase.instance.client
          .from('job_proposals')
          .update({'status': status}).eq('id', id);
      if (!mounted) return;
      setState(() => _proposalsFuture = _loadProposals());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failureText(context, e))),
      );
    }
  }

  static const _statusLabel = <String, String>{
    'sent': 'لسه مراجعة',
    'under_review': 'قيد المراجعة',
    'accepted': 'مقبول',
    'rejected': 'مرفوض',
    'withdrawn': 'مسحوب',
  };

  static const _statusColor = <String, Color>{
    'sent': Color(0xFF6B7385),
    'under_review': Color(0xFFB45309),
    'accepted': Color(0xFF15803D),
    'rejected': Color(0xFFB91C1C),
    'withdrawn': Color(0xFF6B7385),
  };

  Widget _stat(String label, int value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text('$value',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    fontSize: 10, fontWeight: FontWeight.w700, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _statusPill(String status) {
    final label = _statusLabel[status] ?? status;
    final color = _statusColor[status] ?? const Color(0xFF6B7385);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w800, color: color)),
    );
  }

  /// The job owner's view: how the proposals stand, and the two moves that
  /// are theirs to make.
  Widget _ownerPanel(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _proposalsFuture,
      builder: (context, snap) {
        final rows = snap.data ?? const <Map<String, dynamic>>[];
        final waiting = rows
            .where((p) => p['status'] == 'sent' || p['status'] == 'under_review')
            .length;
        final accepted = rows.where((p) => p['status'] == 'accepted').length;
        final rejected = rows.where((p) => p['status'] == 'rejected').length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _stat('متقدمين', rows.length, const Color(0xFF2563EB)),
                const SizedBox(width: 8),
                _stat('مقبول', accepted, const Color(0xFF15803D)),
                const SizedBox(width: 8),
                _stat('مرفوض', rejected, const Color(0xFFB91C1C)),
                const SizedBox(width: 8),
                _stat('لسه مراجعة', waiting, const Color(0xFFB45309)),
              ],
            ),
            const SizedBox(height: 16),
            const Text('العروض اللي وصلتك',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (snap.connectionState == ConnectionState.waiting)
              const LoadingSkeleton()
            else if (rows.isEmpty)
              const Text('لسه مفيش عروض على الفرصة دي.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF8A93A8)))
            else
              ...rows.map((proposal) => _applicantCard(context, proposal)),
          ],
        );
      },
    );
  }

  Widget _applicantCard(BuildContext context, Map<String, dynamic> proposal) {
    final profile = proposal['profiles'];
    final name = profile is Map
        ? ((profile['display_name'] ?? profile['username'] ?? '').toString())
        : '';
    final city = profile is Map ? (profile['city']?.toString() ?? '') : '';
    final status = (proposal['status'] ?? 'sent').toString();
    final price = proposal['proposed_budget'];
    final days = proposal['proposed_duration'];
    final canMove =
        status == 'sent' || status == 'under_review' || status == 'rejected';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.lightTintBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name.isEmpty ? 'متقدم' : name,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1B2130))),
              ),
              _statusPill(status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (city.isNotEmpty) city,
              if (price is num) moneyLabel(price.toInt()),
              if (days is num) '$days يوم',
            ].join(' · '),
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF8A93A8)),
          ),
          if (canMove) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        _setStatus(proposal['id'].toString(), 'rejected'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB91C1C),
                      minimumSize: const Size(0, 38),
                    ),
                    child: const Text('رفض'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () =>
                        _setStatus(proposal['id'].toString(), 'accepted'),
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 38)),
                    child: const Text('قبول'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

}
