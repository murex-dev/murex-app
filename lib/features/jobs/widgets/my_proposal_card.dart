import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// The applicant's own proposal, on the job it belongs to.
///
/// It shows where the proposal stands and the one move the applicant can make
/// from there: withdrawing it. The database guards the move (a withdrawn
/// proposal cannot change again, and only the applicant may withdraw), so the
/// button is offered only where it is legal.
class MyProposalCard extends StatelessWidget {
  const MyProposalCard({super.key, required this.status, this.onWithdraw});

  final String status;
  final Future<void> Function()? onWithdraw;

  static const _labels = <String, String>{
    'sent': 'لسه بيتُراجع',
    'under_review': 'قيد المراجعة',
    'accepted': 'مقبول',
    'rejected': 'مرفوض',
    'withdrawn': 'مسحوب',
  };

  static const _colors = <String, Color>{
    'sent': Color(0xFF6B7385),
    'under_review': Color(0xFFB45309),
    'accepted': Color(0xFF15803D),
    'rejected': Color(0xFFB91C1C),
    'withdrawn': Color(0xFF6B7385),
  };

  bool get _canWithdraw => status == 'sent' || status == 'under_review';

  @override
  Widget build(BuildContext context) {
    final withdrawn = status == 'withdrawn';
    final color = _colors[status] ?? _colors['sent']!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lightTintBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (withdrawn)
            // no icon here: the return arrow belongs to the action that takes
            // a proposal back, and next to a sentence it means nothing
            const Text(
              'سحبت عرضك. صاحب العمل مش هيشوفه تاني، ومش هينفع تبعته تاني على الوظيفة دي.',
              style: TextStyle(fontSize: 13, height: 1.6),
            )
          else
            const Row(
              children: [
                Icon(Icons.check_circle_outline_rounded,
                    color: Color(0xFF16A34A)),
                SizedBox(width: 8),
                Expanded(
                  child: Text('وصل عرضك لصاحب العمل.',
                      style: TextStyle(fontSize: 13, height: 1.6)),
                ),
              ],
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('حالة عرضك: ',
                  style: TextStyle(fontSize: 12, color: Color(0xFF5B6478))),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _labels[status] ?? _labels['sent']!,
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: color),
                ),
              ),
            ],
          ),
          if (_canWithdraw && onWithdraw != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => _confirm(context),
                icon: const Icon(Icons.undo_rounded, size: 18),
                label: const Text('اسحب عرضك'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFB91C1C),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirm(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تسحب عرضك؟'),
        content: const Text(
            'صاحب العمل مش هيشوف عرضك تاني، ومش هينفع تبعته من جديد على الوظيفة دي.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('رجوع'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFB91C1C)),
            child: const Text('اسحب'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await onWithdraw!();
  }
}
