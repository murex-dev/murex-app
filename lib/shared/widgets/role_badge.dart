import 'package:flutter/material.dart';

import '../../features/auth/specialties.dart';
import 'feature_page.dart';

/// The role badge. Every person in the network is a developer, a designer or
/// both, and the badge says which before the name does.
class RoleBadge extends StatelessWidget {
  const RoleBadge({
    super.key,
    this.accountType,
    this.specialty,
    this.years,
    this.verified = false,
    this.compact = false,
  });

  final String? accountType;
  final String? specialty;
  final int? years;
  final bool verified;
  final bool compact;

  static const _labels = <String, (String, String)>{
    'skill': ('بشتغل', 'Does the work'),
    'business': ('بشغّل', 'Needs work done'),
    'developer': ('مطوّر', 'Developer'),
    'designer': ('مصمم', 'Designer'),
    'both': ('مطوّر ومصمم', 'Dev + Design'),
    'student': ('طالب', 'Student'),
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final role = _labels[accountType ?? ''] ??
        (accountType == null || accountType!.isEmpty
            ? null
            : (accountType!, accountType!));
    if (role == null) return const SizedBox.shrink();
    final specialtyName = specialtyLabel(
      specialty,
      arabic: Localizations.localeOf(context).languageCode == 'ar',
    );
    final label = specialtyName.isNotEmpty
        ? '${tr(context, role.$1, role.$2)} · $specialtyName'
        : tr(context, role.$1, role.$2);
    return ConstrainedBox(
      constraints:
          BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 40),
      child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 7 : 9,
            vertical: compact ? 3 : 4,
          ),
          decoration: BoxDecoration(
            color: cs.primary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            years != null && years! > 0 && !compact
                ? '$label · ${tr(context, '${years!} سنين', '${years!}y')}'
                : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w700,
              color: cs.primary,
            ),
          ),
        ),
        ),
        if (verified) ...[
          const SizedBox(width: 5),
          Icon(Icons.verified_rounded, size: compact ? 13 : 15, color: cs.primary),
        ],
      ],
      ),
    );
  }
}
