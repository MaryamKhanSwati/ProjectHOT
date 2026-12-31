import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/ReschedulePicker.dart';
import 'package:house_of_tutor/ScheduleRequestsScreen.dart';
import 'package:house_of_tutor/ScheduleUi.dart';
import 'package:house_of_tutor/TutorLeaveInfo.dart';
import 'package:house_of_tutor/TutorLeaveScreen.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records "METHOD path" and body of every call, answering from [routes].
final List<(String, Map<String, dynamic>?)> calls = [];

void serve(Map<String, Object> routes) {
  ApiClient.testClient = MockClient((request) async {
    final key = '${request.method} ${request.url.path}';
    calls.add((
      request.url.hasQuery ? '$key?${request.url.query}' : key,
      request.body.isEmpty
          ? null
          : jsonDecode(request.body) as Map<String, dynamic>,
    ));
    final answer = routes[key];
    if (answer == null) return http.Response('{"message":"no route"}', 404);
    if (answer is http.Response) return answer;
    return http.Response(jsonEncode(answer), 200);
  });
}

Future<void> open(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(1200, 3600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: page));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

Widget sheetHost(String side, String type, ScheduleSheetStyle style) =>
    Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showScheduleSheet(context,
              side: side, requestId: 7, type: type, style: style),
          child: const Text('open'),
        ),
      ),
    );

