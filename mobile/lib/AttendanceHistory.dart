import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:house_of_tutor/Punctuality.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/MyFeedbackScreen.dart';
import 'package:house_of_tutor/StudentAttendanceVerify.dart';
import 'package:house_of_tutor/TutorIndividualAttendance.dart'
    show attendanceTopics;
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

// ====================================================================
// ATTENDANCE HISTORY (student, parent, tutor) AND ONE CLASS RECORD
// ====================================================================

String _kindLabel(dynamic kind) => switch ('$kind'.toLowerCase()) {
      'individual' => 'Individual class',
      'makeup' => 'Make-up class',
      _ => 'Group class',
    };

String _classKind(Map<String, dynamic> record) =>
    '${_kindLabel(record['kind'])}'
    '${record['groupName'] == null ? '' : ' · ${record['groupName']}'}';

String _classTime(Map<String, dynamic> record) =>
    '${niceDate('${record['classDate']}')}, '
    '${niceTimeRange('${record['startTime']}', '${record['endTime']}')}';

String _stamp(dynamic value) {
  final text = '$value'.replaceFirst('T', ' ');
  return text.length > 16 ? text.substring(0, 16) : text;
}

AttendanceBadge _verification(dynamic status, {String prefix = ''}) =>
    AttendanceBadge(
      status: switch (status) {
        'Accepted' => 'Present',
        'Rejected' => 'Absent',
        _ => 'Late',
      },
      label: '$prefix$status',
    );

class AttendanceHistory extends StatefulWidget {
  const AttendanceHistory({super.key, required this.role, this.studentId});

  final AttendanceRole role;

  /// The parent's selected child.
  final int? studentId;

  @override
  State<AttendanceHistory> createState() => _AttendanceHistoryState();
}

class _AttendanceHistoryState extends State<AttendanceHistory> {
  static const _tabs = ['All', 'Pending', 'Accepted', 'Rejected'];

  final _page = GlobalKey<AttendancePageState<List<Map<String, dynamic>>>>();
  String _tab = _tabs.first;

  String get _path => switch (widget.role) {
        AttendanceRole.tutor => '/api/Attendance/tutor/attendance/history',
        AttendanceRole.parent =>
          '/api/Attendance/parent/children/${widget.studentId}/attendance/history',
        AttendanceRole.student => '/api/Attendance/student/attendance/history',
      };

  Future<void> _open(Widget page) async {
    await openAttendancePage(context, page);
    _page.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) =>
      AttendancePage<List<Map<String, dynamic>>>(
        key: _page,
        title: widget.role == AttendanceRole.parent
            ? 'Child Attendance'
            : 'Attendance History',
        load: () async => rows(await AcademicService.get(_path)),
        builder: (context, records) {
          final shown = _tab == 'All'
              ? records
              : records.where((r) => r['verificationStatus'] == _tab).toList();
          final pending = records
              .where((r) => r['verificationStatus'] == 'Pending')
              .length;

          return [
            if (widget.role == AttendanceRole.student && pending > 0)
              AttendanceCard(
                onTap: () => _open(const StudentAttendanceVerify()),
                children: [
                  AttendanceTitle('$pending submission(s) waiting for you'),
                  const AttendanceNote(
                      'Tap to review the attendance your tutor submitted.'),
                ],
              ),
            if (widget.role == AttendanceRole.student) const ReportTutor(),
            AttendanceTabs(
              options: _tabs,
              value: _tab,
              onChanged: (tab) => setState(() => _tab = tab),
            ),
            if (shown.isEmpty)
              AttendanceEmpty(_tab == 'All'
                  ? 'No attendance recorded yet.'
                  : 'No ${_tab.toLowerCase()} attendance.'),
            for (final r in shown)
              AttendanceCard(
                onTap: () => _open(AttendanceRecordDetail(
                  role: widget.role,
                  kind: '${r['kind']}',
                  attendanceId: (r['attendanceId'] as num).toInt(),
                )),
                children: [
                  AttendanceTitle('${r['courseTitle']}'),
                  if (widget.role != AttendanceRole.student)
                    AttendanceNote('${r['studentName']}'),
                  if (widget.role != AttendanceRole.tutor)
                    AttendanceNote('${r['tutorName']}'),
                  AttendanceNote(_classTime(r)),
                  AttendanceNote(_classKind(r)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _verification(r['verificationStatus']),
                    AttendanceBadge(status: '${r['attendanceStatus']}'),
                    if (r['tutorStatus'] != null)
                      AttendanceBadge(
                        status: '${r['tutorStatus']}',
                        label: 'Tutor: ${r['tutorStatus']}',
                      ),
                  ]),
                  if (attendanceTopics(r['topics']).isNotEmpty)
                    AttendanceNote('Topics: ${attendanceTopics(r['topics'])}'),
                  TimingLine(r),
                  if (r['verificationStatus'] == 'Rejected' &&
                      r['rejectionReason'] != null)
                    AttendanceNote('Rejected: ${r['rejectionReason']}'),
                ],
              ),
          ];
        },
      );
}

