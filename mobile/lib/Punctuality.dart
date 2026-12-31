import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart' show confirmAcademic;
import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

// Arrival times, late classes and the fee choice that follows them.

const Map<String, String> incidentTypes = {
  'Absent': 'Did not come',
  'Late': 'Came late',
  'LeftEarly': 'Left early',
};

const Map<String, String> incidentStatuses = {
  'Reported': 'Waiting for the tutor',
  'Disputed': 'Disputed, Admin decides',
  'Verified': 'Confirmed',
  'Dismissed': 'Dismissed',
};

/// "Rs 1,050"
String money(dynamic value) {
  final whole = (num.tryParse('${value ?? 0}') ?? 0).round().toString();
  return 'Rs ${whole.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}';
}

/// "Fri, 1 Jan 2027, 9:00 AM" style line of a class.
String classMoment(dynamic date, dynamic start, [dynamic end]) =>
    '${niceDate('${date ?? ''}')}, ${niceTime('${start ?? ''}')}'
    '${end == null ? '' : ' – ${niceTime('$end')}'}';

String _clock(dynamic value) {
  final text = '${value ?? ''}';
  return text.length < 16 ? '' : niceTime(text.substring(11, 16));
}

/// The student is asked only when the tutor was late.
bool needsSatisfaction(Map<String, dynamic> record) =>
    (num.tryParse('${record['missingMinutes']}') ?? 0) > 0 ||
    record['timeInQuestion'] == true;

const String satisfactionNeeded =
    'Your tutor was late. Say whether you were satisfied with the class.';

/// When the tutor arrived, and how much of the class was missed.
class TimingLine extends StatelessWidget {
  const TimingLine(this.record, {super.key});

  final Map<String, dynamic> record;

  @override
  Widget build(BuildContext context) {
    final missing = num.tryParse('${record['missingMinutes']}') ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (record['arrivedAt'] != null)
          AttendanceNote('Tutor arrived ${_clock(record['arrivedAt'])}'
              '${record['endedAt'] != null ? ', ended ${_clock(record['endedAt'])}' : ''}'),
        if (missing > 0)
          AttendanceNote('$missing minute(s) of the class were missed.'),
        if (record['timeInQuestion'] == true)
          const AttendanceNote(
              'The length of this class is still being checked.'),
      ],
    );
  }
}

/// Asked before a late class is accepted.
class SatisfiedQuestion extends StatelessWidget {
  const SatisfiedQuestion(
      {super.key, required this.value, required this.onChanged});

  final bool? value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AttendanceNote('Were you satisfied with the class?'),
          AttendanceTabs(
            options: const ['Yes', 'No'],
            value: value == null ? '' : (value! ? 'Yes' : 'No'),
            onChanged: (choice) => onChanged(choice == 'Yes'),
          ),
          if (value == true)
            const AttendanceNote(
                'Whoever pays then chooses Full Pay or Fee Adjustment.'),
          if (value == false)
            const AttendanceNote(
                'Only the time actually taught is charged. You can also send feedback or a complaint.'),
        ],
      );
}

/// Late classes of the student, or of the parent's children. Shows nothing when
/// there are none.
class FeeChoices extends StatefulWidget {
  const FeeChoices(
      {super.key, this.showSettled = false, this.refreshKey, this.onChanged});

  final bool showSettled;
  final Object? refreshKey;
  final Future<void> Function()? onChanged;

  @override
  State<FeeChoices> createState() => _FeeChoicesState();
}

class _FeeChoicesState extends State<FeeChoices> {
  dynamic _busyId;

  Future<void> _choose(Map<String, dynamic> item, String choice, String label,
      dynamic amount, Future<void> Function() reload) async {
    final yes = await confirmAcademic(context, '$label?',
        'You will pay ${money(amount)} for this class. This cannot be changed.');
    if (!yes || !mounted) return;
    setState(() => _busyId = item['choiceId']);
    try {
      final result = await AcademicService.put(
          '/api/TutorPerformance/fee-choices/${item['choiceId']}',
          {'choice': choice});
      if (mounted) {
        await showNotice(context, 'Saved',
            '${result is Map ? result['message'] : 'Saved.'}');
      }
      await widget.onChanged?.call();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not saved', '$error');
    }
    if (mounted) setState(() => _busyId = null);
    await reload();
  }

