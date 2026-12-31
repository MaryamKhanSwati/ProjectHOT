import 'package:flutter/material.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

// ====================================================================
// STUDY TIME AND REMINDERS  (/api/study-plan/preferences)
// ====================================================================

const _days = [
  ('Mon', 'Monday'), ('Tue', 'Tuesday'), ('Wed', 'Wednesday'), //
  ('Thu', 'Thursday'), ('Fri', 'Friday'), ('Sat', 'Saturday'), //
  ('Sun', 'Sunday'),
];
const _reminders = [
  ('remindDaily', 'Daily study tasks', 'Tasks left today and missed tasks'),
  ('remindWeekly', 'Weekly goal', "When last week's goal was missed"),
  ('remindAssessments', 'Upcoming assessments', 'Up to 3 days before'),
  ('remindRevision', 'Topics to revise',
      'Weekly summary of weak and uncovered topics'),
];

String _duration(int minutes) {
  if (minutes < 60) return '$minutes minutes';
  final hours = minutes % 60 == 0 ? '${minutes ~/ 60}' : '${minutes / 60}';
  return '$hours hour${minutes == 60 ? '' : 's'}';
}

// Keeps a saved value selectable even if it is not one of the usual choices.
List<AttendanceOption<int>> _choices(List<int> usual, int value) => [
      for (final v in <int>{...usual, value}.toList()..sort())
        AttendanceOption(v, v > 0 ? _duration(v) : 'No goal'),
    ];

class StudyPreferences extends StatelessWidget {
  const StudyPreferences({super.key});

  @override
  Widget build(BuildContext context) => AttendancePage<Map<String, dynamic>>(
        title: 'Study Time & Reminders',
        load: () => getObject('/api/study-plan/preferences'),
        builder: (context, saved) => [_PreferencesForm(saved)],
      );
}

class _PreferencesForm extends StatefulWidget {
  const _PreferencesForm(this.saved);

  final Map<String, dynamic> saved;

  @override
  State<_PreferencesForm> createState() => _PreferencesFormState();
}

class _PreferencesFormState extends State<_PreferencesForm>
    with AutomaticKeepAliveClientMixin {
  late final Map<String, dynamic> _form = {...widget.saved};
  bool _busy = false;

  @override
  bool get wantKeepAlive => true;

  void _set(String key, Object? value) => setState(() => _form[key] = value);

  Future<void> _pickTime() async {
    final parts = '${_form['preferredTime'] ?? ''}'.split(':');
    final initial = parts.length > 1
        ? TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 0,
            minute: int.tryParse(parts[1]) ?? 0)
        : TimeOfDay.now();
    final picked =
        await showTimePicker(context: context, initialTime: initial);
    if (picked != null && mounted) {
      _set('preferredTime', toApiTime(picked.hour, picked.minute));
    }
  }

  Future<void> _save(int goal) async {
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final ok = await runFeatureAction(
      context,
      () => AcademicService.put('/api/study-plan/preferences',
          {..._form, 'weeklyGoalMinutes': goal}),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final daily = _form['dailyMinutes'] as int;
    final days = texts(_form['studyDays']);
    final most = daily * days.length;
    final wanted = _form['weeklyGoalMinutes'] as int;
    final goal = wanted < most ? wanted : most;
    final time = _form['preferredTime'] as String?;
    final target = _form['targetDate'] as String?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AttendanceDropdown<int>(
          label: 'Study time each day',
          placeholder: '',
          selected: [daily],
          onChanged: (v) => _set('dailyMinutes', v.first),
          options: _choices([30, 45, 60, 90, 120, 150, 180, 240], daily),
        ),
        AttendanceDropdown<String>(
          label: 'Study days',
          multiple: true,
          placeholder: 'Choose days',
          selected: days,
          onChanged: (v) => _set('studyDays', v),
          options: [
            for (final (value, label) in _days) AttendanceOption(value, label),
          ],
        ),
        AttendanceField(
          label: 'Preferred study time (reminders are sent after this)',
          value: time == null ? null : niceTime(time),
          placeholder: 'Select',
          icon: Icons.schedule,
          onTap: _pickTime,
        ),
        AttendanceDropdown<int>(
          label: 'Weekly learning goal',
          placeholder: '',
          selected: [goal],
          onChanged: (v) => _set('weeklyGoalMinutes', v.first),
          options: _choices([
            for (final v in [0, 60, 120, 180, 300, 420, 600, 900])
              if (v <= most) v
          ], goal),
        ),
        AttendanceNote('At most $most minutes with this study time.'),
        const SizedBox(height: 10),
        FeatureDateField(
          label: 'Finish my topics by (optional)',
          value: target,
          firstDate: DateTime.now().add(const Duration(days: 1)),
          onChanged: (v) => _set('targetDate', v),
        ),
        if (target != null)
          AttendanceButton(
            title: 'Clear target date',
            outlined: true,
            onPressed: () => _set('targetDate', null),
          ),
        const AttendanceSection('Reminders (at most one a day)'),
        for (final (key, label, note) in _reminders)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: Colors.white,
            activeTrackColor: attendancePrimary,
            title: Text(label,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: attendanceText)),
            subtitle: AttendanceNote(note),
            value: _form[key] == true,
            onChanged: (v) => _set(key, v),
          ),
        AttendanceButton(
          title: 'Save',
          busy: _busy,
          onPressed: days.isEmpty ? null : () => _save(goal),
        ),
      ],
    );
  }
}