const slot = {
  'day': 'Tuesday',
  'time': '5:00-6:00 pm',
  'classDate': '2027-01-05T00:00:00',
};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    clearTutorLeaveCache();
  });
  tearDown(() => ApiClient.testClient = null);

  group('rules', () {
    test('the weekday comes from the date', () {
      expect(weekdayName(DateTime(2026, 12, 28)), 'Monday');
      expect(weekdayName(DateTime(2027, 1, 3)), 'Sunday');
    });

    test('manual date limits', () {
      final now = DateTime(2026, 12, 28, 15);
      expect(manualProblem('Reschedule', '', '10:00:00', now),
          'Choose both the date and the time slot.');
      expect(manualProblem('Reschedule', '2026-12-28', '10:00:00', now),
          'Choose a date after today.');
      expect(manualProblem('Reschedule', '2026-12-29', '10:00:00', now), isNull);
      expect(manualProblem('Preschedule', '2026-12-28', '10:00:00', now), isNull);
      expect(manualProblem('Preschedule', '2026-12-27', '10:00:00', now),
          'Choose a date that has not passed.');
    });

    test('leave form validation and body', () {
      final form = LeaveForm();
      expect(form.problem, 'Choose the start and end date.');
      form
        ..startDate = '2027-01-05'
        ..endDate = '2027-01-04';
      expect(form.problem, 'The end date cannot be before the start date.');
      form
        ..endDate = '2027-01-06'
        ..partial = true
        ..startTime = '10:00:00'
        ..endTime = '10:00:00';
      expect(form.problem, 'The end time must be after the start time.');
      form.endTime = '12:00:00';
      expect(form.problem, 'Choose a reason.');
      form.reason = 'Vacation';
      expect(form.problem, isNull);
      expect(form.toBody()['startTime'], '10:00');
      form
        ..weekly = true
        ..weekDay = 'Sun';
      expect(form.toBody()['startDate'], isNull);
      expect(form.toBody()['weekDay'], 'Sun');
    });

    test('which slots a leave covers', () {
      final weekly = {'weekDay': 'Tue', 'startTime': null, 'endTime': null};
      expect(weeklyOffCovers([weekly], 'Tuesday', '5:00-6:00 pm'), isTrue);
      expect(weeklyOffCovers([weekly], 'Monday', '5:00-6:00 pm'), isFalse);

      final holiday = {
        'weekDay': null,
        'startDate': '2027-01-05',
        'endDate': '2027-01-05',
        'startTime': '09:00',
        'endTime': '12:00',
      };
      expect(holidayMovesAClass(holiday, 'Tuesday', '11:00-12:00 pm'), isTrue);
      expect(holidayMovesAClass(holiday, 'Tuesday', '5:00-6:00 pm'), isFalse);
      expect(holidayMovesAClass(holiday, 'Friday', '10:00-11:00 am'), isFalse);
    });
  });

  group('scheduling sheet', () {
    testWidgets('a free slot is confirmed, then sent', (tester) async {
      serve({
        'GET /api/Tutor/available-slots/7/Reschedule': {
          'availableSlots': [slot]
        },
        'POST /api/Tutor/create-reschedule': {'message': 'Sent.'},
      });
      await open(tester,
          sheetHost('Tutor', 'Reschedule', ScheduleSheetStyle.tutorDialog));
      await tap(tester, 'open');
      expect(find.text('1 available slot'), findsOneWidget);
      expect(find.text('05 Jan 2027'), findsOneWidget);

      await tap(tester, '05 Jan 2027');
      expect(find.text('Confirm Reschedule'), findsOneWidget);
      expect(calls.where((c) => c.$1.startsWith('POST')), isEmpty);
      await tap(tester, 'Confirm');

      final post = calls.singleWhere((c) => c.$1.startsWith('POST'));
      expect(post.$2, {
        'parentRequestId': 7,
        'newClassDate': '2027-01-05T00:00:00',
        'day': 'Tuesday',
        'time': '5:00-6:00 pm',
      });
      await tap(tester, 'OK');
      expect(find.text('Select Available Slot'), findsNothing);
    });

    testWidgets('date and time are picked, not typed', (tester) async {
      serve({
        'GET /api/Student/available-slots/7/Preschedule': {
          'availableSlots': []
        },
        'POST /api/Student/create-preschedule': {'message': 'Sent.'},
      });
      await open(
          tester,
          sheetHost('Student', 'Preschedule',
              ScheduleSheetStyle.studentAllClasses));
      await tap(tester, 'open');
      expect(find.text('No Available Slots'), findsOneWidget);
      await tap(tester, 'Date & time');
      expect(find.byType(TextField), findsNothing);

      await tap(tester, 'Select'); // date: the dialog opens on today
      await tap(tester, 'OK');
      // time: one of the class slots on the clock
      await tester.ensureVisible(find.byKey(const ValueKey('slot-9')));
      await tester.tap(find.byKey(const ValueKey('slot-9')));
      await tester.pumpAndSettle();

      final today = DateTime.now();
      expect(find.text('${weekdayName(today)}, ${niceDate(toApiDate(today))}'),
          findsOneWidget);
      await tap(tester, 'Send preschedule request');

      final body = calls.singleWhere((c) => c.$1.startsWith('POST')).$2!;
      expect(body['parentRequestId'], 7);
      expect(body['newClassDate'], toApiDate(today));
      expect(body['time'], '09:00');
      expect(body['isManual'], true);
      expect(body.containsKey('day'), isFalse);
      expect(find.text('Request sent'), findsOneWidget);
    });

    testWidgets('a refusal shows the server message and keeps the sheet',
        (tester) async {
      serve({
        'GET /api/Student/available-slots/7/Reschedule': {
          'availableSlots': [slot]
        },
        'POST /api/Student/create-reschedule': http.Response(
            '{"message":"A request to move this class is already pending."}',
            400),
      });
      await open(
          tester,
          sheetHost('Student', 'Reschedule',
              ScheduleSheetStyle.studentAllClasses));
      await tap(tester, 'open');
      await tap(tester, '05 Jan 2027');
      expect(find.text('A request to move this class is already pending.'),
          findsOneWidget);
      await tap(tester, 'OK');
      expect(find.text('Re-Schedule Class'), findsOneWidget);
    });
  });

  group('schedule requests', () {
    Map<String, Object> request(String type) => {
          'requests': [
            {
              'requestId': 11,
              'type': type,
              'status': 'Pending',
              'initiatedBy': 'Tutor',
              'canRespond': true,
              'course': 'Math',
              'otherName': 'Ali',
              'originalDate': '2027-01-12',
              'originalTime': '5:00-6:00 pm',
              'proposedDate': '2027-01-05',
              'proposedTime': '5:00-6:00 pm',
            }
          ]
        };

    testWidgets('a student accepts with POST', (tester) async {
      serve({
        'GET /api/Student/schedule-requests': request('Preschedule'),
        'POST /api/Student/accept-preschedule/11': {'message': 'Done.'},
      });
      await open(tester, const ScheduleRequestsScreen(role: 'Student'));
      expect(find.text('Proposed: 5 Jan 2027, 5:00-6:00 pm'), findsOneWidget);
      await tap(tester, 'Accept');
      await tap(tester, 'Accept');
      expect(calls.map((c) => c.$1),
          contains('POST /api/Student/accept-preschedule/11'));
    });

    testWidgets('a tutor rejects with PUT, and tabs filter', (tester) async {
      serve({
        'GET /api/Tutor/schedule-requests': request('Reschedule'),
        'PUT /api/Tutor/reject-re-and-pre-schedule-request/11': {
          'message': 'Request rejected'
        },
      });
      await open(tester, const ScheduleRequestsScreen(role: 'Tutor'));
      await tap(tester, 'Rejected');
      expect(find.text('No rejected requests.'), findsOneWidget);
      await tap(tester, 'Pending');
      await tap(tester, 'Reject');
      await tap(tester, 'Reject');
      expect(calls.map((c) => c.$1),
          contains('PUT /api/Tutor/reject-re-and-pre-schedule-request/11'));
    });
  });

  group('holidays and leave', () {
    const empty = {'current': [], 'upcoming': [], 'past': [], 'weekly': []};

    testWidgets('booked classes are shown before the leave is saved',
        (tester) async {
      const affected = {
        'affected': [
          {
            'requestId': 3,
            'kind': 'One-to-one',
            'date': '2027-01-05',
            'time': '5:00-6:00 pm',
            'course': 'Math',
            'students': ['Ali'],
            'canMove': true,
            'moveRequested': false,
          }
        ]
      };
      serve({
        'GET /api/Tutor/leaves': empty,
        'POST /api/Tutor/leaves/check': affected,
        'POST /api/Tutor/leaves': {'message': 'Leave saved.', ...affected},
      });
      await open(tester, const TutorLeaveScreen());
      expect(find.text('No leave here.'), findsOneWidget);
      await tap(tester, 'Add leave');
      await tap(tester, 'Save leave');
      expect(find.text('Choose a reason.'), findsOneWidget);
      await tap(tester, 'OK');
      await tap(tester, 'Choose reason');
      await tap(tester, 'Vacation');

      await tap(tester, 'Save leave');
      expect(find.textContaining('They will NOT be cancelled'), findsOneWidget);
      expect(calls.map((c) => c.$1),
          isNot(contains('POST /api/Tutor/leaves')));

      await tap(tester, 'Save leave anyway');
      final post = calls.singleWhere((c) => c.$1 == 'POST /api/Tutor/leaves');
      expect(post.$2!['reason'], 'Vacation');
      expect(post.$2!['startDate'], toApiDate(DateTime.now()));
      await tap(tester, 'OK');
      expect(find.text('Keep as scheduled'), findsOneWidget);
      await tap(tester, 'Keep as scheduled');
      expect(find.text('Kept as scheduled.'), findsOneWidget);
    });

    testWidgets('delete asks first', (tester) async {
      serve({
        'GET /api/Tutor/leaves': {
          ...empty,
          'upcoming': [
            {
              'leaveId': 4,
              'startDate': '2027-01-05',
              'endDate': '2027-01-06',
              'type': 'Full Day',
              'reason': 'Vacation',
              'status': 'Upcoming',
              'canEdit': true,
              'canDelete': true,
            }
          ]
        },
        'DELETE /api/Tutor/leaves/4': {'message': 'Leave removed.'},
      });
      await open(tester, const TutorLeaveScreen());
      expect(find.text('5 Jan 2027 to 6 Jan 2027'), findsOneWidget);
      await tap(tester, 'Delete');
      expect(calls.map((c) => c.$1),
          isNot(contains('DELETE /api/Tutor/leaves/4')));
      await tap(tester, 'Remove');
      expect(calls.map((c) => c.$1), contains('DELETE /api/Tutor/leaves/4'));
    });

    testWidgets('students see the unavailable box', (tester) async {
      serve({
        'GET /api/Student/tutor-leaves': http.Response(
            jsonEncode([
              {'tutorId': 2, 'weekDay': 'Tue', 'startDate': '2026-12-01'}
            ]),
            200),
      });
      await open(
          tester,
          const Scaffold(
              body: TutorLeaveInfo(
                  tutorId: 2, day: 'Tuesday', time: '5:00-6:00 pm')));
      expect(find.text("Unavailable: the tutor's weekly day off."),
          findsOneWidget);
      expect(isWeeklyDayOff(2, 'Tuesday', '5:00-6:00 pm'), isTrue);
    });
  });
}
