import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

/// What each student of a study group owes, and the button that ends the group.
class TutorEndGroup extends StatefulWidget {
  const TutorEndGroup({super.key, required this.groupId});

  final int groupId;

  @override
  State<TutorEndGroup> createState() => _TutorEndGroupState();
}

class _TutorEndGroupState extends State<TutorEndGroup> {
  final _page = GlobalKey<AttendancePageState<Map<String, dynamic>>>();
  bool _busy = false;

  String get _base => '/api/GroupFee/tutor/${widget.groupId}';

  Future<void> _end(num classesToCancel) async {
    if (_busy) return;
    final cancels = classesToCancel > 0
        ? ' $classesToCancel coming class(es) of this group will be cancelled.'
        : '';
    if (!await confirmAcademic(context, 'End group',
            'The students\' fees become final.$cancels This cannot be undone.') ||
        !mounted) {
      return;
    }
    setState(() => _busy = true);
    await academicAction(context, () => AcademicService.post('$_base/end'));
    if (!mounted) return;
    setState(() => _busy = false);
    _page.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => AttendancePage<Map<String, dynamic>>(
        key: _page,
        title: 'Group Fees',
        load: () async =>
            Map<String, dynamic>.from(await AcademicService.get(_base) as Map),
        builder: (context, data) {
          final students = rows(data['students']);
          final waiting = rows(data['waiting']);
          final ended = data['ended'] == true;
          final classesToCancel = data['classesToCancel'] as num? ?? 0;
          final total =
              students.fold<num>(0, (sum, s) => sum + (s['amount'] as num));
          return [
            AttendanceCard(children: [
              AttendanceTitle('${data['groupName']}'),
              AttendanceNote(ended
                  ? 'This group has ended.'
                  : 'Each class is charged when its attendance is accepted. '
                      'Its price is shared by the students who attended.'),
              if (classesToCancel > 0)
                AttendanceNote(
                    '$classesToCancel coming class(es) will be cancelled when you end the group.'),
            ]),
            const AttendanceSection('Students'),
            if (students.isEmpty) const AttendanceEmpty('Nothing has been charged.'),
            for (final s in students)
              AttendanceCard(children: [
                AttendanceTitle('${s['studentName']}'),
                AttendanceNote('${s['sessions']} class(es) · Rs. ${num2(s['amount'])}'),
              ]),
            if (waiting.isNotEmpty)
              const AttendanceSection('Settle these before ending the group'),
            for (final d in waiting)
              AttendanceCard(children: [
                AttendanceTitle('${d['studentName']} · Rs. ${num2(d['amount'])}'),
                AttendanceNote(
                    '${niceDate('${d['classDate']}')}, ${niceTimeRange('${d['startTime']}', '${d['endTime']}')}'
                    '${d['kind'] == 'makeup' ? ' · Make-up class' : ''}'),
                AttendanceNote(d['rejected'] == true
                    ? 'Rejected: correct the record, or wait for Admin.'
                    : 'Waiting for the student (accepted automatically if not answered).'),
              ]),
            if (students.isNotEmpty) AttendanceSection('Total: Rs. ${num2(total)}'),
            if (!ended)
              AttendanceButton(
                title: 'End Group',
                danger: true,
                busy: _busy,
                onPressed: waiting.isNotEmpty ? null : () => _end(classesToCancel),
              ),
          ];
        },
      );
}
