import 'package:flutter/material.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/IndividualMakeups.dart';
import 'package:house_of_tutor/MakeupClassCreate.dart';
import 'package:house_of_tutor/MakeupClassDetail.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

// ====================================================================
// MAKE-UP CLASSES (tutor, student and parent)
// ====================================================================

class MakeupClassList extends StatefulWidget {
  const MakeupClassList({super.key, required this.role, this.studentId});

  final AttendanceRole role;

  /// Required for parents: the selected child.
  final int? studentId;

  @override
  State<MakeupClassList> createState() => _MakeupClassListState();
}

class _MakeupClassListState extends State<MakeupClassList> {
  final _page = GlobalKey<AttendancePageState<List<MakeupClassItem>>>();

  bool get _isTutor => widget.role == AttendanceRole.tutor;

  // Group make-ups are only for tutors who may mark group attendance
  // (same check as the tutor drawer).
  late final Future<bool> _canScheduleGroup = _isTutor
      ? AcademicService.get('/api/Attendance/tutor/eligibility')
          .then((data) => data is Map && data['canMarkGroupAttendance'] == true)
          .catchError((_) => false)
      : Future.value(false);

  Future<void> _open(Widget page) async {
    await openAttendancePage(context, page);
    _page.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return AttendancePage<List<MakeupClassItem>>(
      key: _page,
      title: 'Make-Up Classes',
      load: () => AttendanceService.makeupClasses(
        role: widget.role,
        studentId: widget.studentId,
      ),
      builder: (context, items) => [
        if (widget.role != AttendanceRole.parent) ...[
          AttendanceButton(
            title: 'One-to-One Make-Ups',
            outlined: true,
            onPressed: () => _open(IndividualMakeups(tutor: _isTutor)),
          ),
          const SizedBox(height: 14),
        ],
        if (_isTutor)
          FutureBuilder<bool>(
            future: _canScheduleGroup,
            builder: (_, snapshot) => snapshot.data != true
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: AttendanceButton(
                      title: 'Schedule Group Make-Up',
                      onPressed: () => _open(const MakeupClassCreate()),
                    ),
                  ),
          ),
        if (items.isEmpty) const AttendanceEmpty('No make-up classes.'),
        ...items.map(_card),
      ],
    );
  }

  Widget _card(MakeupClassItem item) => AttendanceCard(
        onTap: () => _open(
          MakeupClassDetail(
            makeupClassId: item.makeupClassId,
            role: widget.role,
          ),
        ),
        children: [
          AttendanceTitle(item.courseTitle, status: item.status),
          AttendanceNote(
            '${niceDate(item.classDate)}, '
            '${niceTimeRange(item.startTime, item.endTime)}',
          ),
          AttendanceNote(
            [item.groupName, if (item.roomName != null) item.roomName]
                .join(' · '),
          ),
          AttendanceNote('Topics: ${TopicItem.names(item.topics)}'),
          if (_isTutor) AttendanceNote('${item.students.length} student(s)'),
        ],
      );
}
