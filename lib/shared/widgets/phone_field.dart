import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/bidi.dart';

/// One country, its dialling code and the length a number has there.
class PhoneCountry {
  const PhoneCountry(this.iso, this.nameAr, this.nameEn, this.dial, this.length);

  final String iso;
  final String nameAr;
  final String nameEn;
  final String dial;

  /// Digits after the dialling code, without the trunk zero.
  final int length;

  String name(bool arabic) => arabic ? nameAr : nameEn;
}

/// Egypt first, then the neighbours people actually call, then the usual
/// destinations. A short honest list beats a 200-row wheel nobody scrolls.
const List<PhoneCountry> kPhoneCountries = <PhoneCountry>[
  PhoneCountry('EG', 'مصر', 'Egypt', '+20', 10),
  PhoneCountry('SA', 'السعودية', 'Saudi Arabia', '+966', 9),
  PhoneCountry('AE', 'الإمارات', 'UAE', '+971', 9),
  PhoneCountry('KW', 'الكويت', 'Kuwait', '+965', 8),
  PhoneCountry('QA', 'قطر', 'Qatar', '+974', 8),
  PhoneCountry('BH', 'البحرين', 'Bahrain', '+973', 8),
  PhoneCountry('OM', 'عمان', 'Oman', '+968', 8),
  PhoneCountry('JO', 'الأردن', 'Jordan', '+962', 9),
  PhoneCountry('LB', 'لبنان', 'Lebanon', '+961', 8),
  PhoneCountry('PS', 'فلسطين', 'Palestine', '+970', 9),
  PhoneCountry('IQ', 'العراق', 'Iraq', '+964', 10),
  PhoneCountry('SY', 'سوريا', 'Syria', '+963', 9),
  PhoneCountry('YE', 'اليمن', 'Yemen', '+967', 9),
  PhoneCountry('SD', 'السودان', 'Sudan', '+249', 9),
  PhoneCountry('LY', 'ليبيا', 'Libya', '+218', 9),
  PhoneCountry('TN', 'تونس', 'Tunisia', '+216', 8),
  PhoneCountry('DZ', 'الجزائر', 'Algeria', '+213', 9),
  PhoneCountry('MA', 'المغرب', 'Morocco', '+212', 9),
  PhoneCountry('TR', 'تركيا', 'Türkiye', '+90', 10),
  PhoneCountry('US', 'أمريكا', 'United States', '+1', 10),
  PhoneCountry('GB', 'بريطانيا', 'United Kingdom', '+44', 10),
  PhoneCountry('DE', 'ألمانيا', 'Germany', '+49', 10),
  PhoneCountry('FR', 'فرنسا', 'France', '+33', 9),
  PhoneCountry('NL', 'هولندا', 'Netherlands', '+31', 9),
];

PhoneCountry countryForIso(String? iso) => kPhoneCountries.firstWhere(
      (c) => c.iso == (iso ?? '').toUpperCase(),
      orElse: () => kPhoneCountries.first,
    );

/// The number as the database stores it: dialling code plus the national
/// digits, with the trunk zero dropped the way every network expects.
String toE164(PhoneCountry country, String digits) {
  var local = digits.replaceAll(RegExp(r'[^0-9]'), '');
  if (country.dial != '+1') {
    while (local.startsWith('0')) {
      local = local.substring(1);
    }
  }
  if (local.isEmpty) return '';
  return '${country.dial}$local';
}

/// The digits a person reads back, grouped so a long number stays legible.
String formatNational(String digits) {
  final clean = digits.replaceAll(RegExp(r'[^0-9]'), '');
  final buffer = StringBuffer();
  for (var i = 0; i < clean.length; i++) {
    if (i > 0 && i % 3 == 0) buffer.write(' ');
    buffer.write(clean[i]);
  }
  return buffer.toString();
}

/// A phone number entered the way people actually enter one: the country on
/// one side, the number on the other, grouped as it is typed and checked
/// against the length that country really has.
///
/// The dialling code is drawn as its own widget, so "+20" stays in front of
/// the number inside an Arabic form instead of flipping to the end of it.
class PhoneInput extends StatelessWidget {
  const PhoneInput({
    super.key,
    required this.country,
    required this.onCountryChanged,
    required this.controller,
    required this.onChanged,
    this.error,
    this.label = 'رقم الموبايل',
  });

  final PhoneCountry country;
  final ValueChanged<PhoneCountry> onCountryChanged;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? error;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF2F4FA) : const Color(0xFF1B2130);
    final muted = isDark ? const Color(0xFF9AA3B7) : const Color(0xFF5B6478);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final fieldFill =
        isDark ? const Color(0xFF20263A) : const Color(0xFFF6F8FE);
    final fieldLine =
        isDark ? const Color(0xFF2A3147) : const Color(0xFFE6EBF7);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w700, color: muted),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // the dialling code, chosen once and always visible
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: fieldFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: fieldLine),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<PhoneCountry>(
                  value: country,
                  isDense: true,
                  borderRadius: BorderRadius.circular(14),
                  menuMaxHeight: 340,
                  icon: const Icon(Icons.expand_more_rounded, size: 17),
                  items: [
                    for (final c in kPhoneCountries)
                      DropdownMenuItem(
                        value: c,
                        child: Text(
                          '${ltr(c.dial)} · ${c.name(arabic)}',
                          style: TextStyle(fontSize: 12.5, color: ink),
                        ),
                      ),
                  ],
                  onChanged: (c) {
                    if (c != null) onCountryChanged(c);
                  },
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: AlignmentDirectional.centerStart,
                decoration: BoxDecoration(
                  color: fieldFill,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: error != null ? AppColors.lightError : fieldLine),
                ),
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
                    LengthLimitingTextInputFormatter(country.length + 6),
                    _GroupingFormatter(),
                  ],
                  onChanged: (value) =>
                      onChanged(value.replaceAll(RegExp(r'[^0-9]'), '')),
                  style:
                      TextStyle(fontSize: 14, color: ink, letterSpacing: 0.4),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    hintText: formatNational('0' * country.length),
                    hintStyle: TextStyle(fontSize: 13, color: muted),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (error != null)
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

/// Spaces every third digit as the number is typed.
class _GroupingFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final text = formatNational(digits);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
