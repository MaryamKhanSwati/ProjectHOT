import 'package:flutter/material.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/ReschedulePicker.dart';
import 'package:house_of_tutor/ScheduleUi.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

/// Reschedule and preschedule for one coming group class, for members and
/// the tutor. A class that is today cannot be moved earlier.
class MoveGroupClass extends StatelessWidget {
  const MoveGroupClass({
    super.key,
    required this.side,
    required this.item,
    required this.onSent,
  });

  /// 'Student' or 'Tutor'.
  final String side;
  final ScheduledGroupClass item;
  final VoidCallback onSent;

  Future<void> _move(BuildContext context, String type) async {
    final sent = await showScheduleSheet(context,
        side: side,
        requestId: item.requestId,
        type: type,
        style: ScheduleSheetStyle.tutorDialog);
    if (sent) onSent();
  }

  @override
  Widget build(BuildContext context) {
    final upcoming = item.classDate.compareTo(toApiDate(DateTime.now())) > 0;
    return Row(children: [
      Expanded(
        child: ScheduleButton(
          title: 'Reschedule',
          outline: true,
          onPressed: () => _move(context, 'Reschedule'),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: ScheduleButton(
          title: 'Preschedule',
          outline: true,
          onPressed: upcoming ? () => _move(context, 'Preschedule') : null,
        ),
      ),
    ]);
  }
}

// ====================================================================
// STUDENT: SCHEDULED CLASSES OF A STUDY GROUP (visible to every member)
// ====================================================================

class GroupClassList extends StatefulWidget {
  const GroupClassList({
    super.key,
    required this.studyGroupId,
    required this.groupName,
  });

  final int studyGroupId;
  final String groupName;

  @override
  State<GroupClassList> createState() => _GroupClassListState();
}

class _GroupClassListState extends State<GroupClassList> {
  static const _tabs = ['Upcoming', 'Past'];

  String _tab = _tabs.first;
  final _page = GlobalKey<AttendancePageState<List<ScheduledGroupClass>>>();

  @override
  Widget build(BuildContext context) {
    return AttendancePage<List<ScheduledGroupClass>>(
      key: _page,
      title: widget.groupName,
      load: () => AttendanceService.memberClasses(widget.studyGroupId),
      builder: (context, classes) {
        final today = toApiDate(DateTime.now());
        bool isPast(ScheduledGroupClass item) =>
            item.attendanceStatus != null ||
            item.classDate.compareTo(today) < 0;

        // The backend sends the oldest class first.
        final shown = _tab == 'Upcoming'
            ? classes.where((item) => !isPast(item)).toList()
            : classes.where(isPast).toList().reversed.toList();

        return [
          AttendanceTabs(
            options: _tabs,
            value: _tab,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
          if (shown.isEmpty)
            AttendanceEmpty('No ${_tab.toLowerCase()} classes.'),
          for (final item in shown)
            AttendanceCard(
              children: [
                AttendanceTitle(
                  niceDate(item.classDate),
                  status: item.attendanceStatus,
                ),
                AttendanceNote(niceTimeRange(item.startTime, item.endTime)),
                if (item.roomName != null)
                  AttendanceNote('LT Room: ${item.roomName}'),
                if (_tab == 'Upcoming' && item.status == 'Accepted')
                  MoveGroupClass(
                    side: 'Student',
                    item: item,
                    onSent: () => _page.currentState?.reload(),
                  ),
              ],
            ),
        ];
      },
    );
  }
}
