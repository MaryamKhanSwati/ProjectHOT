// Final Quiz Performance, for both roles. Pass [quizId] for the student's own
// result, or [attemptId] for a tutor.
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/LessonWidgets.dart' show lessonDayTime;
import 'package:house_of_tutor/QuizOptions.dart';
import 'package:house_of_tutor/services/academic_service.dart';

class FinalQuizPerformance extends StatelessWidget {
  const FinalQuizPerformance({super.key, this.quizId, this.attemptId});

  final int? quizId;
  final int? attemptId;

  bool get _forTutor => attemptId != null;

  Widget _badge(bool passed) => Align(
        alignment: Alignment.centerLeft,
        child: academicBadge(passed ? 'Passed' : 'Failed'),
      );

  List<Widget> _content(BuildContext context, Map r) {
    final certificate = r['certificate'] as Map?;
    final course = r['course'] as Map?;
    final passed = r['passed'] == true;
    final attempts = rows(r['attempts']);
    final questions = rows(r['questions']);

    return [
      AttendanceCard(children: [
        AttendanceTitle(
            '${r['courseName']}${r['isRetake'] == true ? ' (retake)' : ''}'),
        AttendanceNote(_forTutor
            ? 'Student: ${r['studentName']}'
            : 'Tutor: ${r['tutorName']}'),
        AttendanceNote('Submitted ${lessonDayTime(r['submittedAt'])}'),
        const SizedBox(height: 6),
        _badge(passed),
      ]),
      AcademicMetrics({
        'Percentage': percent(r['percentage']),
        'Result': passed ? 'Pass' : 'Fail',
        'Marks': '${num2(r['obtainedMarks'])}/${num2(r['totalMarks'])}',
        'Pass mark': percent(r['passPercentage']),
        'Correct': '${r['correctAnswers']}',
        'Incorrect': '${r['incorrectAnswers']}',
        'Total questions': '${r['totalQuestions']}',
      }),
      if (!_forTutor && certificate != null)
        AttendanceCard(children: [
          AttendanceTitle('Certificate ${certificate['certificateNumber']}'),
          academicFile(
            context,
            '/api/final-quiz/certificates/${certificate['certificateId']}/pdf',
            '${certificate['certificateNumber']}.pdf',
            label: 'Certificate',
          ),
        ]),
      if (_forTutor && certificate != null)
        AttendanceCard(children: [
          AttendanceNote(
              'Certificate issued: ${certificate['certificateNumber']}'),
        ]),
      if (!_forTutor && !passed)
        AttendanceCard(children: [
          AttendanceNote('A certificate needs ${percent(r['passPercentage'])}. '
              'Your tutor can give you a retake.'),
        ]),
      if (course != null) ...[
        const AttendanceSection('Course with you'),
        AcademicMetrics({
          'Classes completed':
              '${course['completedClasses']}/${course['totalClasses']}',
          'Attendance': ((course['attendanceRecords'] as num?) ?? 0) > 0
              ? percent(course['attendancePercentage'])
              : '-',
        }),
      ],
      const AttendanceSection('Topic-wise performance'),
      PercentBars([
        for (final t in rows(r['topics']))
          (
            '${t['topicName']} (${t['correctAnswers']}/${t['totalQuestions']}, ${t['status']})',
            t['percentage'] as num?,
          ),
      ], weakBelow: r['weakBelow'] as num?),
      if (attempts.length > 1) ...[
        const AttendanceSection('All attempts'),
        for (final a in attempts)
          AttendanceCard(children: [
            AttendanceNote('Attempt ${a['number']} · '
                '${lessonDayTime(a['submittedAt'])} · ${percent(a['percentage'])}'),
            const SizedBox(height: 6),
            _badge(a['passed'] == true),
            if (a['attemptId'] != r['attemptId'])
              AttendanceButton(
                outlined: true,
                title: 'Open',
                onPressed: () => openAttendancePage(
                  context,
                  _forTutor
                      ? FinalQuizPerformance(
                          attemptId: (a['attemptId'] as num).toInt())
                      : FinalQuizPerformance(
                          quizId: (a['quizId'] as num).toInt()),
                ),
              ),
          ]),
      ],
      const AttendanceSection('Questions'),
      for (var i = 0; i < questions.length; i++)
        AttendanceCard(children: [
          AttendanceTitle('${i + 1}. ${questions[i]['questionText']}'),
          AttendanceNote('Topic: ${questions[i]['topicName']} · '
              '${questions[i]['isCorrect'] == true ? 'Correct' : 'Incorrect'}'),
          QuizOptions(
            questions[i],
            selected: questions[i]['selectedOption']?.toString(),
            correct: questions[i]['correctOption']?.toString(),
          ),
        ]),
    ];
  }

  @override
  Widget build(BuildContext context) => AttendancePage<Map>(
        title: 'Final Quiz Performance',
        load: () async => await AcademicService.get(_forTutor
            ? '/api/final-quiz/tutor/attempts/$attemptId/performance'
            : '/api/final-quiz/student/$quizId/performance') as Map,
        builder: _content,
      );
}
