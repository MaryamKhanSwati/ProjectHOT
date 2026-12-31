import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/AdminFeedback.dart';
import 'package:house_of_tutor/CourseRestrictionCards.dart';
import 'package:house_of_tutor/CourseRestrictions.dart';
import 'package:house_of_tutor/IndividualMakeups.dart';
import 'package:house_of_tutor/MyFeedbackScreen.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/SlotClock.dart';
import 'package:house_of_tutor/TopicStudy.dart';
import 'package:house_of_tutor/TopicStudyBooking.dart';
import 'package:house_of_tutor/TutorTopicRequests.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<http.Request> requests;

/// Answers each request by "METHOD /path".
void serve(Map<String, Object> answers) {
  ApiClient.testClient = MockClient((request) async {
    requests.add(request);
    final key = '${request.method} ${request.url.path}';
    final answer = answers[key];
    if (answer == null) return http.Response('{"message":"No $key"}', 404);
    return http.Response.bytes(utf8.encode(jsonEncode(answer)), 200);
  });
}

http.Request sent(String method, String path) =>
    requests.lastWhere((r) => r.method == method && r.url.path == path);

Map<String, dynamic> body(http.Request request) =>
    jsonDecode(request.body) as Map<String, dynamic>;

/// Lets requests finish. A spinner behind a message box never settles.
Future<void> wait(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> show(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(1200, 6000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: page));
  await wait(tester);
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await wait(tester);
}

