import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

const List<String> teachingLevels = ['Beginner', 'Medium', 'Advanced'];

/// Only tutors with grade A or B may teach the Advanced level.
bool canTeachLevel(String level, String grade) =>
    level != 'Advanced' || const ['A', 'B'].contains(grade.trim().toUpperCase());

/// What is wrong with the chosen levels and rates, or null when they are fine.
/// [ranges] holds the admin fee range of each level. The grade is checked only
/// when it is known.
String? teachingLevelError(
    Map<String, double?> rates, Map<String, Map<String, dynamic>> ranges,
    {String? grade}) {
  for (final entry in rates.entries) {
    final level = entry.key;
    if (grade != null && !canTeachLevel(level, grade)) {
      return 'You need grade A or B to teach the Advanced level.';
    }
    final range = ranges[level];
    if (range == null) continue; // not loaded: the server still checks it
    final min = num.tryParse('${range['min_hourly_rate'] ?? ''}');
    final max = num.tryParse('${range['max_hourly_rate'] ?? ''}');
    if (min == null || max == null) {
      return 'The admin has not set a rate range for the $level level.';
    }
    final rate = entry.value;
    if (rate == null || rate < min || rate > max) {
      return '$level rate must be between Rs. ${num2(min)} and Rs. ${num2(max)}.';
    }
  }
  return null;
}

/// Chooses the level a student wants to learn a subject at.
class LevelSelector extends StatelessWidget {
  const LevelSelector({super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Wrap(spacing: 8, children: [
          for (final level in teachingLevels)
            ChoiceChip(
              label: Text(level),
              selected: level == value,
              onSelected: (_) {
                if (level != value) onChanged(level);
              },
            ),
        ]),
      );
}

/// The levels a tutor teaches one subject at, with the hourly rate of each.
class TutorLevelsScreen extends StatefulWidget {
  const TutorLevelsScreen(
      {super.key,
      required this.courseId,
      required this.courseName,
      this.grade});

  final int courseId;
  final String courseName;
  final String? grade;

  @override
  State<TutorLevelsScreen> createState() => _TutorLevelsScreenState();
}

class _TutorLevelsScreenState extends State<TutorLevelsScreen> {
  final Set<String> _chosen = {};
  final Map<String, TextEditingController> _rates = {
    for (final level in teachingLevels) level: TextEditingController(),
  };
  bool _busy = false;
  Map<String, Map<String, dynamic>> _ranges = {};

  @override
  void dispose() {
    for (final controller in _rates.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final results = await Future.wait([
      AcademicService.get('/api/Tutor/course-rate-range/${widget.courseId}'),
      AcademicService.get('/api/Tutor/my-courses'),
    ]);
    final mine = results[1] as Map;
    _chosen.clear();
    for (final course in rows(mine['course_levels'])) {
      if (course['course_id'] != widget.courseId) continue;
      for (final level in rows(course['levels'])) {
        _chosen.add('${level['level']}');
        _rates['${level['level']}']?.text = num2(level['hourly_rate']);
      }
    }
    final ranges = rows((results[0] as Map)['levels']);
    _ranges = {for (final r in ranges) '${r['level']}': r};
    return ranges;
  }

  Future<void> _save() async {
    if (_chosen.isEmpty) {
      return showAttendanceMessage(context, 'Choose at least one level.', error: true);
    }
    final levels = <Map<String, Object>>[];
    for (final level in teachingLevels.where(_chosen.contains)) {
      final rate = double.tryParse(_rates[level]!.text.trim());
      if (rate == null) {
        return showAttendanceMessage(context, 'Enter the $level hourly rate.', error: true);
      }
      levels.add({'level': level, 'hourlyRate': rate});
    }
    final problem = teachingLevelError({
      for (final item in levels)
        '${item['level']}': item['hourlyRate'] as double,
    }, _ranges, grade: widget.grade);
    if (problem != null) {
      return showAttendanceMessage(context, problem, error: true);
    }
    setState(() => _busy = true);
    final ok = await academicAction(
        context,
        () => AcademicService.put(
            '/api/Tutor/course-levels/${widget.courseId}', {'levels': levels}));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AttendancePage<List<Map<String, dynamic>>>(
        title: 'Teaching Levels',
        load: _load,
        builder: (context, ranges) => [
          AttendanceTitle(widget.courseName),
          const AttendanceNote('New rates apply to new bookings only.'),
          for (final range in ranges)
            AttendanceCard(children: [
              AttendanceCheckRow(
                label: '${range['level']}',
                note: range['min_hourly_rate'] == null
                    ? 'The admin has not set a fee range.'
                    : 'Rs. ${num2(range['min_hourly_rate'])} - ${num2(range['max_hourly_rate'])}',
                checked: _chosen.contains(range['level']),
                onTap: () => setState(() {
                  final level = '${range['level']}';
                  if (!_chosen.remove(level)) _chosen.add(level);
                }),
              ),
              if (_chosen.contains(range['level']))
                TextField(
                  controller: _rates['${range['level']}'],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: attendanceInput('${range['level']} hourly rate'),
                ),
            ]),
          AttendanceButton(title: 'Save Levels', busy: _busy, onPressed: _save),
        ],
      );
}

/// Admin: the hourly fee ranges of the Medium and Advanced levels of a subject.
/// The Beginner range is the one on the subject itself.
/// The levels and rates chosen while adding a subject. A level is ticked when
/// [values] has it; the text is its hourly rate.
class LevelRateFields extends StatefulWidget {
  const LevelRateFields(
      {super.key,
      required this.courseId,
      required this.values,
      this.grade,
      this.ranges});

  final int courseId;
  final Map<String, String> values;
  final String? grade;

  /// Filled with the admin fee ranges once they load, for validation.
  final Map<String, Map<String, dynamic>>? ranges;

  @override
  State<LevelRateFields> createState() => _LevelRateFieldsState();
}

class _LevelRateFieldsState extends State<LevelRateFields> {
  late final Future<dynamic> _ranges =
      AcademicService.get('/api/Tutor/course-rate-range/${widget.courseId}');

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
        future: _ranges,
        builder: (context, snapshot) {
          final data = snapshot.data;
          final ranges = {
            if (data is Map)
              for (final r in rows(data['levels'])) r['level']: r,
          };
          for (final entry in ranges.entries) {
            widget.ranges?['${entry.key}'] = entry.value;
          }
          bool allowed(String level) =>
              widget.grade == null || canTeachLevel(level, widget.grade!);
          return Column(children: [
            for (final level in teachingLevels) ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(level),
                subtitle: !allowed(level)
                    ? const Text('Needs grade A or B')
                    : ranges[level]?['min_hourly_rate'] == null
                    ? null
                    : Text('Rs. ${num2(ranges[level]!['min_hourly_rate'])} - '
                        '${num2(ranges[level]!['max_hourly_rate'])}'),
                value: widget.values.containsKey(level),
                // A ticked level can always be unticked.
                onChanged: !allowed(level) && !widget.values.containsKey(level)
                    ? null
                    : (on) => setState(() => on == true
                        ? widget.values[level] = ''
                        : widget.values.remove(level)),
              ),
              if (widget.values.containsKey(level))
                TextFormField(
                  initialValue: widget.values[level],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: attendanceInput('$level hourly rate'),
                  onChanged: (text) => widget.values[level] = text,
                ),
            ],
          ]);
        },
      );
}
