/// Hand-written date formatting, so the app needs no `intl` dependency for
/// the few places that show a date. English month names, like the rest of
/// the UI.
const monthNames = [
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

/// "November 2026" for the month of [month].
String monthTitle(DateTime month) =>
    '${monthNames[month.month - 1]} ${month.year}';

/// "27 October 2026, 19:20" in local time. The API sends UTC; [toLocal]
/// is a no-op for values that are already local.
String formatDateTime(DateTime value) {
  final local = value.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.day} ${monthNames[local.month - 1]} ${local.year}, '
      '${two(local.hour)}:${two(local.minute)}';
}