class AttendanceRecordDetail extends StatefulWidget {
  const AttendanceRecordDetail({
    super.key,
    required this.role,
    required this.kind,
    required this.attendanceId,
  });

  final AttendanceRole role;

  /// 'group', 'individual' or 'makeup'.
  final String kind;
  final int attendanceId;

  @override
  State<AttendanceRecordDetail> createState() => _AttendanceRecordDetailState();
}

class _AttendanceRecordDetailState extends State<AttendanceRecordDetail> {
  final _page = GlobalKey<AttendancePageState<Map<String, dynamic>>>();
  bool _busy = false;
  bool? _satisfied;
  int _decided = 0;

  Future<void> _decide(String decision, Map<String, dynamic> record) async {
    if (_busy) return;
    final satisfied = _satisfied;
    if (decision == 'Accepted' &&
        needsSatisfaction(record) &&
        satisfied == null) {
      return showNotice(context, 'One question first', satisfactionNeeded);
    }
    String? reason;
    if (decision == 'Rejected') {
      reason = await askReason(context,
          title: 'Reject this attendance', action: 'Reject', max: 500);
      if (reason == null || !mounted) return;
    }
    setState(() => _busy = true);
    await academicAction(
      context,
      () => AcademicService.put(
          '/api/Attendance/student/attendance/${widget.kind.toLowerCase()}/${widget.attendanceId}/verify',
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
  Widget build(BuildContext context) => AttendancePage<Map<String, dynamic>>(
        key: _page,
        title: 'Class Record',
        load: () async => Map<String, dynamic>.from(await AcademicService.get(
            '/api/Attendance/records/${widget.kind.toLowerCase()}/${widget.attendanceId}')),
        builder: (context, record) {
          final topics = rows(record['topics']);
          final verification = record['verificationStatus'];

          return [
            AttendanceCard(children: [
              AttendanceTitle('${record['courseTitle']}',
                  status: '${record['attendanceStatus']}'),
              AttendanceNote(_classKind(record)),
              AttendanceNote(_classTime(record)),
              AttendanceNote('Student: ${record['studentName']}'),
              AttendanceNote('Tutor: ${record['tutorName']}'),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: _verification(verification, prefix: 'Verification: '),
              ),
            ]),
            const AttendanceSection('Topics covered'),
            if (topics.isEmpty)
              const AttendanceEmpty('No topics were recorded for this class.'),
            for (final topic in topics)
              AttendanceCard(
                  children: [AttendanceTitle('${topic['topicName']}')]),
            if (widget.role != AttendanceRole.parent && topics.isNotEmpty)
              AttendanceButton(
                title: 'Topic feedback',
                outlined: true,
                onPressed: () => openAttendancePage(context,
                    const MyFeedbackScreen(initialTab: 'Topics')),
              ),
            const AttendanceSection('Details'),
            AttendanceCard(children: [
              AttendanceNote(
                  'Attendance status: ${record['attendanceStatus']}'),
              if (record['tutorStatus'] != null)
                AttendanceNote('Tutor was: ${record['tutorStatus']}'),
              if (record['adminDecided'] == true)
                AttendanceNote('Decided by Admin: ${record['adminNote']}'),
              AttendanceNote('Verification: $verification'),
              if (record['submittedDate'] != null)
                AttendanceNote('Submitted: ${_stamp(record['submittedDate'])}'),
              if (record['verifiedDate'] != null)
                AttendanceNote('Verified: ${_stamp(record['verifiedDate'])}'),
              TimingLine(record),
              if (record['remarks'] != null)
                AttendanceNote('Tutor remarks: ${record['remarks']}'),
              if (record['rejectionReason'] != null)
                AttendanceNote(
                    'Rejection reason: ${record['rejectionReason']}'),
            ]),
            if (widget.role == AttendanceRole.student &&
                record['canVerify'] == true) ...[
              const AttendanceSection('This submission is waiting for you'),
              if (needsSatisfaction(record))
                SatisfiedQuestion(
                  value: _satisfied,
                  onChanged: (value) => setState(() => _satisfied = value),
                ),
              AttendanceButton(
                  title: 'Accept attendance',
                  busy: _busy,
                  onPressed: () => _decide('Accepted', record)),
              AttendanceButton(
                  title: 'Reject attendance',
                  outlined: true,
                  danger: true,
                  onPressed: _busy ? null : () => _decide('Rejected', record)),
            ],
            if (widget.role == AttendanceRole.student)
              FeeChoices(refreshKey: _decided),
            if (verification == 'Pending' &&
                widget.role != AttendanceRole.student)
              const AttendanceNote(
                  'Waiting for the student to confirm this attendance.'),
            if (verification == 'Rejected' &&
                widget.role == AttendanceRole.tutor)
              const AttendanceNote(
                  'Correct this record from the attendance screen and save it again.'),
          ];
        },
      );
}
