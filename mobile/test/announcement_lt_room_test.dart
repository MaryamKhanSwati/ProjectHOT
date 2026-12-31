// Announcement notifications and LT room allocation. The API is faked with
// responses in the shape the backend controllers return.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/Announcements.dart';
import 'package:house_of_tutor/GroupClassList.dart';
import 'package:house_of_tutor/NotificationScreen.dart';
import 'package:house_of_tutor/ReschedulePicker.dart';
import 'package:house_of_tutor/StudentFindNonVisitingTutor.dart';
import 'package:house_of_tutor/StudentGroup.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Map<String, Object? Function(http.Request)> routes;
  late Map<String, dynamic> bodies;

  setUp(() {
    bodies = {};
    routes = {};
    ApiClient.testClient = MockClient((request) async {
      final key = '${request.method} ${request.url.path}';
      if (request.body.isNotEmpty) bodies[key] = jsonDecode(request.body);
      final handler = routes[key];
      final result = handler?.call(request);
      if (result is http.Response) return result;
      return http.Response(jsonEncode(result ?? {}), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
  });

  void signIn(String role) => SharedPreferences.setMockInitialValues(
      {'token': 't', 'userId': 1, 'role': role, 'fullName': 'A'});

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// A narrow phone, so that a row that overflows fails the test.
  Future<void> open(WidgetTester tester, Widget page,
      {Size size = const Size(360, 4000)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: page));
    await settle(tester);
  }

  const announcements = [
    {
      'announcementId': 3,
      'title': 'Exam week',
      'message': 'Exams start on Monday.',
      'audience': 'Student',
      'createdDate': '2026-12-20T09:00:00',
    },
    {
      'announcementId': 2,
      'title': 'Holiday',
      'message': 'Closed on Friday.',
      'audience': 'All',
      'createdDate': '2026-12-01T09:00:00',
    },
  ];

  for (final (role, isParent) in [
    ('Student', false),
    ('Tutor', false),
    ('Parent', true),
  ]) {
    testWidgets('$role: an announcement notification opens the list',
        (tester) async {
      signIn(role);
      var read = false;
      routes['GET /api/Notification/my-notifications'] = (_) => {
            'notifications': [
              {
                'notificationId': 9,
                'notificationType': 'Announcement',
                'title': 'Exam week',
                'message': 'Exams start on Monday.',
                'isRead': read,
                'actionRoute': 'Announcements',
                'actionId': 3,
              },
            ],
          };
      routes['PUT /api/Notification/mark-read/9'] = (_) {
        read = true;
        return null;
      };
      routes['GET /api/Announcement'] = (_) => announcements;

      await open(tester, const NotificationScreen());
      expect(find.text('Announcement'), findsOneWidget);
      expect(find.text('All (1)'), findsOneWidget);
      expect(find.text('Unread (1)'), findsOneWidget);
      expect(find.byIcon(Icons.campaign), findsOneWidget);

      await tester.tap(find.text('Exam week'));
      await settle(tester);
      expect(read, isTrue);
      final screen = tester
          .widget<AnnouncementsScreen>(find.byType(AnnouncementsScreen));
      expect(screen.isParent, isParent);
      expect(screen.canEdit, isFalse);
      expect(find.text(isParent ? 'For students' : 'Students'), findsOneWidget);
    });
  }

  testWidgets('unread filter shows its own empty state', (tester) async {
    signIn('Student');
    routes['GET /api/Notification/my-notifications'] = (_) => {
          'notifications': [
            {
              'notificationId': 1,
              'notificationType': 'Announcement',
              'title': 'Old',
              'message': 'Read already',
              'isRead': true,
            },
          ],
        };
    await open(tester, const NotificationScreen(),
        size: const Size(360, 800));
    await tester.tap(find.text('Unread (0)'));
    await settle(tester);
    expect(find.text('No unread notifications'), findsOneWidget);
    expect(find.text('Old'), findsNothing);
  });

  testWidgets('a failed notification list can be retried', (tester) async {
    signIn('Student');
    var fail = true;
    routes['GET /api/Notification/my-notifications'] = (_) => fail
        ? http.Response('{"message":"Server down"}', 500)
        : {'notifications': []};
    await open(tester, const NotificationScreen(),
        size: const Size(360, 800));
    expect(find.text('Could not load notifications'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('You’re all caught up'), findsOneWidget);
  });

  testWidgets('readers search the announcements', (tester) async {
    signIn('Student');
    routes['GET /api/Announcement'] = (_) => announcements;
    await open(tester, const AnnouncementsScreen());
    expect(find.text('2 announcements'), findsOneWidget);
    expect(find.text('LATEST'), findsOneWidget);
    expect(find.text('20 Dec 2026'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'friday');
    await settle(tester);
    expect(find.text('1 announcement matching “friday”'), findsOneWidget);
    expect(find.text('LATEST'), findsNothing);

    await tester.enterText(find.byType(TextField), 'nothing');
    await settle(tester);
    expect(find.text('No matching announcements'), findsOneWidget);
    await tester.tap(find.text('Clear Search'));
    await settle(tester);
    expect(find.text('2 announcements'), findsOneWidget);
  });

  testWidgets('admin posts and edits an announcement', (tester) async {
    signIn('Admin');
    routes['GET /api/Announcement'] = (_) => announcements;
    await open(tester, const AnnouncementsScreen(canEdit: true));

    await tester.tap(find.text('Post'));
    await settle(tester);
    expect(find.text('Enter a title and a message.'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await settle(tester);

    await tester.enterText(find.byType(TextField).first, 'New');
    await tester.enterText(find.byType(TextField).last, 'Body');
    await tester.tap(find.text('Post'));
    await settle(tester);
    expect(bodies['POST /api/Announcement'],
        {'title': 'New', 'message': 'Body', 'audience': 'All'});

    await tester.tap(find.text('Edit').first);
    await settle(tester);
    expect(find.text('Edit announcement'), findsOneWidget);
    await tester.tap(find.text('Save changes'));
    await settle(tester);
    expect(bodies['PUT /api/Announcement/3']['audience'], 'Student');
    expect(find.text('New announcement'), findsOneWidget);
  });

  testWidgets('a full room offers other times', (tester) async {
    signIn('Tutor');
    routes['POST /api/Tutor/create-reschedule'] = (_) => http.Response(
        jsonEncode({
          'message': 'No LT room is free at this time.',
          'suggestions': [
            {
              'date': '2030-01-07',
              'time': '1:00-2:00 pm',
              'startTime': '13:00',
              'roomName': 'LT-2',
            },
          ],
        }),
        400);
    await open(
        tester,
        Scaffold(
          body: ManualScheduleForm(
              side: 'Tutor',
              requestId: 5,
              type: 'Reschedule',
              onSent: () {}),
        ));

    // Today's date picker, then a class slot on the clock.
    await tester.tap(find.text('Select'));
    await settle(tester);
    await tester.tap(find.text('OK'));
    await settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('slot-9')));
    await tester.tap(find.byKey(const ValueKey('slot-9')));
    await settle(tester);

    await tester.tap(find.text('Send reschedule request'));
    await settle(tester);
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(find.text('Times with a free LT room'), findsOneWidget);
    const label = 'Monday, 7 Jan 2030, 1:00-2:00 pm · LT-2';
    await tester.tap(find.text(label));
    await settle(tester);

    await tester.tap(find.text('Send reschedule request'));
    await settle(tester);
    expect(bodies['POST /api/Tutor/create-reschedule'], {
      'parentRequestId': 5,
      'newClassDate': '2030-01-07',
      'time': '13:00',
      'isManual': true,
    });
  });

  testWidgets('group classes show the room and can be moved', (tester) async {
    signIn('Student');
    routes['GET /api/Attendance/student/groups/4/classes'] = (_) => [
          {
            'requestId': 11,
            'status': 'Accepted',
            'roomName': 'LT-1',
            'classDate': '2030-01-07',
            'startTime': '13:00:00',
            'endTime': '14:00:00',
          },
        ];
    await open(
        tester, const GroupClassList(studyGroupId: 4, groupName: 'Group'));
    expect(find.text('LT Room: LT-1'), findsOneWidget);
    expect(find.text('Reschedule'), findsOneWidget);
    expect(find.text('Preschedule'), findsOneWidget);
  });

  testWidgets('an invitation lists every class and its room', (tester) async {
    signIn('Student');
    routes['GET /api/Student/my-group-invitations'] = (_) => {
          'invitations': [
            {
              'invitationId': 1,
              'studyGroupId': 2,
              'groupName': 'Study Circle',
              'weeklyClasses': [
                {
                  'classDay': 'Monday',
                  'classTime': '1:00-2:00 pm',
                  'ltRoomName': 'LT-1',
                },
                {'classDay': 'Friday', 'classTime': '2:00-3:00 pm'},
              ],
            },
          ],
        };
    await open(tester, const StudentGroup(), size: const Size(420, 4000));
    await tester.tap(find.textContaining('Invitations').first);
    await settle(tester);
    expect(find.textContaining('Class 1'), findsOneWidget);
    expect(find.textContaining('Class 2'), findsOneWidget);
    expect(find.textContaining('LT-1'), findsOneWidget);
    expect(find.textContaining('Not assigned yet'), findsOneWidget);
  });

  testWidgets('non-visiting slots show their LT room', (tester) async {
    signIn('Student');
    routes['GET /api/Student/search-non-visiting-tutors'] = (_) => {
          'required_slots_per_week': 2,
          'tutors': [
            {
              'tutor_id': 7,
              'tutor_name': 'Sara',
              'common_slots': [
                {
                  'day': 'Monday',
                  'time': '1:00-2:00 pm',
                  'is_available': true,
                  'lt_room_name': 'LT-1',
                  'lt_room_capacity': 30,
                  'lt_booked_count': 5,
                  'lt_remaining_capacity': 25,
                },
                {
                  'day': 'Friday',
                  'time': '2:00-3:00 pm',
                  'is_available': true,
                  'in_my_schedule': false,
                  'lt_room_name': 'LT-2',
                },
              ],
            },
          ],
        };
    routes['GET /api/Student/tutor-leaves'] = (_) => [];
    await open(
      tester,
      const StudentFindTutorNonVisiting(courseId: 1, courseName: 'Maths'),
      size: const Size(800, 5000),
    );
    expect(find.text('Matches your schedule'), findsOneWidget);
    expect(find.text("Tutor's other free slots"), findsOneWidget);
    expect(find.text('LT-1 · booked 5/30 · 25 free'), findsOneWidget);
    expect(find.text('Selected slots: 0 / 2 per week'), findsOneWidget);

    await tester.tap(find.text('LT-1 · booked 5/30 · 25 free'));
    await settle(tester);
    expect(find.text('Selected slots: 1 / 2 per week'), findsOneWidget);
  });
}
