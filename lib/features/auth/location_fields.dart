import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/app_theme.dart';

/// Country and city, picked from a list rather than typed. City level only:
/// the app never stores a precise position, and the note under the fields says
/// so plainly because a section that claims proximity has to earn it.
class LocationFields extends StatelessWidget {
  const LocationFields({
    super.key,
    required this.country,
    required this.city,
    required this.onCountry,
    required this.onCity,
  });

  final String? country;
  final String? city;
  final ValueChanged<String?> onCountry;
  final ValueChanged<String?> onCity;

  static const _places = <String, List<String>>{
    'مصر': [
      'القاهرة',
      'الجيزة',
      'الإسكندرية',
      'المنصورة',
      'طنطا',
      'أسيوط',
      'بورسعيد',
      'أسوان',
      'الإسماعيلية',
      'المنيا',
    ],
    'السعودية': ['الرياض', 'جدة', 'الدمام', 'مكة', 'المدينة', 'أبها', 'الخبر'],
    'الإمارات': ['دبي', 'أبوظبي', 'الشارقة', 'عجمان', 'العين'],
    'الأردن': ['عمّان', 'إربد', 'الزرقاء', 'العقبة'],
    'الكويت': ['مدينة الكويت', 'حولي', 'الفروانية', 'الجهراء'],
    'قطر': ['الدوحة', 'الوكرة', 'الريان'],
    'المغرب': ['الدار البيضاء', 'الرباط', 'مراكش', 'طنجة', 'فاس'],
    'الجزائر': ['الجزائر', 'وهران', 'قسنطينة', 'عنابة'],
    'تونس': ['تونس', 'صفاقس', 'سوسة', 'بنزرت'],
    'العراق': ['بغداد', 'البصرة', 'أربيل', 'الموصل', 'النجف'],
    'السودان': ['الخرطوم', 'أم درمان', 'بورتسودان'],
    'اليمن': ['صنعاء', 'عدن', 'تعز'],
  };

  static List<String> countries() => _places.keys.toList();
  static List<String> citiesOf(String? country) =>
      _places[country] ?? const [];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cities = citiesOf(country);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              l10n.t('locationLabel'),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF5B6478),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              l10n.t('locationLevelNote'),
              style: const TextStyle(fontSize: 10, color: Color(0xFF9AA3B7)),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            Expanded(
              child: _PickField(
                value: country,
                hint: l10n.t('countryLabel'),
                icon: Icons.public_rounded,
                onTap: () async {
                  final picked = await _pick(
                    context,
                    title: l10n.t('countryLabel'),
                    options: countries(),
                    selected: country,
                  );
                  if (picked != null) {
                    onCountry(picked);
                    onCity(null);
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PickField(
                value: city,
                hint: l10n.t('cityLabel'),
                icon: Icons.location_city_rounded,
                onTap: country == null || cities.isEmpty
                    ? null
                    : () async {
                        final picked = await _pick(
                          context,
                          title: l10n.t('cityLabel'),
                          options: cities,
                          selected: city,
                        );
                        if (picked != null) onCity(picked);
                      },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<String?> _pick(
    BuildContext context, {
    required String title,
    required List<String> options,
    String? selected,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: Text(
                  title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: options.length,
                  itemBuilder: (context, index) {
                    final option = options[index];
                    final isSelected = option == selected;
                    return ListTile(
                      title: Text(option),
                      trailing: isSelected
                          ? const Icon(Icons.check_rounded,
                              color: AppColors.lightAccent)
                          : null,
                      onTap: () => Navigator.of(sheetContext).pop(option),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickField extends StatelessWidget {
  const _PickField({
    required this.value,
    required this.hint,
    required this.icon,
    required this.onTap,
  });

  final String? value;
  final String hint;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final filled = value != null && value!.isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F6FB),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE8EBF3)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: const Color(0xFF6E7891)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  filled ? value! : hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: filled ? FontWeight.w700 : FontWeight.w500,
                    color: filled
                        ? const Color(0xFF1B2130)
                        : const Color(0xFF8A93A8),
                  ),
                ),
              ),
              const Icon(Icons.expand_more_rounded,
                  size: 18, color: Color(0xFF8A93A8)),
            ],
          ),
        ),
      ),
    );
  }
}
