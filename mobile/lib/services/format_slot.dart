/// Display form of a weekly slot: "Tue. 8:00-9:00 am".
/// Stored values stay as they are; anything unreadable is shown unchanged.
library;

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
final _range = RegExp(
    r'^(\d{1,2}):(\d{2})\s*(am|pm)?\s*[-–—]\s*(\d{1,2}):(\d{2})\s*(am|pm)?$',
    caseSensitive: false);

String formatDay(Object? day) {
  final text = '${day ?? ''}'.trim();
  for (final short in _days) {
    if (text.toLowerCase().startsWith(short.toLowerCase())) return '$short.';
  }
  return text;
}

String formatTime(Object? time) {
  final text = '${time ?? ''}'.trim();
  final m = _range.firstMatch(text);
  if (m == null) return text;
  final half = (m[6] ?? m[3] ?? '').toLowerCase();
  final range = '${int.parse(m[1]!)}:${m[2]}-${int.parse(m[4]!)}:${m[5]}';
  return half.isEmpty ? range : '$range $half';
}

String formatSlot(Object? day, Object? time) =>
    '${formatDay(day)} ${formatTime(time)}'.trim();
