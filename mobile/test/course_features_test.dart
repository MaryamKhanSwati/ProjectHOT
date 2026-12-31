// Extra skills, public verification, lesson planning and final quizzes.
// The API is faked with responses in the shape the backend returns.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/ExtraSkills.dart';
import 'package:house_of_tutor/FinalQuizForm.dart';
import 'package:house_of_tutor/LessonPlanForm.dart';
import 'package:house_of_tutor/LessonProgressForm.dart';
import 'package:house_of_tutor/LessonWidgets.dart';
import 'package:house_of_tutor/StudentFinalQuiz.dart';
import 'package:house_of_tutor/StudentLessons.dart';
import 'package:house_of_tutor/TutorFinalQuizzes.dart';
import 'package:house_of_tutor/TutorLessons.dart';
import 'package:house_of_tutor/VerifyStudent.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/auth_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _objective(int id, String text, {bool carried = false}) =>
    {
      'objectiveId': id,
      'text': text,
      'status': 'Pending',
      'carriedForward': carried,
      'originalDate': '2026-12-28',
      'originalTitle': 'First',
      'topicName': 'Algebra',
    };

final _lesson = {
  'lessonId': 7,
  'requestId': 70,
  'studyGroupId': null,
  'studentName': 'Ali',
  'tutorName': 'Hina',
  'courseTitle': 'Maths',
  'topicId': 3,
  'topicName': 'Algebra',
  'title': 'Equations',
  'plannedMinutes': 60,
  'classDate': '2026-12-30',
  'startTime': '14:00:00',
  'endTime': '15:00:00',
  'status': 'Waiting for progress',
  'canEdit': false,
  'canSaveProgress': true,
  'objectives': [
    _objective(1, 'Old goal', carried: true),
    _objective(2, 'New goal'),
  ],
};

final _klass = {
  'requestId': 71,
  'studyGroupId': null,
  'studentName': 'Ali',
  'courseTitle': 'Maths',
  'classDate': '2027-01-02',
  'startTime': '14:00:00',
  'endTime': '15:00:00',
  'canPlan': true,
  'waitingObjectives': 1,
  'lesson': null,
};

final _subject = {
  'key': 'e1',
  'courseTitle': 'Maths',
  'studentName': 'Ali',
  'tutorName': 'Hina',
  'totalTopics': 4,
  'coveredTopics': 1,
  'percentage': 25,
  'topics': [
    {
      'topicId': 3,
      'topicName': 'Algebra',
      'objectives': 2,
      'completed': 2,
      'status': 'Covered'
    }
  ],
};

