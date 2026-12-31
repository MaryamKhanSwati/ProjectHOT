import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart' show confirmAcademic;
import 'package:house_of_tutor/AdminMonitoringDetail.dart';
import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:house_of_tutor/Punctuality.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

// Admin: disputed reports, a tutor's performance, and the warning rules.

String _incidentTitle(Map<String, dynamic> i) =>
    '${incidentTypes[i['incidentType']] ?? i['incidentType']}'
    '${i['incidentType'] == 'Absent' ? '' : ' · ${i['minutes']} min'}';

/// Loading and error states of the views below.
Widget _problem(Object? error, Future<void> Function() reload) =>
    error == null
        ? const AttendanceEmpty('Loading...')
        : AttendanceCard(children: [
            AttendanceNote('$error'),
            AttendanceButton(
                title: 'Try again', outlined: true, onPressed: reload),
          ]);

/// Reports waiting for the Admin.
class AdminReports extends StatelessWidget {
  const AdminReports({super.key});

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: RefLoad<List<Map<String, dynamic>>>(
          load: () async => maps(
              await AcademicService.get('/api/Admin/incidents?open=true')),
          builder: (context, data, error, loading, reload) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (data == null)
                _problem(error, reload)
              else if (data.isEmpty)
                const AttendanceEmpty('No reports are waiting.')
              else
                for (final item in data)
                  _Report(
                    key: ValueKey(item['incidentId']),
                    item: item,
                    onSaved: reload,
                  ),
            ],
          ),
        ),
      );
}

class _Report extends StatefulWidget {
  const _Report({super.key, required this.item, required this.onSaved});

  final Map<String, dynamic> item;
  final Future<void> Function() onSaved;

  @override
  State<_Report> createState() => _ReportState();
}

class _ReportState extends State<_Report> {
  final _note = TextEditingController();
  late final _minutes =
      TextEditingController(text: '${widget.item['minutes'] ?? ''}');
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _decide(bool verify) async {
    if (_note.text.trim().isEmpty) {
      return showNotice(context, 'Note needed', 'Write why you decide this.');
    }
    final yes = await confirmAcademic(
        context,
        verify ? 'Confirm this report?' : 'Dismiss this report?',
        'This cannot be undone.');
    if (!yes || !mounted) return;
    setState(() => _busy = true);
    try {
      final result = await AcademicService.put(
          '/api/Admin/incidents/${widget.item['incidentId']}', {
        'verify': verify,
        'note': _note.text.trim(),
        'minutes': verify && widget.item['incidentType'] != 'Absent'
            ? int.tryParse(_minutes.text.trim()) ?? 0
            : null,
      });
      if (!mounted) return;
      await showNotice(context, 'Saved',
          '${result is Map ? result['message'] : 'Saved.'}');
      await widget.onSaved();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not saved', '$error');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return AttendanceCard(children: [
      AttendanceTitle(
          '${item['tutorName']}: ${incidentTypes[item['incidentType']] ?? item['incidentType']}'),
      AttendanceNote(classMoment(
          item['classDate'], item['startTime'], item['endTime'])),
      AttendanceNote(
          '${incidentStatuses[item['status']] ?? item['status']}'
          '${item['reportedByStudent'] == true ? ' · reported by a student' : ''}'),
      if (item['reportNote'] != null)
        AttendanceNote('Student: ${item['reportNote']}'),
      if (item['tutorReply'] != null)
        AttendanceNote('Tutor: ${item['tutorReply']}'),
      if (item['incidentType'] != 'Absent')
        RefInput(
          label: 'Minutes missed',
          controller: _minutes,
          keyboardType: TextInputType.number,
        ),
      RefInput(
        label: 'Decision note',
        controller: _note,
        multiline: true,
        maxLength: 500,
      ),
      AttendanceButton(
        title: 'Confirm report',
        busy: _busy,
        onPressed: () => _decide(true),
      ),
      AttendanceButton(
        title: "Dismiss (not the tutor's fault)",
        outlined: true,
        onPressed: _busy ? null : () => _decide(false),
      ),
    ]);
  }
}

/// One tutor's attendance, teaching quality, warnings and late classes.
class PerformanceView extends StatelessWidget {
  const PerformanceView({super.key, required this.tutorId});

