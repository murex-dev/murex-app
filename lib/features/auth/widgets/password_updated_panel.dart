import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';

/// The confirmation that the password was changed.
///
/// It sits on the reset screen instead of a toast, because the screen that
/// raised a toast would be replaced the moment the password is saved and the
/// message would go with it.
class PasswordUpdatedPanel extends StatelessWidget {
  const PasswordUpdatedPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E5E5)),
      ),
      child: Column(
        children: [
          const Icon(Icons.check_circle_outline_rounded,
              color: Color(0xFF16A34A), size: 28),
          const SizedBox(height: 10),
          Text(
            l10n.t('passwordUpdated'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, height: 1.7),
          ),
        ],
      ),
    );
  }
}
