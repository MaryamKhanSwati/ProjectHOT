// Student: view only, students cannot change a lesson plan.
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/LessonDetail.dart';
import 'package:house_of_tutor/LessonWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

class StudentLessons extends StatefulWidget {
  const StudentLessons({super.key});

  @override
  State<StudentLessons> createState() => _StudentLessonsState();
}

class _StudentLessonsState extends State<StudentLessons> {
  final _page = GlobalKey<AttendancePageState<Map>>();
  String _tab = 'Upcoming';

  Future<void> _open(Map lesson) async {
    await openAttendancePage(context,
        LessonDetail(lessonId: (lesson['lessonId'] as num).toInt()));
    if (mounted) _page.currentState?.reload();
  }

  List<Widget> _content(Map data) {
    switch (_tab) {
      case 'Upcoming':
        final upcoming = rows(data['upcoming']);
        return [
          if (upcoming.isEmpty)
            const AttendanceEmpty(
                'Your tutor has not planned a coming lesson yet.'),
          for (final lesson in upcoming)
            LessonCard(lesson,
                forStudent: true,
                showObjectives: true,
                onTap: () => _open(lesson)),
        ];
      case 'Objectives':
        final pending = rows(data['pending']);
        final completed = rows(data['completed']);
        return [
          const AttendanceSection('Pending'),
          if (pending.isEmpty)
            const AttendanceEmpty('No objectives are waiting for a new lesson.'),
          for (final item in pending) WaitingCard(item, forStudent: true),
          const AttendanceSection('Completed'),
          if (completed.isEmpty)
            const AttendanceEmpty('No completed objectives yet.'),
          for (final item in completed)
            AttendanceCard(children: [
              AttendanceNote('${item['courseTitle']} · '
                  '${item['objective']['topicName']} · '
                  '${lessonDate(item['objective']['completedIn'])}'),
              ObjectiveRow(item['objective'] as Map),
            ]),
        ];
      case 'History':
        final history = rows(data['history']);
        return [
          if (history.isEmpty) const AttendanceEmpty('No past lessons yet.'),
          for (final lesson in history)
            LessonCard(lesson, forStudent: true, onTap: () => _open(lesson)),
        ];
      default:
        final subjects = rows(data['subjects']);
        return [
          if (subjects.isEmpty)
            const AttendanceEmpty(
                'Progress appears after your first lesson plan.'),
          for (final subject in subjects)
            SubjectCard(subject, forStudent: true),
        ];
    }
  }

  @override
  Widget build(BuildContext context) => AttendancePage<Map>(
        key: _page,
        title: 'My Lessons',
        load: () async =>
            await AcademicService.get('/api/lesson-plans/student') as Map,
        builder: (context, data) => [
          AttendanceTabs(
            options: const ['Upcoming', 'Objectives', 'History', 'Progress'],
            value: _tab,
            onChanged: (value) => setState(() => _tab = value),
          ),
          ..._content(data),
        ],
      );
}
