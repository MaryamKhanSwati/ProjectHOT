// Student: the list of final quizzes, and the screen to take one.
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/FinalQuizPerformance.dart';
import 'package:house_of_tutor/MyCertificates.dart';
import 'package:house_of_tutor/QuizOptions.dart';
import 'package:house_of_tutor/services/academic_service.dart';

class StudentFinalQuizzes extends StatefulWidget {
  const StudentFinalQuizzes({super.key});

  @override
  State<StudentFinalQuizzes> createState() => _StudentFinalQuizzesState();
}

class _StudentFinalQuizzesState extends State<StudentFinalQuizzes> {
  final _page = GlobalKey<AttendancePageState<List<Map<String, dynamic>>>>();

  Future<void> _go(Widget screen) async {
    await openAttendancePage(context, screen);
    if (mounted) _page.currentState?.reload();
  }

  Widget _card(Map quiz) {
    final available = quiz['status'] == 'Available';
    final quizId = (quiz['quizId'] as num).toInt();

    return AttendanceCard(
      children: [
        AttendanceTitle(
            '${quiz['title']}${quiz['isRetake'] == true ? ' (retake)' : ''}'),
        AttendanceNote('${quiz['tutorName']} · ${day(quiz['date'])} · '
            '${quiz['totalQuestions']} questions'),
        if (!available)
          AttendanceNote('Result: ${percent(quiz['percentage'])}'),
        const SizedBox(height: 6),
        Align(
            alignment: Alignment.centerLeft,
            child: academicBadge('${quiz['status']}')),
        if (available)
          AttendanceButton(
            title: 'Take quiz',
            onPressed: () => _go(StudentFinalQuiz(quizId: quizId)),
          )
        else
          AttendanceButton(
            outlined: true,
            title: 'View performance',
            onPressed: () => _go(FinalQuizPerformance(quizId: quizId)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) =>
      AttendancePage<List<Map<String, dynamic>>>(
        key: _page,
        title: 'Final Quizzes',
        load: () async =>
            rows(await AcademicService.get('/api/final-quiz/student')),
        builder: (context, quizzes) => [
          AttendanceButton(
            outlined: true,
            title: 'My certificates',
            onPressed: () => _go(const MyCertificates()),
          ),
          const AttendanceSection('Course completion quizzes'),
          if (quizzes.isEmpty)
            const AttendanceEmpty(
                'No final quizzes yet. Your tutor adds one after you complete a course.'),
          for (final quiz in quizzes) _card(quiz),
        ],
      );
}

class StudentFinalQuiz extends StatefulWidget {
  const StudentFinalQuiz({super.key, required this.quizId});

  final int quizId;

  @override
  State<StudentFinalQuiz> createState() => _StudentFinalQuizState();
}

class _StudentFinalQuizState extends State<StudentFinalQuiz> {
  final _page = GlobalKey<AttendancePageState<Map>>();
  final Map<int, String> _answers = {};
  bool _review = false;
  bool _busy = false;

  void _showResult() => Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => FinalQuizPerformance(quizId: widget.quizId)),
      );

  Future<void> _submit() async {
    final yes = await confirmAcademic(context, 'Submit final quiz',
        'You can submit only once, and answers cannot be changed afterwards. Submit now?');
    if (!yes || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      final result = await AcademicService.post(
          '/api/final-quiz/student/${widget.quizId}/submit', {
        'answers': [
          for (final answer in _answers.entries)
            {'questionId': answer.key, 'option': answer.value},
        ],
      });
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(result['passed'] == true ? 'Passed' : 'Not passed'),
          content: Text('${result['message']}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (mounted) _showResult();
    } catch (error) {
      if (!mounted) return;
      showAttendanceMessage(context, error.toString(), error: true);
      setState(() => _busy = false);
      _page.currentState?.reload();
    }
  }

  List<Widget> _content(BuildContext context, Map quiz) {
    if (quiz['submitted'] == true) {
      return [
        AttendanceCard(children: [
          AttendanceTitle('${quiz['title']}'),
          const AttendanceNote('You have already submitted this quiz.'),
          AttendanceButton(title: 'View performance', onPressed: _showResult),
        ]),
      ];
    }

    final questions = rows(quiz['questions']);
    int id(Map q) => (q['questionId'] as num).toInt();
    final left = questions.where((q) => _answers[id(q)] == null).length;

    return [
      AttendanceCard(children: [
        AttendanceTitle(
            '${quiz['title']}${quiz['isRetake'] == true ? ' (retake)' : ''}'),
        AttendanceNote('${quiz['courseTitle']} · ${quiz['tutorName']}'),
        AttendanceNote('${questions.length} questions, 1 mark each. '
            'Pass mark: ${percent(quiz['passPercentage'])}'),
        const AttendanceNote('You can submit this quiz only once.'),
        if ('${quiz['instructions'] ?? ''}'.isNotEmpty)
          AttendanceNote('${quiz['instructions']}'),
      ]),
      for (var i = 0; i < questions.length; i++)
        AttendanceCard(children: [
          AttendanceTitle('${i + 1}. ${questions[i]['questionText']}'),
          AttendanceNote('Topic: ${questions[i]['topicName']}'),
          QuizOptions(
            questions[i],
            selected: _answers[id(questions[i])],
            onChoose: _review
                ? null
                : (letter) =>
                    setState(() => _answers[id(questions[i])] = letter),
          ),
        ]),
      if (_review) ...[
        AttendanceButton(
            title: 'Submit quiz', busy: _busy, onPressed: _submit),
        AttendanceButton(
          outlined: true,
          title: 'Change answers',
          onPressed: _busy ? null : () => setState(() => _review = false),
        ),
      ] else ...[
        if (left > 0) AttendanceNote('$left question(s) still need an answer.'),
        AttendanceButton(
          title: 'Review answers',
          onPressed:
              left > 0 ? null : () => setState(() => _review = true),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => AttendancePage<Map>(
        key: _page,
        title: _review ? 'Review Answers' : 'Final Quiz',
        load: () async => await AcademicService.get(
            '/api/final-quiz/student/${widget.quizId}') as Map,
        builder: _content,
      );
}