  Widget _card(Map<String, dynamic> item, Future<void> Function() reload) {
    final settled = item['choice'] == null
        ? null
        : '${item['choice'] == 'Full' ? 'Full Pay' : 'Fee Adjustment'}: '
            '${money(item['payableAmount'])}'
            '${item['settledBy'] == 'Payer' ? '' : ' (applied automatically)'}';
    final waiting = item['timeInQuestion'] == true
        ? 'The length of this class is still being checked.'
        : item['dueBy'] == null
            ? 'Waiting for the attendance to be confirmed.'
            : item['parentPays'] == true
                ? 'Your parent chooses how this class is paid.'
                : 'Waiting for a decision.';
    final busy = _busyId == item['choiceId'];
    return AttendanceCard(children: [
      AttendanceTitle('${item['tutorName']} was late'),
      AttendanceNote(
          '${item['studentName']} · ${classMoment(item['classDate'], item['startTime'])}'),
      AttendanceNote(
          'Taught ${item['taughtMinutes']} of ${item['scheduledMinutes']} minutes '
          '(${item['missingMinutes']} missed)'),
      AttendanceNote('Original fee: ${money(item['fullAmount'])}'),
      AttendanceNote('Adjustment: - ${money(item['deduction'])}'),
      AttendanceNote('Adjusted fee: ${money(item['adjustedAmount'])}'),
      if (settled != null)
        AttendanceSection(settled)
      else if (item['canChoose'] == true) ...[
        AttendanceNote(
            'Choose by ${'${item['dueBy']}'.split('T').first}, or the adjusted fee applies.'),
        AttendanceButton(
          title: 'Full Pay ${money(item['fullAmount'])}',
          outlined: true,
          busy: busy,
          onPressed: () =>
              _choose(item, 'Full', 'Full Pay', item['fullAmount'], reload),
        ),
        AttendanceButton(
          title: 'Fee Adjustment ${money(item['adjustedAmount'])}',
          busy: busy,
          onPressed: () => _choose(item, 'Adjustment', 'Fee Adjustment',
              item['adjustedAmount'], reload),
        ),
      ] else
        AttendanceNote(waiting),
    ]);
  }

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: RefLoad<List<Map<String, dynamic>>>(
          loadKey: widget.refreshKey,
          load: () async => maps(await AcademicService.get(
              '/api/TutorPerformance/fee-choices')),
          builder: (context, data, error, loading, reload) {
            final items = [
              for (final item in data ?? const <Map<String, dynamic>>[])
                if (widget.showSettled || item['choice'] == null) item
            ];
            if (items.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AttendanceSection('Late class fees'),
                for (final item in items) _card(item, reload),
              ],
            );
          },
        ),
      );
}

/// Student: "my tutor did not come" or "came late", for recent classes.
class ReportTutor extends StatefulWidget {
  const ReportTutor({super.key});

  @override
  State<ReportTutor> createState() => _ReportTutorState();
}

class _ReportTutorState extends State<ReportTutor> {
  final _minutes = TextEditingController();
  final _note = TextEditingController();
  bool _open = false;
  bool _busy = false;
  String? _chosen;
  String? _type;

  @override
  void dispose() {
    _minutes.dispose();
    _note.dispose();
    super.dispose();
  }

  String _key(Map<String, dynamic> c) =>
      '${c['tutorId']}|${c['classDate']}|${c['startTime']}';

