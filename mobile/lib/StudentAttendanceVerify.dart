import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:house_of_tutor/Punctuality.dart';
import 'package:house_of_tutor/AttendanceHistory.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/TutorIndividualAttendance.dart'
    show attendanceTopics, verificationBadge;
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

/// The student accepts or rejects the attendance a tutor recorded.
class StudentAttendanceVerify extends StatefulWidget {
  const StudentAttendanceVerify({super.key, this.attendanceId});

  /// The record a notification was about. It is listed first and outlined.
  final int? attendanceId;

  @override
  State<StudentAttendanceVerify> createState() => _StudentAttendanceVerifyState();
}

class _StudentAttendanceVerifyState extends State<StudentAttendanceVerify> {
  final _page = GlobalKey<AttendancePageState<List<Map<String, dynamic>>>>();
  bool _busy = false;
  final Map<String, bool> _satisfied = {};
  int _decided = 0;

  String _key(Map<String, dynamic> r) => '${r['kind']}-${r['attendanceId']}';

  bool _isNotified(Map<String, dynamic> r) =>
      widget.attendanceId != null &&
      r['canVerify'] == true &&
      '${r['attendanceId']}' == '${widget.attendanceId}';

  Future<void> _reply(Map<String, dynamic> record, String decision) async {
    if (_busy) return;
    final satisfied = _satisfied[_key(record)];
    if (decision == 'Accepted' &&
        needsSatisfaction(record) &&
        satisfied == null) {
      return showNotice(context, 'One question first', satisfactionNeeded);
    }
    String? reason;
    if (decision == 'Rejected') {
      reason = await askReason(context,
          title: 'Why is this attendance wrong?', action: 'Reject', max: 500);
      if (reason == null || !mounted) return;
    }
    setState(() => _busy = true);
    await academicAction(
      context,
      () => AcademicService.put(
          '/api/Attendance/student/attendance/${record['kind']}/${record['attendanceId']}/verify',
          {
            'decision': decision,
            'reason': reason,
            if (satisfied != null) 'satisfied': satisfied,
          }),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _decided++;
    });
    _page.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => AttendancePage<List<Map<String, dynamic>>>(
        key: _page,
        title: 'Verify Attendance',
        load: () async {
          final all =
              rows(await AcademicService.get('/api/Attendance/student/attendance/history'));
          final waiting = all.where((r) => r['canVerify'] == true);
          return [
            ...waiting.where(_isNotified),
            ...waiting.where((r) => !_isNotified(r)),
            ...all.where((r) => r['canVerify'] != true),
          ];
        },
        builder: (context, records) => [
          if (records.isEmpty) const AttendanceEmpty('No attendance records yet.'),
          AttendanceButton(
              title: 'See my attendance history',
              outlined: true,
              onPressed: () => openAttendancePage(context,
                  const AttendanceHistory(role: AttendanceRole.student))),
          if (records.any((r) => r['canVerify'] == true))
            AttendanceSection(
                '${records.where((r) => r['canVerify'] == true).length} submission(s) need your decision'),
          for (final r in records)
            AttendanceCard(
              key: _isNotified(r) ? const ValueKey('notified-record') : null,
              borderColor:
                  _isNotified(r) ? const Color(0xFF1E8E7E) : attendanceBorder,
              children: [
              AttendanceTitle('${r['courseTitle']}'),
              AttendanceNote('${r['tutorName']} · ${r['groupName'] ?? 'One-to-one'}'),
              AttendanceNote(
                  '${niceDate('${r['classDate']}')}, ${niceTimeRange('${r['startTime']}', '${r['endTime']}')}'),
              AttendanceNote('Topics: ${attendanceTopics(r['topics'])}'),
              AttendanceNote('You: ${r['attendanceStatus']}'
                  '${r['tutorStatus'] == null ? '' : ' · Tutor: ${r['tutorStatus']}'}'),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                AttendanceBadge(status: '${r['attendanceStatus']}'),
                if (r['canVerify'] != true) verificationBadge(r['verificationStatus']),
              ]),
              if (r['remarks'] != null)
                AttendanceNote('Remarks: ${r['remarks']}'),
              TimingLine(r),
              if (r['canVerify'] == true && needsSatisfaction(r))
                SatisfiedQuestion(
                  value: _satisfied[_key(r)],
                  onChanged: (value) =>
                      setState(() => _satisfied[_key(r)] = value),
                ),
              if (r['rejectionReason'] != null)
                AttendanceNote('Your reason: ${r['rejectionReason']}'),
              TextButton(
                onPressed: () => openAttendancePage(
                    context,
                    AttendanceRecordDetail(
                      role: AttendanceRole.student,
                      kind: '${r['kind']}',
                      attendanceId: (r['attendanceId'] as num).toInt(),
                    )),
                child: const Text('View full details'),
              ),
              if (r['canVerify'] == true) ...[
                AttendanceButton(
                    title: 'Accept', busy: _busy, onPressed: () => _reply(r, 'Accepted')),
                AttendanceButton(
                    title: 'Reject',
                    outlined: true,
                    danger: true,
                    onPressed: () => _reply(r, 'Rejected')),
              ],
            ]),
          FeeChoices(refreshKey: _decided),
        ],
      );
}
