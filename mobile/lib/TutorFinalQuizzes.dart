// Tutor: finished courses that need a final quiz, and all final quizzes with
// their results.
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/FinalQuizForm.dart';
import 'package:house_of_tutor/FinalQuizPerformance.dart';
import 'package:house_of_tutor/services/academic_service.dart';

class TutorFinalQuizzes extends StatefulWidget {
  const TutorFinalQuizzes({super.key});

  @override
  State<TutorFinalQuizzes> createState() => _TutorFinalQuizzesState();
}

class _TutorFinalQuizzesState extends State<TutorFinalQuizzes> {
  final _page = GlobalKey<AttendancePageState<Map>>();
  bool _busy = false;

  void _reload() => _page.currentState?.reload();

  Future<void> _go(Widget screen) async {
    await openAttendancePage(context, screen);
    if (mounted) _reload();
  }

  void _open(dynamic quizId) =>
      _go(FinalQuizForm(quizId: (quizId as num).toInt()));

  Future<void> _retake(Map quiz) async {
    final yes = await confirmAcademic(context, 'Give a retake',
        'A draft copy of this quiz is made for the students who failed. You can change its questions before publishing.');
    if (!yes || !mounted || _busy) return;
    setState(() => _busy = true);
    dynamic quizId;
    final ok = await academicAction(context, () async {
      final result = await AcademicService.post(
          '/api/final-quiz/${quiz['quizId']}/retake');
      quizId = result['quizId'];
      return result;
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      _open(quizId);
    } else {
      _reload();
    }
  }

  Future<void> _delete(Map quiz) async {
    final yes = await confirmAcademic(
        context, 'Delete draft', 'Delete the draft of "${quiz['title']}"?');
    if (!yes || !mounted) return;
    final ok = await academicAction(context,
        () => AcademicService.delete('/api/final-quiz/${quiz['quizId']}'));
    if (ok && mounted) _reload();
  }

  Widget _courseCard(Map course) => AttendanceCard(
        children: [
          AttendanceTitle('${course['courseTitle'] ?? ''}'),
          if (course['groupName'] != null)
            AttendanceNote('Group: ${course['groupName']}'),
          AttendanceNote((course['students'] as List? ?? []).join(', ')),
          if ((course['topics'] as List? ?? []).isNotEmpty)
            AttendanceButton(
              title: 'Create final quiz',
              onPressed: () => _go(FinalQuizForm(course: course)),
            )
          else
            const AttendanceNote(
                'This course has no topics yet. Ask the Admin to add them first.'),
        ],
      );

  Widget _quizCard(Map quiz) {
    final draft = quiz['status'] == 'Draft';
    final students = rows(quiz['students']);

    return AttendanceCard(
      children: [
        AttendanceTitle(
            '${quiz['title']}${quiz['isRetake'] == true ? ' (retake)' : ''}'),
        AttendanceNote(
            '${quiz['groupName'] != null ? 'Group: ${quiz['groupName']} · ' : ''}'
            '${quiz['questionCount']} questions · ${day(quiz['date'])}'),
        const SizedBox(height: 6),
        Align(
            alignment: Alignment.centerLeft,
            child: academicBadge('${quiz['status']}')),
        for (final s in students) ...[
          AttendanceNote('${s['studentName']}'
              '${draft ? '' : s['submitted'] == true ? ': ${percent(s['percentage'])}, ${s['passed'] == true ? 'Pass' : 'Fail'}' : ': not taken yet'}'),
          if (s['submitted'] == true)
            AttendanceButton(
              outlined: true,
              title: 'Performance of ${s['studentName']}',
              onPressed: () => _go(FinalQuizPerformance(
                  attemptId: (s['attemptId'] as num).toInt())),
            ),
        ],
        if (students.any((s) => s['canRetake'] == true))
          AttendanceButton(
            title: 'Give a retake',
            busy: _busy,
            onPressed: () => _retake(quiz),
          ),
        AttendanceButton(
          outlined: !draft,
          title: draft ? 'Edit and publish' : 'View questions',
          onPressed: () => _open(quiz['quizId']),
        ),
        if (draft)
          AttendanceButton(
            outlined: true,
            danger: true,
            title: 'Delete draft',
            onPressed: () => _delete(quiz),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => AttendancePage<Map>(
        key: _page,
        title: 'Final Quizzes',
        load: () async =>
            await AcademicService.get('/api/final-quiz/tutor') as Map,
        builder: (context, data) {
          final courses = rows(data['courses']);
          final quizzes = rows(data['quizzes']);
          return [
            const AttendanceSection('Completed courses without a final quiz'),
            if (courses.isEmpty)
              const AttendanceEmpty(
                  'None. A course appears here when all its classes are completed, or when you end its study group.'),
            for (final course in courses) _courseCard(course),
            AttendanceSection(
                'My final quizzes (pass mark ${percent(data['passPercentage'])})'),
            if (quizzes.isEmpty)
              const AttendanceEmpty('No final quizzes yet.'),
            for (final quiz in quizzes) _quizCard(quiz),
          ];
        },
      );
}
