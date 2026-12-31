import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart' show confirmAcademic;
import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/StudentTutorReplacement.dart';
import 'package:house_of_tutor/services/academic_service.dart';

// Restricted courses on the tutor's home and, for affected students, the
// stay-or-replace choice. They show nothing when there is nothing to say or it
// cannot be loaded, so the screen always works.

String untilText(dynamic endAt) {
  final date = DateTime.tryParse('${endAt ?? ''}')?.toLocal();
  return date == null
      ? 'until the Admin restores it'
      : 'until ${niceDate(toApiDate(date))}';
}

class TutorRestrictionCards extends StatelessWidget {
  const TutorRestrictionCards({super.key});

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: RefLoad<List<Map<String, dynamic>>>(
          load: () async =>
              maps(await AcademicService.get('/api/Tutor/restrictions')),
          builder: (context, data, error, loading, reload) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in data ?? const <Map<String, dynamic>>[])
                _TutorRestriction(
                  key: ValueKey(item['restrictionId']),
                  item: item,
                  onSent: reload,
                ),
            ],
          ),
        ),
      );
}

class _TutorRestriction extends StatefulWidget {
  const _TutorRestriction(
      {super.key, required this.item, required this.onSent});

  final Map<String, dynamic> item;
  final Future<void> Function() onSent;

  @override
  State<_TutorRestriction> createState() => _TutorRestrictionState();
}

class _TutorRestrictionState extends State<_TutorRestriction> {
  final _message = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _message.text.trim();
    if (message.isEmpty) {
      return showNotice(context, 'Message needed',
          'Tell the Admin why the course should be restored.');
    }
    setState(() => _busy = true);
    try {
      final result = await AcademicService.post(
          '/api/Tutor/restrictions/${widget.item['restrictionId']}/restoration-request',
          {'message': message});
      if (!mounted) return;
      _message.clear();
      await showNotice(context, 'Course restoration',
          '${result is Map ? result['message'] : 'Sent.'}');
      await widget.onSent();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not sent', '$error');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final who = item['type'] == 'Automatic'
        ? 'Restricted automatically'
        : 'Restricted by the Admin';
    return AttendanceCard(children: [
      AttendanceTitle('${item['courseName']} is restricted'),
      AttendanceNote('$who ${untilText(item['endAt'])}.'),
      AttendanceNote('Reason: ${item['reason']}'),
      const AttendanceNote(
          'No new bookings for this course. Your other courses and existing classes continue.'),
      if (item['requestReply'] != null)
        AttendanceNote('Admin: ${item['requestReply']}'),
      if (item['requestStatus'] == 'Pending')
        const AttendanceNote(
            'Your restoration request is waiting for the Admin.')
      else ...[
        RefInput(
          label: item['requestStatus'] == 'MoreInfo'
              ? 'Your answer'
              : 'Request course restoration',
          controller: _message,
          multiline: true,
          maxLength: 1000,
          placeholder: 'Explain what has changed',
        ),
        AttendanceButton(
            title: 'Send to Admin',
            outlined: true,
            busy: _busy,
            onPressed: _send),
      ],
    ]);
  }
}

class StudentRestrictionCards extends StatelessWidget {
  const StudentRestrictionCards({super.key});

  Future<void> _stay(BuildContext context, Map<String, dynamic> item,
      Future<void> Function() reload) async {
    if (!await confirmAcademic(
            context,
            'Stay with the same tutor?',
            'Your existing ${item['courseName']} classes continue. New bookings '
                'with ${item['tutorName']} for this course are blocked.') ||
        !context.mounted) {
      return;
    }
    try {
      final result = await AcademicService.post(
          '/api/Student/course-restrictions/${item['restrictionId']}/stay');
      if (context.mounted) {
        await showNotice(context, 'Saved',
            '${result is Map ? result['message'] : 'Saved.'}');
      }
      await reload();
    } catch (error) {
      if (context.mounted) await showNotice(context, 'Not saved', '$error');
    }
  }

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: RefLoad<List<Map<String, dynamic>>>(
          load: () async => maps(
              await AcademicService.get('/api/Student/course-restrictions')),
          builder: (context, data, error, loading, reload) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in data ?? const <Map<String, dynamic>>[])
                AttendanceCard(children: [
                  AttendanceTitle(
                      "${item['tutorName']}'s ${item['courseName']} is restricted"),
                  AttendanceNote(
                      'Because of ${item['cause']}, ${item['courseName']} of '
                      '${item['tutorName']} is blocked for new bookings. Do you '
                      'want to replace your tutor or stay with the same tutor?'),
                  AttendanceButton(
                    title: 'Stay with same tutor',
                    outlined: true,
                    onPressed: () => _stay(context, item, reload),
                  ),
                  AttendanceButton(
                    title: 'Replace tutor',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RequestTutorReplacementScreen(
                          preselectedTutorId: item['tutorId'] as int?,
                          preselectedCourseId: item['courseId'] as int?,
                          preselectedTutorName: '${item['tutorName']}',
                          preselectedCourseName: '${item['courseName']}',
                        ),
                      ),
                    ),
                  ),
                ]),
            ],
          ),
        ),
      );
}
