import 'package:flutter/material.dart';
import 'package:house_of_tutor/ScheduleUi.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/attendance_service.dart'
    show AttendanceService;

// Shows students when a tutor is unavailable (dates and times only, never
// the reason).

class _Cached {
  _Cached(this.at, this.rows);

  final DateTime at;
  final Future<List<Map<String, dynamic>>> rows;
  List<Map<String, dynamic>> loaded = const [];
}

final Map<int, _Cached> _cache = {};

/// For tests.
@visibleForTesting
void clearTutorLeaveCache() => _cache.clear();

/// The tutor's current and coming leave, remembered for 30 seconds. Cards
/// that ask at the same time share one request.
Future<List<Map<String, dynamic>>> loadTutorLeaves(int tutorId) {
  final known = _cache[tutorId];
  if (known != null &&
      DateTime.now().difference(known.at) < const Duration(seconds: 30)) {
    return known.rows;
  }
  late final _Cached entry;
  Future<List<Map<String, dynamic>>> fetch() async {
    try {
      final body = await AttendanceService.read(
          ApiClient.get('/api/Student/tutor-leaves?tutorIds=$tutorId'));
      return entry.loaded = [
        for (final row in body as List? ?? const [])
          Map<String, dynamic>.from(row as Map),
      ];
    } catch (_) {
      // The box is extra information; ask again next time.
      _cache.remove(tutorId);
      return known?.loaded ?? const [];
    }
  }

  entry = _Cached(DateTime.now(), fetch());
  entry.loaded = known?.loaded ?? const [];
  _cache[tutorId] = entry;
  return entry.rows;
}

/// "5:00-6:00 pm" -> [1020, 1080] in minutes; null when it cannot be read.
List<int>? _minutes(String? text) {
  final m = RegExp(
    r'(\d{1,2}):(\d{2})\s*([ap]m)?\s*-\s*(\d{1,2}):(\d{2})\s*([ap]m)',
    caseSensitive: false,
  ).firstMatch(text ?? '');
  if (m == null) return null;
  int at(String hour, String minute, String half) =>
      ((int.parse(hour) % 12) + (half.toLowerCase() == 'pm' ? 12 : 0)) * 60 +
      int.parse(minute);
  final end = at(m[4]!, m[5]!, m[6]!);
  var start = at(m[1]!, m[2]!, m[3] ?? m[6]!);
  if (m[3] == null && start >= end) start -= 720;
  return [start, end];
}

int _clock(Object? value) {
  final text = '$value';
  return int.parse(text.substring(0, 2)) * 60 +
      int.parse(text.substring(3, 5));
}

bool _crosses(Map<String, dynamic> leave, String? time) {
  final slot = _minutes(time);
  return leave['startTime'] == null ||
      slot == null ||
      (slot[0] < _clock(leave['endTime']) &&
          _clock(leave['startTime']) < slot[1]);
}

bool _sameDay(Object? a, String? b) {
  String key(Object? value) {
    final text = '${value ?? ''}'.trim().toLowerCase();
    return text.length > 3 ? text.substring(0, 3) : text;
  }

  return key(a) == key(b);
}

/// True when a weekly day off covers this slot.
bool weeklyOffCovers(
  List<Map<String, dynamic>> leaves,
  String? day,
  String? time,
) =>
    leaves.any((l) =>
        l['weekDay'] != null &&
        _sameDay(l['weekDay'], day) &&
        _crosses(l, time));

/// The same, from what has already been loaded for the tutor.
bool isWeeklyDayOff(int? tutorId, String? day, String? time) =>
    weeklyOffCovers(_cache[tutorId]?.loaded ?? const [], day, time);

/// Does a holiday (not a weekly day off) fall on this weekday and time?
bool holidayMovesAClass(
  Map<String, dynamic> leave,
  String? day,
  String? time,
) {
  if (leave['weekDay'] != null || !_crosses(leave, time)) return false;
  final start = DateTime.tryParse('${leave['startDate']}');
  final end = DateTime.tryParse('${leave['endDate']}');
  if (start == null || end == null) return false;
  for (var i = 0; i < 7; i++) {
    final next = DateTime(start.year, start.month, start.day + i);
    if (next.isAfter(end)) return false;
    if (_sameDay(weekdayName(next), day)) return true;
  }
  return false;
}

String _describe(Map<String, dynamic> leave) {
  final hours = leave['startTime'] == null
      ? ''
      : ', ${scheduleTime(leave['startTime'])} – '
          '${scheduleTime(leave['endTime'])}';
  if (leave['weekDay'] != null) return 'Every ${leave['weekDay']}$hours';
  final start = niceDate('${leave['startDate']}');
  return leave['startDate'] == leave['endDate']
      ? '$start$hours'
      : '$start to ${niceDate('${leave['endDate']}')}$hours';
}

/// With [day] and [time] it describes that slot; without them it lists all of
/// the tutor's leave. Takes no space when there is nothing to say.
class TutorLeaveInfo extends StatefulWidget {
  const TutorLeaveInfo({
    super.key,
    required this.tutorId,
    this.day,
    this.time,
  });

  final int? tutorId;
  final String? day;
  final String? time;

  @override
  State<TutorLeaveInfo> createState() => _TutorLeaveInfoState();
}

class _TutorLeaveInfoState extends State<TutorLeaveInfo> {
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(TutorLeaveInfo old) {
    super.didUpdateWidget(old);
    if (old.tutorId != widget.tutorId) {
      _rows = const [];
      _load();
    }
  }

  Future<void> _load() async {
    final tutorId = widget.tutorId;
    if (tutorId == null || tutorId <= 0) return;
    final rows = await loadTutorLeaves(tutorId);
    if (mounted && tutorId == widget.tutorId) setState(() => _rows = rows);
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    if (_rows.isEmpty) return const SizedBox.shrink();
    final off = day != null && weeklyOffCovers(_rows, day, widget.time);
    final shown = day == null
        ? _rows
        : _rows.where((l) => holidayMovesAClass(l, day, widget.time)).toList();
    if (!off && shown.isEmpty) return const SizedBox.shrink();

    const line = TextStyle(fontSize: 12, color: Color(0xFF9A3412));
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: off ? const Color(0xFFFEF2F2) : const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: off
            ? const [
                Text("Unavailable: the tutor's weekly day off.",
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB91C1C))),
              ]
            : [
                const Text('Tutor unavailable',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF9A3412))),
                for (final leave in shown.take(4))
                  Text(_describe(leave), style: line),
                if (shown.length > 4)
                  Text('and ${shown.length - 4} more', style: line),
                if (day != null)
                  const Text(
                      'A class on such a date moves to an extra week at the '
                      'end.',
                      style: line),
              ],
      ),
    );
  }
}