  final int tutorId;

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: RefLoad<Map<String, dynamic>>(
          loadKey: tutorId,
          load: () async => Map<String, dynamic>.from(await AcademicService.get(
              '/api/Admin/performance/$tutorId') as Map),
          builder: (context, data, error, loading, reload) => data == null
              ? _problem(error, reload)
              : _details(context, data),
        ),
      );

  Widget _details(BuildContext context, Map<String, dynamic> data) {
    final p = data['punctuality'] as Map? ?? const {};
    final t = data['teaching'] as Map? ?? const {};
    final monitoring = data['monitoring'] as Map?;
    final warnings = maps(data['warnings']);
    final incidents = maps(data['incidents']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AttendanceCard(children: [
          AttendanceTitle('${data['tutorName']}'),
          AttendanceNote(
              'Account ${data['accountStatus']} · last ${data['windowDays']} days, from ${niceDate('${data['from']}')}'),
          if (monitoring != null)
            AttendanceButton(
              title: 'Open monitoring case (${monitoring['priority']})',
              outlined: true,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => AdminMonitoringDetail(
                      monitoringId: monitoring['monitoringId'] as int))),
            )
          else
            const AttendanceNote('No open monitoring case.'),
          const AttendanceNote(
              'Restrict a course in Restrictions; block by suspending the monitoring case.'),
        ]),
        const AttendanceSection('Attendance and punctuality'),
        AttendanceCard(children: [
          AttendanceNote(
              'Classes scheduled: ${p['scheduledClasses']}, completed: ${p['completedClasses']}'),
          AttendanceNote('Confirmed absences: ${p['verifiedAbsences']}'),
          AttendanceNote(
              'Late arrivals: ${p['lateArrivals']} (average ${p['averageDelayMinutes']} min)'),
          AttendanceNote('Early departures: ${p['earlyDepartures']}'),
          AttendanceNote(
              'Timed minutes taught: ${p['timedTaughtMinutes']} of ${p['timedScheduledMinutes']}'),
          AttendanceNote(
              'Make-ups booked: ${p['makeupsBooked']}, completed: ${p['makeupsCompleted']}'),
        ]),
        const AttendanceSection('Teaching quality'),
        AttendanceCard(children: [
          AttendanceNote(t['feedbackCount'] == 0
              ? 'No topic ratings.'
              : '${t['averageRating']} of 5 from ${t['feedbackCount']} topic rating(s)'),
          AttendanceNote(
              'Low ratings: ${t['negativeCount']} · Upheld complaints: ${t['upheldComplaints']}'),
          for (final r in maps(t['recent']))
            AttendanceNote('• ${r['topicName']}: ${r['rating']}/5'
                '${r['comment'] != null && '${r['comment']}'.isNotEmpty ? ', ${r['comment']}' : ''}'),
        ]),
        AttendanceSection('Warnings (${warnings.length})'),
        if (warnings.isEmpty) const AttendanceEmpty('No warnings.'),
        for (final w in warnings)
          AttendanceCard(children: [
            AttendanceTitle('${w['category']} · stage ${w['stage']}'),
            AttendanceNote('${w['reason']}'),
            AttendanceNote(
                '${niceDate('${w['createdAt']}')} · ${w['status']}'),
          ]),
        AttendanceSection('Late and missed classes (${incidents.length})'),
        for (final i in incidents)
          AttendanceCard(children: [
            AttendanceTitle(_incidentTitle(i)),
            AttendanceNote(
                classMoment(i['classDate'], i['startTime'], i['endTime'])),
            AttendanceNote(
                '${incidentStatuses[i['status']] ?? i['status']}'
                '${i['adminNote'] != null ? ' · ${i['adminNote']}' : ''}'),
          ]),
      ],
    );
  }
}

const List<(String, String)> _rules = [
  ('graceMinutes', 'Minutes late still counted as on time'),
  ('windowDays', 'Days counted'),
  ('responseDays', 'Days to report or answer'),
  ('absenceWarning', 'Absences for a warning'),
  ('absenceOfficial', 'Absences for an official warning and case'),
  ('absenceReview', 'Absences for a High priority case'),
  ('lateWarning', 'Late classes for a warning'),
  ('lateOfficial', 'Late classes for an official warning and case'),
  ('minFeedback', 'Ratings needed before judging teaching'),
  ('minRating', 'Average rating below this warns'),
  ('minComplaints', 'Upheld complaints for a warning'),
  ('improvementDays', 'Days given to improve'),
];

/// The rules of the automatic warnings.
class PerformanceRules extends StatelessWidget {
  const PerformanceRules({super.key});

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: RefLoad<Map<String, dynamic>>(
          load: () async => Map<String, dynamic>.from(await AcademicService.get(
              '/api/Admin/performance-settings') as Map),
          builder: (context, data, error, loading, reload) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AttendanceSection('Tutor warning rules'),
              if (data == null)
                _problem(error, reload)
              else
                _RulesForm(
                    key: ValueKey('$data'), saved: data, onSaved: reload),
            ],
          ),
        ),
      );
}

class _RulesForm extends StatefulWidget {
  const _RulesForm({super.key, required this.saved, required this.onSaved});

  final Map<String, dynamic> saved;
  final Future<void> Function() onSaved;

  @override
  State<_RulesForm> createState() => _RulesFormState();
}

class _RulesFormState extends State<_RulesForm> {
  late final Map<String, TextEditingController> _fields = {
    for (final (key, _) in _rules)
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
    for (final (key, label) in _rules) {
      final number = num.tryParse(_fields[key]!.text.trim());
      if (number == null) {
        return showNotice(
            context, 'Check the values', '$label: enter a number.');
      }
      body[key] = number;
    }
    setState(() => _busy = true);
    try {
      final result = await AcademicService.put(
          '/api/Admin/performance-settings', body);
      if (!mounted) return;
      await showNotice(context, 'Saved',
          '${result is Map ? result['message'] : 'Saved.'}');
      await widget.onSaved();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not saved', '$error');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => AttendanceCard(children: [
        for (final (key, label) in _rules)
          RefInput(
            label: label,
            controller: _fields[key]!,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
          ),
        AttendanceButton(
            title: 'Save warning rules', busy: _busy, onPressed: _save),
      ]);
}

class AdminTutorPerformance extends StatelessWidget {
  const AdminTutorPerformance({super.key, required this.tutorId});

  final int tutorId;

  @override
  Widget build(BuildContext context) => RefPage(
        title: 'Tutor Performance',
        children: [PerformanceView(tutorId: tutorId)],
      );
}
