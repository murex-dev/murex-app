/// Small date/time helpers. Kept dependency-free and locale-neutral
/// (plain day/month/year) so they work before any l10n is loaded.

/// Formats [date] as `d/m/yyyy` (e.g. 7/12/2026). Returns '' for null.
String formatShortDate(DateTime? date) {
  if (date == null) return '';
  return '${date.day}/${date.month}/${date.year}';
}

/// Short relative time: 'now', '5m', '3h', '2d', or a short date when
/// older than a week. Never throws on null.
String relativeTime(DateTime? date, {DateTime? now}) {
  if (date == null) return '';
  final current = now ?? DateTime.now();
  final diff = current.difference(date);
  if (diff.inMinutes < 1) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  return formatShortDate(date);
}
