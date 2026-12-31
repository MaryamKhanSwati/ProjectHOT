import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/limits.dart';

// The numbers the Admin can change.

const _sections = <(String, List<(String, String, String?)>)>[
  (
    'LT rooms and study groups',
    [
      (
        'tutorsPerLtRoom',
        'Maximum tutors in one LT room',
        'Used by every room, for Non-Visiting classes.'
      ),
      (
        'studentsPerGroup',
        "Maximum students in one tutor's study group",
        'New and open groups use it. Nobody is removed.'
      ),
    ]
  ),
  (
    'Attendance',
    [
      (
        'attendanceAutoAcceptDays',
        'Days before attendance is accepted automatically',
        'When the student does not answer.'
      ),
    ]
  ),
  (
    'Extended radius',
    [
      ('maxRadiusKm', 'Maximum radius a tutor can set (KM)', null),
      (
        'extendedFeeMultiplier',
        'Fee multiplier in the extended radius',
        '2 means double fee. New bookings only.'
      ),
    ]
  ),
  (
    'Quiz and reminders',
    [
      (
        'quizPassPercentage',
        'Final quiz pass percentage',
        'Published quizzes keep their own pass mark.'
      ),
      ('reminderLeadMinutes', 'Class reminder (minutes before class)', null),
    ]
  ),
];

class AdminSettings extends StatelessWidget {
  const AdminSettings({super.key});

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: 'Settings',
        load: () async => Map<String, dynamic>.from(
            await AcademicService.get('/api/Admin/settings') as Map),
        builder: (context, data, reload, loading) => [
          _Form(key: ValueKey('$data'), saved: data, onSaved: reload),
        ],
      );
}

class _Form extends StatefulWidget {
  const _Form({super.key, required this.saved, required this.onSaved});

  final Map<String, dynamic> saved;
  final Future<void> Function() onSaved;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late final Map<String, TextEditingController> _fields = {
    for (final (_, fields) in _sections)
      for (final (key, _, _) in fields)
        key: TextEditingController(text: '${widget.saved[key] ?? ''}'),
  };
  bool _busy = false;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final body = <String, num>{};
    for (final (_, fields) in _sections) {
      for (final (key, label, _) in fields) {
        final number = num.tryParse(_fields[key]!.text.trim());
        if (number == null || number <= 0) {
          return showNotice(context, 'Check the values',
              '$label: enter a number greater than 0.');
        }
        body[key] = number;
      }
    }
    setState(() => _busy = true);
    try {
      final result = await AcademicService.put('/api/Admin/settings', body);
      await loadLimits();
      if (!mounted) return;
      await showNotice(context, 'Saved',
          '${result is Map ? result['message'] : 'Settings saved.'}');
      await widget.onSaved();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not saved', '$error');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (title, fields) in _sections)
            AttendanceCard(children: [
              AttendanceTitle(title),
              for (final (key, label, note) in fields) ...[
                RefInput(
                  label: label,
                  controller: _fields[key]!,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
                if (note != null) AttendanceNote(note),
              ],
            ]),
          AttendanceButton(
              title: 'Save settings', busy: _busy, onPressed: _save),
        ],
      );
}