Widget scrolled(Widget child) =>
    Scaffold(body: SingleChildScrollView(child: child));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    requests = [];
  });
  tearDown(() => ApiClient.testClient = null);

  test('the clock has the 14 one-hour slots', () {
    expect(classSlots, hasLength(14));
    expect(classSlots.first.start, '08:00:00');
    expect(classSlots.last.end, '22:00:00');
    expect(classSlots.last.label, '9:00-10:00 pm');
    expect(slotOf('07:00:00'), isNull);
    expect(rupees(12500), 'Rs. 12,500');
  });

  testWidgets('a one-to-one make-up is offered with its missed topics',
      (tester) async {
    serve({
      'GET /api/IndividualMakeup/offers': [],
      'GET /api/IndividualMakeup/tutor/missed': [
        {
          'requestId': 8,
          'courseId': 2,
          'courseTitle': 'Databases',
          'studentId': 3,
          'studentName': 'Omar',
          'classDate': '2026-12-01',
          'time': '9:00-10:00 am',
          'reason': 'Absent',
          'topics': [
            {'topicId': 4, 'topicName': 'Joins'}
          ],
        }
      ],
      'POST /api/IndividualMakeup/tutor/8': {'message': 'Offered.'},
    });
    await show(tester, const IndividualMakeups(tutor: true));
    await tap(tester, find.text('Select subject'));
    await tap(tester, find.text('Databases').last);
    // The only student is chosen already; the topic is not.
    expect(find.text('Send to student'), findsNothing);
    await tap(tester, find.text('Select one or more'));
    await tap(tester, find.text('Joins'));
    await tap(tester, find.text('Done'));

    await tap(tester, find.text('Send to student'));
    expect(find.text('Select the date and time slot.'), findsOneWidget);
    await tap(tester, find.text('Select').first);
    await tap(tester, find.text('OK'));
    await tap(tester, find.byKey(const ValueKey('slot-10')));
    await tap(tester, find.text('Send to student'));

    final record = body(sent('POST', '/api/IndividualMakeup/tutor/8'));
    expect(record['startTime'], '10:00:00');
    expect(record['endTime'], '11:00:00');
    expect(record['topicIds'], [4]);
  });

  group('Admin feedback', () {
    final answers = <String, Object>{
      'GET /api/Admin/all-feedback': [
        {
          'id': 1,
          'rating': 4,
          'feedbackText': 'Good',
          'giverRole': 'Student',
          'giverName': 'Ali',
          'receiverRole': 'Tutor',
          'receiverName': 'Sara',
        }
      ],
      'GET /api/Admin/all-feedback/topics': [],
      'GET /api/Admin/all-feedback/options': {
        'tutors': [
          {'id': 5, 'name': 'Sara'}
        ],
        'students': [],
        'courses': [],
      },
    };

    testWidgets('shows who wrote it and filters by role', (tester) async {
      serve(answers);
      await show(tester, const AdminFeedback());
      expect(find.text('Feedback for: Tutor Sara'), findsOneWidget);
      expect(find.text('Feedback by: Student Ali'), findsOneWidget);

      await tap(tester, find.text('Filters'));
      // Tutor, student, course and "given by" all start at "All".
      await tap(tester, find.text('All').at(3));
      await tap(tester, find.text('Tutors'));
      expect(sent('GET', '/api/Admin/all-feedback').url.query, 'givenBy=Tutor');
      expect(find.text('Filters (1)'), findsNothing); // the panel is open
      await tap(tester, find.text('Hide filters'));
      expect(find.text('Filters (1)'), findsOneWidget);
    });

    testWidgets('the Topics tab has its own list and empty text',
        (tester) async {
      serve(answers);
      await show(tester, const AdminFeedback());
      await tap(tester, find.text('Topics'));
      expect(requests.last.url.path, '/api/Admin/all-feedback/topics');
      expect(find.text('Feedback for: Tutor Sara'), findsNothing);
      expect(find.text('There are currently no feedback submissions recorded.'),
          findsOneWidget);
    });

    testWidgets('a failed load can be tried again', (tester) async {
      serve({});
      await show(tester, const AdminFeedback());
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('No Feedback Found'), findsNothing);
    });
  });

  testWidgets('a topic is rated from the Topics tab', (tester) async {
    serve({
      'GET /api/Feedback/received': {
        'averageRating': 0,
        'totalCount': 0,
        'starCounts': [0, 0, 0, 0, 0],
        'items': [],
      },
      'GET /api/Feedback/given': [],
      'GET /api/Feedback/pending': [],
      'GET /api/Feedback/topics': [
        {
          'classKind': 'Individual',
          'classId': 6,
          'topicId': 4,
          'topicName': 'Joins',
          'courseName': 'Databases',
          'classDate': '2026-12-01',
          'studentId': 3,
          'counterpartName': 'Sara',
          'canGive': true,
          'mine': null,
          'theirs': null,
        }
      ],
      'POST /api/Feedback/topics': {'message': 'Saved.'},
    });
    await show(tester, const MyFeedbackScreen(initialTab: 'Topics'));
    expect(find.text('Joins'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    await tap(tester, find.text('Give Feedback'));
    await tester.enterText(find.byType(TextField), 'Clear');
    await tap(tester, find.textContaining('Submit').last);

    final record = body(sent('POST', '/api/Feedback/topics'));
    expect(record['classKind'], 'Individual');
    expect(record['classId'], 6);
    expect(record['topicId'], 4);
    expect(record['comment'], 'Clear');
  });

  group('Course restriction', () {
    testWidgets('a tutor asks for a restricted course back', (tester) async {
      serve({
        'GET /api/Tutor/restrictions': [
          {
            'restrictionId': 9,
            'courseName': 'Databases',
            'type': 'Manual',
            'reason': 'Low ratings',
            'endAt': null,
          }
        ],
        'POST /api/Tutor/restrictions/9/restoration-request': {
          'message': 'Sent.'
        },
      });
      await show(tester, scrolled(const TutorRestrictionCards()));
      expect(find.text('Databases is restricted'), findsOneWidget);
      expect(find.text('Restricted by the Admin until the Admin restores it.'),
          findsOneWidget);
      await tap(tester, find.text('Send to Admin'));
      expect(find.text('Message needed'), findsOneWidget);
      await tap(tester, find.text('OK'));
      await tester.enterText(find.byType(TextField), 'I improved');
      await tap(tester, find.text('Send to Admin'));
      expect(
          body(sent(
              'POST', '/api/Tutor/restrictions/9/restoration-request')),
          {'message': 'I improved'});
    });

    testWidgets('the student card is empty when it cannot load',
        (tester) async {
      serve({});
      await show(tester, scrolled(const StudentRestrictionCards()));
      expect(find.textContaining('restricted'), findsNothing);
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('the Admin saves the rules', (tester) async {
      serve({
        'GET /api/Admin/restriction-settings': {
          'autoEnabled': false,
          'minFeedback': 5,
          'minRating': 2.5,
          'feedbackDays': 90,
          'failuresNeeded': 2,
          'daysBetween': 7,
          'minComplaints': 2,
          'complaintDays': 90,
          'restrictionDays': 30,
        },
        'PUT /api/Admin/restriction-settings': {'message': 'Saved.'},
      });
      await show(tester, scrolled(const RestrictionRules()));
      expect(find.text('Off: you can still restrict by hand.'), findsOneWidget);
      await tap(tester, find.byType(Switch));
      await tap(tester, find.text('Save rules'));
      await tap(tester, find.text('Confirm'));
      final saved = body(sent('PUT', '/api/Admin/restriction-settings'));
      expect(saved['autoEnabled'], true);
      expect(saved['minRating'], 2.5);
      expect(saved['restrictionDays'], 30);
    });
  });

  group('Topic study', () {
    testWidgets('the student picks a topic and sees a suggestion',
        (tester) async {
      serve({
        'GET /api/Student/topic-study/courses': [
          {
            'courseId': 2,
            'courseName': 'Databases',
            'topics': [
              {'topicId': 4, 'topicName': 'Joins'}
            ],
          }
        ],
        'GET /api/Student/topic-study': [
          {
            'topicRequestId': 1,
            'topicName': 'Indexes',
            'status': 'Suggested',
            'sessions': [],
          }
        ],
        'PUT /api/Student/topic-study/1/suggestion': {'message': 'Booked.'},
      });
      await show(tester, const TopicStudyScreen());
      bool canSearch() =>
          tester
              .widget<AttendanceButton>(find.widgetWithText(
                  AttendanceButton, 'Find Non-Visiting Tutor'))
              .onPressed !=
          null;
      expect(canSearch(), isFalse);
      await tap(tester, find.text('Choose an enrolled course'));
      await tap(tester, find.text('Databases'));
      await tap(tester, find.text('Choose the topic'));
      await tap(tester, find.text('Joins'));
      expect(canSearch(), isTrue);

      await tap(tester, find.text('Accept these times'));
      expect(body(sent('PUT', '/api/Student/topic-study/1/suggestion')),
          {'accept': true});
    });

    testWidgets('a tutor must give a reason to reject', (tester) async {
      serve({
        'GET /api/Tutor/topic-study': [
          {
            'topicRequestId': 1,
            'topicName': 'Joins',
            'status': 'Pending',
            'sessionCount': 1,
            'sessions': [
              {'date': '2027-01-05', 'time': '9:00-10:00 am'}
            ],
          }
        ],
        'PUT /api/Tutor/topic-study/1/reject': {'message': 'Rejected.'},
      });
      await show(tester, scrolled(const TutorTopicRequests()));
      await tap(tester, find.text('Reject'));
      await tap(tester, find.text('Confirm rejection'));
      expect(requests.where((r) => r.method == 'PUT'), isEmpty);
      await tester.enterText(find.byType(TextField), 'No time');
      await wait(tester);
      await tap(tester, find.text('Confirm rejection'));
      expect(body(sent('PUT', '/api/Tutor/topic-study/1/reject')),
          {'reason': 'No time'});
    });

    testWidgets('a tutor card sends the chosen sessions', (tester) async {
      serve({
        'GET /api/Student/topic-study/slots': {
          'hourlyFee': 500,
          'normalHourlyFee': 500,
          'multiplier': 1,
          'teachingMode': 'Non-Visiting',
          'slots': [
            {'time': '9:00-10:00 am'}
          ],
        },
        'POST /api/Student/topic-study': {'message': 'Waiting for the tutor.'},
      });
      await show(
          tester,
          scrolled(const TopicBookingButton(
            tutorId: 5,
            tutorName: 'Sara',
            topic: TopicRequestInfo(
                courseId: 2,
                topicId: 4,
                topicName: 'Joins',
                level: 'Medium',
                sessions: 1),
          )));
      await tap(tester, find.text('Request 1 session(s) on this topic'));
      expect(find.text('Estimated fee: Rs. 500'), findsOneWidget);
      await tap(tester, find.text('Select').first);
      await tap(tester, find.text('OK'));
      await tap(tester, find.text('Choose a free hour'));
      await tap(tester, find.text('9:00-10:00 am'));
      await tap(tester, find.text('Send request'));

      final record = body(sent('POST', '/api/Student/topic-study'));
      expect(record['tutorId'], 5);
      expect(record['level'], 'Medium');
      expect(record['slots'], hasLength(1));
      expect(record['slots'][0]['time'], '9:00-10:00 am');
    });
  });
}
