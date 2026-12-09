import 'package:flutter/widgets.dart';

/// A date the way a person says it, not a ladder of numbers.
///
/// Today and tomorrow are named, the coming week is the weekday, and anything
/// further out is the day and the month in words. A slash date is never shown:
/// 12/12/2026 reads as a different day in half the world.
String friendlyDate(BuildContext context, DateTime when) {
  final arabic = Localizations.localeOf(context).languageCode == 'ar';
  final local = when.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final difference = day.difference(today).inDays;
  final time = '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';

  const arabicDays = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  const englishDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  const arabicMonths = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  const englishMonths = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  if (difference == 0) {
    return arabic ? 'النهاردة · $time' : 'Today · $time';
  }
  if (difference == 1) {
    return arabic ? 'بكرة · $time' : 'Tomorrow · $time';
  }
  if (difference == -1) {
    return arabic ? 'امبارح · $time' : 'Yesterday · $time';
  }
  if (difference > 1 && difference < 7) {
    final name =
        arabic ? arabicDays[local.weekday - 1] : englishDays[local.weekday - 1];
    return '$name · $time';
  }
  final month =
      arabic ? arabicMonths[local.month - 1] : englishMonths[local.month - 1];
  final dayText = arabic ? '${local.day} $month' : '$month ${local.day}';
  if (local.year != now.year) {
    return arabic
        ? '$dayText ${local.year} · $time'
        : '$dayText, ${local.year} · $time';
  }
  return '$dayText · $time';
}