  Future<void> _submit(List<Map<String, dynamic>> classes,
      Future<void> Function() reload) async {
    final item = classes.where((c) => _key(c) == _chosen).firstOrNull;
    if (item == null || _type == null) {
      return showNotice(
          context, 'Missing details', 'Select the class and what happened.');
    }
    final minutes = int.tryParse(_minutes.text.trim()) ?? 0;
    if (_type == 'Late' && minutes <= 0) {
      return showNotice(context, 'Missing details', 'Enter the minutes late.');
    }
    final yes = await confirmAcademic(
        context, 'Send this report?', 'Your tutor can accept or dispute it.');
    if (!yes || !mounted) return;
    setState(() => _busy = true);
    try {
      final result = await AcademicService.post(
          '/api/TutorPerformance/student/reports', {
        'tutorId': item['tutorId'],
        'classDate': item['classDate'],
        'startTime': item['startTime'],
        'type': _type,
        'minutes': _type == 'Late' ? minutes : null,
        'note': _note.text.trim(),
      });
      if (!mounted) return;
      setState(() {
        _open = false;
        _chosen = null;
        _type = null;
        _minutes.clear();
        _note.clear();
      });
      await showNotice(context, 'Report sent',
          '${result is Map ? result['message'] : 'Saved.'}');
      await reload();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not sent', '$error');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: RefLoad<List<Map<String, dynamic>>>(
          load: () async => maps(await AcademicService.get(
              '/api/TutorPerformance/student/reportable')),
          builder: (context, classes, error, loading, reload) {
            if (classes == null || classes.isEmpty) {
              return const SizedBox.shrink();
            }
            return AttendanceCard(children: [
              const AttendanceTitle('Tutor did not come or was late?'),
              if (!_open)
                AttendanceButton(
                  title: 'Report a class',
                  outlined: true,
                  onPressed: () => setState(() => _open = true),
                )
              else ...[
                AttendanceDropdown<String>(
                  label: 'Class',
                  placeholder: 'Select the class',
                  selected: [if (_chosen != null) _chosen!],
                  onChanged: (ids) => setState(() => _chosen = ids.first),
                  options: [
                    for (final c in classes)
                      AttendanceOption(
                          _key(c),
                          '${c['courseTitle']} · ${classMoment(c['classDate'], c['startTime'])}',
                          note: '${c['tutorName']}'),
                  ],
                ),
                for (final (value, label) in const [
                  ('Absent', 'Tutor did not come'),
                  ('Late', 'Tutor came late'),
                ])
                  AttendanceButton(
                    title: _type == value ? '✓ $label' : label,
                    outlined: _type != value,
                    onPressed: () => setState(() => _type = value),
                  ),
                if (_type == 'Late')
                  RefInput(
                    label: 'Minutes late',
                    controller: _minutes,
                    keyboardType: TextInputType.number,
                  ),
                RefInput(
                  label: 'Note (optional)',
                  controller: _note,
                  multiline: true,
                  maxLength: 500,
                ),
                AttendanceButton(
                  title: 'Send report',
                  busy: _busy,
                  onPressed: () => _submit(classes, reload),
                ),
                AttendanceButton(
                  title: 'Close',
                  outlined: true,
                  onPressed: () => setState(() => _open = false),
                ),
              ],
            ]);
          },
        ),
      );
}

/// Tutor: arrive and end buttons for today's classes, group and make-up classes
/// included.
class ClassTiming extends StatefulWidget {
  const ClassTiming({super.key});

  @override
  State<ClassTiming> createState() => _ClassTimingState();
}

class _ClassTimingState extends State<ClassTiming> {
  String? _busyKey;

  Future<void> _tap(Map<String, dynamic> item, String action,
      Future<void> Function() reload) async {
    if (action == 'end') {
      final yes = await confirmAcademic(context, 'End this class?',
          'The time now is saved as the end of the class.');
      if (!yes || !mounted) return;
    }
    setState(() => _busyKey = '${item['startTime']}');
    try {
      final result = await AcademicService.post(
          '/api/TutorPerformance/tutor/$action',
          {'startTime': item['startTime']});
      if (mounted) {
        await showNotice(context, 'Saved',
            '${result is Map ? result['message'] : 'Saved.'}');
      }
    } catch (error) {
      if (mounted) await showNotice(context, 'Not saved', '$error');
    }
    if (mounted) setState(() => _busyKey = null);
    await reload();
  }

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: RefLoad<List<Map<String, dynamic>>>(
          load: () async => maps(await AcademicService.get(
              '/api/TutorPerformance/tutor/today')),
          builder: (context, sessions, error, loading, reload) {
            if (error != null && sessions == null) {
              return AttendanceNote('Arrival buttons could not load: $error');
            }
            if (sessions == null || sessions.isEmpty) {
              return const SizedBox.shrink();
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AttendanceSection('Class timing'),
                for (final item in sessions)
                  AttendanceCard(children: [
                    AttendanceTitle('${item['courseTitle']}'),
                    AttendanceNote(
                        '${niceTime('${item['startTime']}')} – ${niceTime('${item['endTime']}')} · '
                        '${(item['students'] as List? ?? const []).join(', ')}'),
                    if (item['arrivedAt'] != null)
                      AttendanceNote('Arrived ${_clock(item['arrivedAt'])}'
                          '${item['endedAt'] != null ? ', ended ${_clock(item['endedAt'])}' : ''}'),
                    if (item['canArrive'] == true)
                      AttendanceButton(
                        title: 'I have arrived',
                        busy: _busyKey == '${item['startTime']}',
                        onPressed: () => _tap(item, 'arrive', reload),
                      ),
                    if (item['canEnd'] == true)
                      AttendanceButton(
                        title: 'End class',
                        outlined: true,
                        busy: _busyKey == '${item['startTime']}',
                        onPressed: () => _tap(item, 'end', reload),
                      ),
                  ]),
              ],
            );
          },
        ),
      );
}