void main() {
  final calls = <String>[];
  final bodies = <String, dynamic>{};
  final replies = <String, Object>{};

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthStore.instance.role = 'Tutor';
    calls.clear();
    bodies.clear();
    replies.clear();
    ApiClient.testClient = MockClient((request) async {
      final path = request.url.path.replaceFirst('/api/', '');
      calls.add('${request.method} $path');
      if (request.method != 'GET') {
        if (request.body.isNotEmpty) bodies[path] = jsonDecode(request.body);
        return http.Response('{"message":"Saved on server."}', 200);
      }
      final data = replies[path];
      return data == null
          ? http.Response('{"message":"Not set up"}', 503)
          : http.Response(jsonEncode(data), 200);
    });
  });

  tearDown(() {
    ApiClient.testClient = null;
    AuthStore.instance.role = null;
  });

  Future<void> open(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(420, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  bool enabled(WidgetTester tester, String button) => tester
      .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, button))
      .enabled;

  group('extra skills', () {
    final saved = {
      'skill_id': 7,
      'course_id': 1,
      'course_name': 'Databases',
      'skill_name': 'SQL Tuning',
      'certificate_done': true,
      'certificate_file_name': 'c.pdf',
      'certificate_file_path': '/uploads/tutor-extra-skills/c.pdf',
      'diploma_done': false,
    };

    test('a document is required only when ticked and none is saved', () {
      ExtraSkillEntry entry(String name,
              {bool certificate = false,
              bool diploma = false,
              String? savedName}) =>
          ExtraSkillEntry(
              name: name,
              certificateDone: certificate,
              diplomaDone: diploma,
              certificateSaved: savedName);

      expect(checkExtraSkills([]), isNull);
      expect(checkExtraSkills([entry('A')]), isNull);
      expect(checkExtraSkills([entry(' ')]), contains('name'));
      expect(checkExtraSkills([entry('A'), entry('a')]),
          contains('more than once'));
      expect(checkExtraSkills([entry('A', certificate: true)]),
          contains('certificate'));
      expect(checkExtraSkills([entry('A', diploma: true)]),
          contains('diploma'));
      expect(
          checkExtraSkills(
              [entry('A', certificate: true, savedName: 'c.pdf')]),
          isNull);
    });

    test('an unchanged document is not sent again', () {
      final skills = [ExtraSkillEntry.fromSaved(saved)];
      expect(extraSkillFields(skills, 'Skills').keys, [
        'Skills[0].SkillId',
        'Skills[0].SkillName',
        'Skills[0].CertificateDone',
        'Skills[0].DiplomaDone',
      ]);
      expect(extraSkillFiles(skills, 'Skills'), isEmpty);
    });

    testWidgets('the link shows nothing without skills', (tester) async {
      await open(tester, const Scaffold(body: ExtraSkillsLink(skills: [])));
      expect(find.text('Extra Skill'), findsNothing);
    });

    testWidgets('the dialog shows statuses and only uploaded documents',
        (tester) async {
      await open(
          tester,
          Scaffold(
              body: ExtraSkillsLink(skills: [saved], tutorName: 'Ali')));
      await tap(tester, find.text('Extra Skill'));

      expect(find.text('Added by Ali'), findsOneWidget);
      expect(find.text('Certificate Done: Yes'), findsOneWidget);
      expect(find.text('Diploma Done: No'), findsOneWidget);
      expect(find.text('View certificate'), findsOneWidget);
      expect(find.text('View Diploma Transcript'), findsNothing);
    });

    testWidgets('each upload box follows its own checkbox', (tester) async {
      final skills = <ExtraSkillEntry>[];
      await open(
          tester,
          Scaffold(
              body: SingleChildScrollView(
                  child: ExtraSkillsSection(skills: skills))));
      await tap(tester, find.textContaining('Extra Skill /'));
      expect(find.text('Upload certificate'), findsNothing);

      await tap(tester, find.text('Certificate Done'));
      expect(find.text('Upload certificate'), findsOneWidget);
      expect(find.text('Upload Diploma Transcript'), findsNothing);
      await tap(tester, find.text('Certificate Done'));
      expect(find.text('Upload certificate'), findsNothing);

      // Closing drops the entry that was never filled in.
      await tap(tester, find.textContaining('Extra Skill /'));
      expect(skills, isEmpty);
    });
  });

  group('public verification', () {
    final requests = <http.Request>[];
    Object answer = {};
    var status = 200;

    MockClient client() => MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/courses')) {
            return http.Response(
                '[{"courseId":1,"courseTitle":"Databases"}]', 200);
          }
          return http.Response(jsonEncode(answer), status);
        });

    setUp(() {
      requests.clear();
      status = 200;
    });

    Future<void> fill(WidgetTester tester) async {
      await tester.enterText(
          find.byType(TextField).at(0), '35202-1234567-1');
      await tester.enterText(find.byType(TextField).at(1), 'Ali Khan');
      await tap(tester, find.text('Select a course'));
      await tap(tester, find.text('Databases'));
    }

    testWidgets('nothing is sent until the form is complete', (tester) async {
      await open(tester, VerifyStudent(client: client()));
      await tap(tester, find.widgetWithText(ElevatedButton, 'Verify Student'));
      expect(find.text("Enter the student's 13-digit CNIC."), findsOneWidget);
      expect(requests, hasLength(1));
    });

    testWidgets('a completed course is shown, without a login token',
        (tester) async {
      AuthStore.instance.token = 'secret';
      addTearDown(() => AuthStore.instance.token = null);
      answer = {
        'result': 'COURSE_COMPLETED',
        'title': 'Student Verified - Course Completed',
        'message': 'm',
        'studentName': 'Ali Khan',
        'completionDate': '2026-12-15',
        'certificateNumber': 'HOT-2026-ABCDEFGH',
        'finalAssessment': {
          'obtainedMarks': 8,
          'totalMarks': 10,
          'percentage': 80,
          'result': 'Passed'
        },
      };
      await open(tester, VerifyStudent(client: client()));
      await fill(tester);
      await tap(tester, find.widgetWithText(ElevatedButton, 'Verify Student'));

      expect(find.text('15 Dec 2026'), findsOneWidget);
      expect(find.text('HOT-2026-ABCDEFGH (valid)'), findsOneWidget);
      expect(find.text('Passed: 8 / 10 (80%)'), findsOneWidget);
      expect(jsonDecode(requests.last.body), {
        'cnic': '35202-1234567-1',
        'studentName': 'Ali Khan',
        'courseId': 1
      });
      expect(requests.any((r) => r.headers.containsKey('Authorization')),
          isFalse);

      // A result belongs only to the details it was asked for.
      await tester.enterText(find.byType(TextField).at(1), 'Ali');
      await tester.pump();
      expect(find.text('Student Verified - Course Completed'), findsNothing);
    });

    testWidgets("the server's message is shown when limited", (tester) async {
      status = 429;
      answer = {
        'message': 'Too many requests. Please wait a minute and try again.'
      };
      await open(tester, VerifyStudent(client: client()));
      await fill(tester);
      await tap(tester, find.widgetWithText(ElevatedButton, 'Verify Student'));
      expect(
          find.text(
              'Too many requests. Please wait a minute and try again.'),
          findsOneWidget);
    });
  });

  group('lesson planning', () {
    testWidgets('tutor sees classes, pending objectives and progress',
        (tester) async {
      replies['lesson-plans/tutor'] = {
        'today': [],
        'upcoming': [_klass],
        'waitingForProgress': [_lesson],
        'completed': [],
        'partiallyCompleted': [],
        'pending': [
          {
            'objective': _objective(9, 'Waiting goal'),
            'courseTitle': 'Maths',
            'studentName': 'Ali'
          }
        ],
        'carriedForward': [],
        'subjects': [_subject],
      };
      await open(tester, const TutorLessons());
      expect(find.text('Create lesson plan'), findsOneWidget);
      await tap(tester, find.text('Pending').first);
      expect(find.text('Waiting goal'), findsOneWidget);
      await tap(tester, find.text('Progress'));
      expect(find.text('1 of 4 topics covered (25%)'), findsOneWidget);
    });

    testWidgets('a new plan sends only the new objectives', (tester) async {
      replies['lesson-plans/tutor/classes/71'] = {
        ..._klass,
        'classMinutes': 60,
        'topics': [
          {'topicId': 3, 'topicName': 'Algebra'}
        ],
        'carried': [
          {'objective': _objective(1, 'Old goal')}
        ],
      };
      await open(tester, const LessonPlanForm(requestId: 71));
      expect(find.text('Carried forward'), findsOneWidget);
      expect(enabled(tester, 'Save lesson plan'), isFalse);

      await tap(tester, find.text('Select a topic'));
      await tap(tester, find.text('Algebra'));
      await tester.enterText(find.byType(TextField).at(0), 'My lesson');
      await tap(tester, find.text('Add objective'));
      await tester.enterText(find.byType(TextField).last, 'Solve x');
      await tester.pump();
      await tap(tester, find.text('Save lesson plan'));

      expect(bodies['lesson-plans/tutor'], {
        'requestId': 71,
        'studyGroupId': null,
        'topicId': 3,
        'title': 'My lesson',
        'description': '',
        'plannedMinutes': 60,
        'objectives': [
          {'text': 'Solve x'}
        ],
      });
    });

    testWidgets('progress needs a status for every objective',
        (tester) async {
      replies['lesson-plans/7'] = {'lesson': _lesson, 'progressHistory': []};
      await open(tester, const LessonProgressForm(lessonId: 7));
      expect(find.text('Visible to the student.'), findsOneWidget);

      await tap(tester, find.text('Completed').first);
      expect(enabled(tester, 'Save progress'), isFalse);
      await tap(tester, find.text('Partially Completed').last);
      await tap(tester, find.text('Save progress'));

      expect(bodies['lesson-plans/tutor/7/progress'], {
        'actualMinutes': 60,
        'fullyCovered': false,
        'remarks': '',
        'objectives': [
          {'objectiveId': 1, 'status': 'Completed'},
          {'objectiveId': 2, 'status': 'Partially Completed'},
        ],
      });
    });

    testWidgets('student tabs are view only', (tester) async {
      replies['lesson-plans/student'] = {
        'upcoming': [_lesson],
        'history': [],
        'pending': [],
        'completed': [],
        'subjects': [_subject],
      };
      await open(tester, const StudentLessons());
      expect(find.text('Old goal'), findsOneWidget);
      expect(find.text('Create lesson plan'), findsNothing);
      await tap(tester, find.text('Progress'));
      expect(find.text('Covered'), findsOneWidget);
    });

    testWidgets('home cards show nothing when lessons cannot be loaded',
        (tester) async {
      await open(
          tester,
          const Scaffold(
              body: Column(
                  children: [TutorLessonCard(), StudentLessonCard()])));
      expect(find.text('Lesson Planning'), findsNothing);
      expect(find.text('My Lessons'), findsNothing);
    });
  });

  group('final quiz', () {
    test('a question needs a topic, four different options and an answer', () {
      final question = <String, dynamic>{
        'topicId': 1,
        'questionText': 'Q',
        'optionA': 'a',
        'optionB': 'b',
        'optionC': 'c',
        'optionD': 'd',
        'correctOption': 'A',
      };
      expect(checkQuizQuestion(question), isNull);
      expect(checkQuizQuestion({...question, 'topicId': null}),
          'Choose the topic.');
      expect(checkQuizQuestion({...question, 'optionB': 'A'}),
          'The four options must be different.');
      expect(checkQuizQuestion({...question, 'correctOption': null}),
          'Choose the correct answer.');
    });

    testWidgets('a quiz cannot be published until every topic is covered',
        (tester) async {
      await open(
          tester,
          const FinalQuizForm(course: {
            'courseId': 1,
            'studentId': 2,
            'courseTitle': 'Maths',
            'students': ['Ali'],
            'topics': [
              {'topicId': 1, 'topicName': 'Algebra'},
              {'topicId': 2, 'topicName': 'Sets'},
            ],
          }));
      expect(find.text('Topics covered: 0 of 2'), findsOneWidget);
      expect(enabled(tester, 'Review quiz'), isFalse);
    });

    testWidgets('a student answers everything, reviews and submits',
        (tester) async {
      replies['final-quiz/student/4'] = {
        'title': 'Maths final',
        'courseTitle': 'Maths',
        'tutorName': 'Hina',
        'passPercentage': 60,
        'submitted': false,
        'questions': [
          {
            'questionId': 11,
            'questionText': 'One?',
            'topicName': 'Algebra',
            'optionA': 'w',
            'optionB': 'x',
            'optionC': 'y',
            'optionD': 'z',
          }
        ],
      };
      await open(tester, const StudentFinalQuiz(quizId: 4));
      expect(enabled(tester, 'Review answers'), isFalse);
      await tap(tester, find.text('B. x'));
      await tap(tester, find.text('Review answers'));
      await tap(tester, find.text('Submit quiz'));
      await tester.tap(find.text('Confirm'));
      // The button keeps spinning behind the result popup.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(bodies['final-quiz/student/4/submit'], {
        'answers': [
          {'questionId': 11, 'option': 'B'}
        ]
      });
    });

    testWidgets('the tutor list offers a quiz for a finished course',
        (tester) async {
      replies['final-quiz/tutor'] = {
        'passPercentage': 60,
        'courses': [
          {
            'courseId': 1,
            'courseTitle': 'Maths',
            'students': ['Ali'],
            'topics': [],
          }
        ],
        'quizzes': [],
      };
      await open(tester, const TutorFinalQuizzes());
      expect(
          find.text(
              'This course has no topics yet. Ask the Admin to add them first.'),
          findsOneWidget);
      expect(find.text('My final quizzes (pass mark 60%)'), findsOneWidget);
    });
  });
}
