import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/AttendanceHistory.dart';
import 'package:house_of_tutor/ClassCancellationRequestsScreen.dart';
import 'package:house_of_tutor/FeedbackDialog.dart';
import 'package:house_of_tutor/NotificationScreen.dart';
import 'package:house_of_tutor/StudentAttendanceVerify.dart';
import 'package:house_of_tutor/TutorIndividualAttendance.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/auth_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers each request by "METHOD /path".
void serve(Map<String, Object> answers) {
  ApiClient.testClient = MockClient((request) async {
    final answer = answers['${request.method} ${request.url.path}'];
    if (answer == null) return http.Response('{"message":"Not found"}', 404);
    return http.Response.bytes(utf8.encode(jsonEncode(answer)), 200);
  });
}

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

Future<void> openNotification(
    WidgetTester tester, String role, String type, String? route) async {
  SharedPreferences.setMockInitialValues({'role': role});
  AuthStore.instance.role = role;
  addTearDown(() => AuthStore.instance.role = null);
  serve({
    'GET /api/Notification/my-notifications': {
      'notifications': [
        {
          'notificationId': 1,
          'notificationType': type,
          'title': 'Open me',
          'message': 'Details.',
          'isRead': true,
          'createdAt': '2027-01-01T10:00:00',
          'actionRoute': route,
          'actionId': 5
        }
      ]
    },
  });
  await show(tester, const NotificationScreen());
  await tester.tap(find.text('Open me'));
  await wait(tester);
}

Map<String, dynamic> record(int id, String course) => {
      'kind': 'individual',
      'attendanceId': id,
      'courseTitle': course,
      'tutorName': 'Sara',
      'classDate': '2026-12-20',
      'startTime': '10:00:00',
      'endTime': '11:00:00',
      'attendanceStatus': 'Present',
      'verificationStatus': 'Pending',
      'canVerify': true,
      'topics': <Object>[],
    };

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => ApiClient.testClient = null);

  testWidgets('cancellation notifications open the requests', (tester) async {
    await openNotification(tester, 'Tutor', 'ClassCancellationRequested',
        'TutorCancellationRequests');
    final screen = tester.widget<ClassCancellationRequestsScreen>(
        find.byType(ClassCancellationRequestsScreen));
    expect(screen.isTutor, isTrue);
  });

  testWidgets('an admin attendance decision opens the tutor history',
      (tester) async {
    await openNotification(tester, 'Tutor', 'AttendanceRejected', null);
    expect(find.byType(AttendanceHistory), findsOneWidget);
  });

  testWidgets('the notified attendance record is listed first',
      (tester) async {
    serve({
      'GET /api/Attendance/student/attendance/history': [
        record(1, 'Math'),
        record(2, 'Physics'),
      ],
    });
    await show(tester, const StudentAttendanceVerify(attendanceId: 2));
    expect(find.text('2 submission(s) need your decision'), findsOneWidget);
    expect(find.byKey(const ValueKey('notified-record')), findsOneWidget);
    expect(tester.getTopLeft(find.text('Physics')).dy,
        lessThan(tester.getTopLeft(find.text('Math')).dy));
  });

  testWidgets('one-to-one classes are split into to mark and marked',
      (tester) async {
    Map<String, dynamic> item(String name, bool marked) => {
          'requestId': marked ? 1 : 2,
          'studentName': name,
          'courseTitle': 'Math',
          'classDate': '2026-12-20',
          'time': '10:00',
          'isMarked': marked,
          'canMark': true,
          'attendanceStatus': marked ? 'Present' : null,
        };
    serve({
      'GET /api/Attendance/tutor/individual-classes': [
        item('Ali', false),
        item('Hina', true),
      ],
      'GET /api/Attendance/tutor/attendance/history': <Object>[],
    });
    await show(tester, const TutorIndividualAttendance());
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Hina'), findsNothing);
    await tester.tap(find.text('Marked'));
    await wait(tester);
    expect(find.text('Hina'), findsOneWidget);
    expect(find.text('Ali'), findsNothing);
  });

  testWidgets('the feedback dialog keeps the comment when sending fails',
      (tester) async {
    await show(
        tester,
        Scaffold(
          body: FeedbackDialog(
            name: 'Sara',
            course: 'Math\nTopic: Sets',
            color: Colors.teal,
            onSubmit: (rating, comment) async => throw Exception('Server down'),
          ),
        ));
    await tester.enterText(find.byType(TextField), 'Very clear');
    await tester.tap(find.textContaining('Submit'));
    await wait(tester);
    expect(find.text('Server down'), findsOneWidget);
    expect(find.text('Very clear'), findsOneWidget);
  });
}
