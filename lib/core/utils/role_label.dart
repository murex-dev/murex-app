import 'package:flutter/material.dart';

import '../../features/auth/specialties.dart';
import '../localization/app_localizations.dart';
import '../theme/app_theme.dart';

/// The account type reads first on a person: who they are decides whether the
/// card is worth opening, not the two skills they listed. One place decides
/// the wording so home, explore and the profile never drift apart.
String? roleLabel(AppLocalizations l10n, Map<String, dynamic> person) {
  final type = (person['account_type'] as String?)?.trim();
  final specialty = (person['specialty'] as String?)?.trim();
  final businessKind = (person['business_kind'] as String?)?.trim();
  if (type == 'business') {
    switch (businessKind) {
      case 'company':
        return l10n.t('roleCompany');
      case 'project':
        return l10n.t('roleProject');
      case 'hiring':
        return l10n.t('roleHiring');
      default:
        return l10n.t('roleBusinessOwner');
    }
  }
  if (type == null || type.isEmpty) return null;
  final label = specialtyLabel(specialty, arabic: l10n.isArabic);
  return label.isEmpty ? l10n.t('roleSkillOwner') : label;
}

/// The badge itself: small, tinted, and never wider than the space it has.
class RoleBadge extends StatelessWidget {
  const RoleBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.brandViolet.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: AppColors.brandViolet,
        ),
      ),
    );
  }
}
