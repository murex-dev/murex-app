import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../features/auth/specialties.dart';

/// One job, as the jobs list shows it: what is needed, who needs it, the money
/// and the time. Shared with the onboarding preview, because the preview
/// promises a card the person will actually meet after signing up.
class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.job, this.onTap});

  final Map<String, dynamic> job;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final title = (job['title'] as String?)?.trim() ?? '';
    final description = (job['description'] as String?)?.trim() ?? '';
    final specialty = (job['specialty'] as String?)?.trim() ?? '';
    final budget = int.tryParse('${job['budget'] ?? ''}');
    final duration = int.tryParse('${job['duration'] ?? ''}');
    final client = job['profiles'];
    final clientName = client is Map
        ? ((client['display_name'] ?? client['username'] ?? '').toString())
        : '';
    final city = client is Map ? (client['city']?.toString() ?? '') : '';
    final specialtyName = specialtyLabel(
      specialty,
      arabic: Localizations.localeOf(context).languageCode == 'ar',
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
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
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1B2130),
              ),
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Color(0xFF5B6478)),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              [
                if (clientName.isNotEmpty) clientName,
                if (city.isNotEmpty) city,
                if (specialtyName.isNotEmpty) specialtyName,
              ].join(' · '),
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF8A93A8)),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (budget != null)
                  Text(
                    moneyLabel(budget),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1B2130),
                    ),
                  ),
                const Spacer(),
                if (duration != null)
                  Text(
                    duration == 1 ? 'يوم واحد' : '$duration يوم',
                    style: const TextStyle(
                        fontSize: 11.5, color: Color(0xFF8A93A8)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 10000 -> 10,000 ج.م
String moneyLabel(int? amount) {
  if (amount == null) return '';
  final digits = amount.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return '${buffer.toString()} ج.م';
}
