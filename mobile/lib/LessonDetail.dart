// One lesson for its tutor or its student. The server sends canEdit and
// canSaveProgress as true only to the tutor of the class, so students only read.
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/LessonPlanForm.dart';
import 'package:house_of_tutor/LessonProgressForm.dart';
import 'package:house_of_tutor/LessonWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

class LessonDetail extends StatefulWidget {
  const LessonDetail({super.key, required this.lessonId});

  final int lessonId;

  @override
  State<LessonDetail> createState() => _LessonDetailState();
}

class _LessonDetailState extends State<LessonDetail> {
  final _page = GlobalKey<AttendancePageState<Map>>();

  Future<void> _go(Widget screen) async {
    await openAttendancePage(context, screen);
    if (mounted) _page.currentState?.reload();
  }

  List<Widget> _content(BuildContext context, Map data) {
    final lesson = data['lesson'] as Map;
    final objectives = rows(lesson['objectives']);
    final history = rows(data['progressHistory']);
    final description = '${lesson['description'] ?? ''}';
    final remarks = '${lesson['remarks'] ?? ''}';

    return [
      AttendanceCard(children: [
        AttendanceTitle('${lesson['title'] ?? ''}'),
        AttendanceNote('${lesson['courseTitle']} · ${lesson['topicName']}'),
        AttendanceNote(lessonWho(lesson)),
        AttendanceNote('Tutor: ${lesson['tutorName']}'),
        AttendanceNote(lessonWhen(lesson)),
        AttendanceNote('Planned duration: ${lesson['plannedMinutes']} min'),
        if (lesson['actualMinutes'] != null)
          AttendanceNote('Actual duration: ${lesson['actualMinutes']} min'),
        if (lesson['fullyCovered'] != null)
          AttendanceNote(
              'Fully covered: ${lesson['fullyCovered'] == true ? 'Yes' : 'No'}'),
        const SizedBox(height: 6),
        Align(
            alignment: Alignment.centerLeft,
            child: lessonBadge(lesson['status'])),
      ]),
      if (description.isNotEmpty)
        AttendanceCard(children: [
          const AttendanceTitle('Instructions'),
          AttendanceNote(description),
        ]),
      if (remarks.isNotEmpty)
        AttendanceCard(children: [
          const AttendanceTitle('Tutor remarks'),
          AttendanceNote(remarks),
        ]),
      const AttendanceSection('Learning objectives'),
      AttendanceCard(children: [
        if (objectives.isEmpty) const AttendanceEmpty('No objectives.'),
        for (final objective in objectives) ObjectiveRow(objective),
      ]),
      if (lesson['canEdit'] == true)
        AttendanceButton(
          title: 'Edit lesson plan',
          onPressed: () => _go(LessonPlanForm(
            requestId: (lesson['requestId'] as num).toInt(),
            studyGroupId: (lesson['studyGroupId'] as num?)?.toInt(),
          )),
        ),
      if (lesson['canSaveProgress'] == true)
        AttendanceButton(
          title: lesson['progressUpdatedAt'] != null
              ? 'Update progress'
              : 'Save lesson progress',
          onPressed: () =>
              _go(LessonProgressForm(lessonId: widget.lessonId)),
        ),
      const AttendanceSection('Progress history'),
      if (history.isEmpty) const AttendanceEmpty('No progress saved yet.'),
      for (final entry in history)
        AttendanceCard(children: [
          if (entry['objective'] != null)
            AttendanceTitle('${entry['objective']}'),
          AttendanceNote('${entry['note'] ?? ''}'.isNotEmpty
              ? '${entry['note']}'
              : entry['oldStatus'] != null
                  ? '${entry['oldStatus']} → ${entry['newStatus']}'
                  : '${entry['newStatus'] ?? ''}'),
          AttendanceNote(lessonDayTime(entry['changedAt'])),
        ]),
    ];
  }

  @override
  Widget build(BuildContext context) => AttendancePage<Map>(
        key: _page,
        title: 'Lesson',
        load: () async => await AcademicService.get(
            '/api/lesson-plans/${widget.lessonId}') as Map,
        builder: _content,
      );
}
