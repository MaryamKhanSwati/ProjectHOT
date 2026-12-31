import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/AdminPerformance.dart';
import 'package:house_of_tutor/AdminSettings.dart';
import 'package:house_of_tutor/LearningGoals.dart';
import 'package:house_of_tutor/LocationMap.dart';
import 'package:house_of_tutor/MapLocationScreen.dart';
import 'package:house_of_tutor/NotificationScreen.dart';
import 'package:house_of_tutor/PeriodGroups.dart';
import 'package:house_of_tutor/PlanLabels.dart';
import 'package:house_of_tutor/ProfilePhoto.dart';
import 'package:house_of_tutor/Punctuality.dart';
import 'package:house_of_tutor/StudentAddCourses.dart';
import 'package:house_of_tutor/StudentDrawer.dart';
import 'package:house_of_tutor/TopTutorsScreen.dart';
import 'package:house_of_tutor/TutorRecord.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/auth_store.dart';
import 'package:house_of_tutor/services/limits.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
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

  test('plan names, weeks and months', () {
    expect(planLabel(1), 'Normal: 16 x 1');
    expect(planLabel('2'), 'Medium: 8 x 2');
    expect(planLabel(4), 'Fast: 4 x 4');
    expect(planLabel(null), 'Normal: 16 x 1');
    // 6 December 2026 is a Sunday, so it closes the week of 30 November.
    expect(periodOf('2026-12-06', 'Weekly').label, '30 Nov - 6 Dec 2026');
    expect(periodOf('2026-12-07', 'Weekly').label, '7 Dec - 13 Dec 2026');
    expect(periodOf('2026-12-07', 'Monthly').label, 'Dec 2026');
    expect(periodOf(null, 'Monthly').label, 'No date');
    final groups = groupByPeriod<Map<String, dynamic>>([
      {'d': '2026-11-02', 'r': 2},
      {'d': '2026-12-02', 'r': 5},
      {'d': '2026-12-03', 'r': 4},
    ], 'Monthly', (i) => i['d'], (i) => i['r']);
    expect(periodSummary(groups.first),
        'Dec 2026 · 2 feedback · average 4.5/5');
    expect(periodSummary(groups.last), 'Nov 2026 · 1 feedback · average 2.0/5');
  });

  test('photo links, money and the satisfied question', () {
    expect(photoUrl(null), isNull);
    expect(photoUrl('/uploads/a.jpg'), endsWith('/uploads/a.jpg'));
    expect(money(1050), 'Rs 1,050');
    expect(needsSatisfaction({'missingMinutes': 0}), isFalse);
    expect(needsSatisfaction({'missingMinutes': 12}), isTrue);
    expect(needsSatisfaction({'timeInQuestion': true}), isTrue);
    expect(isInPakistan(33.6, 73.0), isTrue);
    expect(isInPakistan(51.5, -0.1), isFalse);
    expect(toPoint('', null), isNull);
  });

  testWidgets('admin settings are loaded and saved', (tester) async {
    serve({
      'GET /api/Admin/settings': {...defaultLimits, 'quizPassPercentage': 50},
      'PUT /api/Admin/settings': {'message': 'Settings saved.'},
      'GET /api/Auth/limits': defaultLimits,
    });
    await show(tester, const AdminSettings());
    await tap(tester, find.textContaining('Save').last);
    final saved = body(sent('PUT', '/api/Admin/settings'));
    expect(saved['studentsPerGroup'], defaultLimits['studentsPerGroup']);
    expect(saved['quizPassPercentage'], 50);
  });

  testWidgets('a late class fee is chosen once', (tester) async {
    serve({
      'GET /api/TutorPerformance/fee-choices': [
        {
          'choiceId': 7,
          'tutorName': 'Sara',
          'studentName': 'Omar',
          'classDate': '2026-12-01',
          'startTime': '09:00:00',
          'scheduledMinutes': 60,
          'taughtMinutes': 45,
          'missingMinutes': 15,
          'fullAmount': 1000,
          'deduction': 250,
          'adjustedAmount': 750,
          'choice': null,
          'canChoose': true,
          'dueBy': '2026-12-08T00:00:00',
        }
      ],
      'PUT /api/TutorPerformance/fee-choices/7': {'message': 'Saved.'},
    });
    await show(tester, scrolled(const FeeChoices()));
    expect(find.text('Sara was late'), findsOneWidget);
    expect(find.text('Adjusted fee: Rs 750'), findsOneWidget);
    await tap(tester, find.text('Fee Adjustment Rs 750'));
    expect(find.text('Fee Adjustment?'), findsOneWidget);
    await tap(tester, find.text('Confirm'));
    expect(body(sent('PUT', '/api/TutorPerformance/fee-choices/7')),
        {'choice': 'Adjustment'});
  });

  testWidgets('a tutor marks arrival', (tester) async {
    serve({
      'GET /api/TutorPerformance/tutor/today': [
        {
          'courseTitle': 'Databases',
          'startTime': '09:00:00',
          'endTime': '10:00:00',
          'students': ['Omar'],
          'canArrive': true,
          'canEnd': false,
        }
      ],
      'POST /api/TutorPerformance/tutor/arrive': {'message': 'Saved.'},
    });
    await show(tester, scrolled(const ClassTiming()));
    expect(find.text('End class'), findsNothing);
    await tap(tester, find.text('I have arrived'));
    expect(body(sent('POST', '/api/TutorPerformance/tutor/arrive')),
        {'startTime': '09:00:00'});
  });

  testWidgets('a tutor disputes a report with a reply', (tester) async {
    serve({
      'GET /api/TutorPerformance/tutor/my-record': {
        'warnings': [],
        'incidents': [
          {
            'incidentId': 4,
            'incidentType': 'Late',
            'minutes': 20,
            'classDate': '2026-12-01',
            'startTime': '09:00:00',
            'endTime': '10:00:00',
            'status': 'Reported',
            'canReply': true,
          }
        ],
      },
      'PUT /api/TutorPerformance/tutor/incidents/4/reply': {'message': 'Sent.'},
    });
    await show(tester, const TutorRecord());
    expect(find.text('No warnings.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'I was on time');
    await tap(tester, find.text('Dispute'));
    expect(
        body(sent('PUT', '/api/TutorPerformance/tutor/incidents/4/reply')),
        {'accept': false, 'note': 'I was on time'});
  });

  testWidgets('the admin needs a note to decide a report', (tester) async {
    serve({
      'GET /api/Admin/incidents': [
        {
          'incidentId': 9,
          'tutorName': 'Sara',
          'incidentType': 'Late',
          'minutes': 10,
          'classDate': '2026-12-01',
          'startTime': '09:00:00',
          'endTime': '10:00:00',
          'status': 'Disputed',
        }
      ],
    });
    await show(tester, scrolled(const AdminReports()));
    await tap(tester, find.text('Confirm report'));
    expect(find.text('Write why you decide this.'), findsOneWidget);
    expect(requests.where((r) => r.method == 'PUT'), isEmpty);
  });

  testWidgets('the location view draws a red pin, or says none is set',
      (tester) async {
    await show(tester, scrolled(const LocationView(latitude: null, longitude: null)));
    expect(find.text('Location not set.'), findsOneWidget);
    await show(tester,
        scrolled(const LocationView(latitude: 33.6, longitude: 73.0)));
    expect(find.byKey(const ValueKey('red-pin')), findsOneWidget);
    expect(find.textContaining('33.6'), findsNothing);
  });

  // ---------------------------------------------------------- map screen

  /// Opens the map from a page and keeps what it returns.
  Future<LatLng? Function()> openMap(WidgetTester tester,
      {LatLng? from}) async {
    LatLng? chosen;
    await show(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => chosen = await Navigator.push<LatLng>(
              context,
              MaterialPageRoute(
                  builder: (_) => MapLocationScreen(initialLocation: from))),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await wait(tester);
    return () => chosen;
  }

  LatLng pin(WidgetTester tester) =>
      tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers.single.point;

  testWidgets('the map moves the red pin, hides coordinates and returns it',
      (tester) async {
    const start = LatLng(33.6844, 73.0479);
    final chosen = await openMap(tester, from: start);
    expect(find.byKey(const ValueKey('red-pin')), findsOneWidget);
    expect(find.text('LAT'), findsNothing);
    expect(find.text('LNG'), findsNothing);
    expect(find.textContaining(RegExp(r'\d+\.\d{3}')), findsNothing);

    final map = tester.getCenter(find.byType(FlutterMap));
    await tester.tapAt(map + const Offset(80, 60));
    await tester.pump(const Duration(milliseconds: 400));
    await wait(tester);
    final moved = pin(tester);
    expect(moved.longitude, greaterThan(start.longitude));
    expect(moved.latitude, lessThan(start.latitude));
    // The tip of the pin is where the map was tapped.
    final box = tester.getRect(find.byKey(const ValueKey('red-pin')));
    expect((box.bottomCenter - (map + const Offset(80, 60))).distance,
        lessThan(2));

    await tap(tester, find.text('Confirm Location'));
    expect(chosen(), moved);
  });

  testWidgets('the map refuses a point outside Pakistan', (tester) async {
    const delhi = LatLng(28.6139, 77.95);
    final chosen = await openMap(tester, from: delhi);
    await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
    await tester.pump(const Duration(milliseconds: 400));
    await wait(tester);
    expect(find.text('Outside Pakistan'), findsOneWidget);
    await tap(tester, find.text('OK'));
    await tap(tester, find.text('Confirm Location'));
    expect(find.text('Outside Pakistan'), findsOneWidget);
    expect(chosen(), isNull);
  });

  testWidgets('the map searches for a place in Pakistan', (tester) async {
    final searches = <Uri>[];
    Object answer = [
      {
        'lat': '31.5656822',
        'lon': '74.3141829',
        'display_name': 'Lahore, Punjab, Pakistan',
        'address': {'country_code': 'pk'}
      },
      {
        'lat': '28.6',
        'lon': '77.2',
        'display_name': 'Delhi, India',
        'address': {'country_code': 'in'}
      },
    ];
    var status = 200;
    await http.runWithClient(() async {
      final chosen = await openMap(tester);
      await tester.enterText(find.byType(TextField), 'la');
      await wait(tester);
      expect(searches, isEmpty);

      await tester.enterText(find.byType(TextField), 'lahore');
      await tester.pump(const Duration(milliseconds: 800));
      await wait(tester);
      expect(searches.single.queryParameters['q'], 'lahore');
      expect(searches.single.queryParameters['countrycodes'], 'pk');
      expect(find.text('Delhi'), findsNothing);
      await tap(tester, find.text('Lahore'));
      expect(pin(tester), const LatLng(31.5656822, 74.3141829));
      expect(find.text('Lahore, Punjab'), findsOneWidget);

      answer = [];
      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pump(const Duration(milliseconds: 800));
      await wait(tester);
      expect(find.textContaining('No places found'), findsOneWidget);

      status = 500;
      await tester.enterText(find.byType(TextField), 'multan');
      await tester.pump(const Duration(milliseconds: 800));
      await wait(tester);
      expect(find.textContaining('Could not search'), findsOneWidget);
      await tap(tester, find.byTooltip('Clear search'));
      expect(find.textContaining('Could not search'), findsNothing);

      await tap(tester, find.text('Confirm Location'));
      expect(chosen(), const LatLng(31.5656822, 74.3141829));
    }, () => MockClient((request) async {
          searches.add(request.url);
          return http.Response(jsonEncode(answer), status);
        }));
  });

  // ---------------------------------------------------- top tutors, plans

  testWidgets('top tutors show the photo, or the first letter', (tester) async {
    serve({
      'GET /api/Student/top-tutors': {
        'tutors': [
          {'tutor_id': 1, 'tutor_name': 'Ali', 'profile_picture_url': 'uploads/a.png'},
          {'tutor_id': 2, 'tutor_name': 'Sara', 'profile_picture_url': null},
        ]
      },
    });
    await show(
        tester,
        const TopTutorsScreen(
            courseId: 1, courseName: 'Math', isEnrolled: true));
    final photos =
        tester.widgetList<TutorPhoto>(find.byType(TutorPhoto)).toList();
    expect(photos.map((p) => p.url), ['uploads/a.png', null]);
    expect(find.text('S'), findsOneWidget);
  });

  // ------------------------------------------------------ learning goals

  Map<String, Object?> goal({String activity = 'Other'}) => {
        'goalId': 7,
        'title': 'Finish 3 topics',
        'description': null,
        'courseId': 1,
        'courseTitle': 'Math',
        'period': 'Weekly',
        'activity': activity,
        'unit': 'steps',
        'target': 4,
        'completed': 1,
        'remaining': 3,
        'percentage': 25,
        'status': 'In Progress',
        'startDate': '2027-01-01',
        'endDate': '2027-01-07',
        'daysLeft': 6,
        'isCurrent': true,
        'canUpdate': activity == 'Other',
      };

  Map<String, Object?> goalData(List<Object> goals) => {
        'summary': {
          'total': goals.length,
          'completed': 0,
          'inProgress': goals.length,
          'pending': 0,
          'overdue': 0
        },
        'weekly': {'current': goals.length, 'completed': 0, 'percentage': 25},
        'monthly': {'current': 0, 'completed': 0, 'percentage': 0},
        'goals': goals,
        'badges': [
          {
            'code': 'FirstGoal',
            'name': 'First Goal',
            'description': 'Create your first learning goal.',
            'icon': 'flag',
            'earned': true,
            'earnedOn': '2027-01-01',
            'current': 1,
            'target': 1
          },
          {
            'code': 'StudyMaster',
            'name': 'Study Master',
            'description': 'Reach 10 study hours.',
            'icon': 'school',
            'earned': false,
            'earnedOn': null,
            'current': 2,
            'target': 10
          },
        ],
        'badgesEarned': 1,
      };

  testWidgets('learning goals show every tab, details and progress',
      (tester) async {
    serve({
      'GET /api/learning-goals': goalData([goal()]),
      'GET /api/learning-goals/7': goal(),
      'PUT /api/learning-goals/7/progress': {'message': 'Progress saved.'},
      'DELETE /api/learning-goals/7': {'message': 'Goal deleted.'},
    });
    await show(tester, scrolled(const GoalsCard()));
    expect(find.text('This month: no target running'), findsOneWidget);
    await tap(tester, find.text('My Learning Goals'));
    await tap(tester, find.text('Monthly').last);
    expect(find.text('No monthly target is running now.'), findsOneWidget);
    await tap(tester, find.text('Badges'));
    expect(find.text('Progress: 2 of 10'), findsOneWidget);
    await tap(tester, find.text('Weekly').first);
    await tap(tester, find.text('Finish 3 topics'));
    expect(find.text('6 day(s) left.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '2');
    await tap(tester, find.text('Save progress'));
    expect(body(sent('PUT', '/api/learning-goals/7/progress')), {'value': 2});
    await tap(tester, find.text('OK'));
    await tap(tester, find.text('Delete goal'));
    expect(requests.any((r) => r.method == 'DELETE'), isFalse);
    expect(find.textContaining('Badges you earned are kept'), findsOneWidget);
  });

  testWidgets('a learning goal is checked and created', (tester) async {
    serve({
      'GET /api/learning-goals/courses': [
        {'courseId': 1, 'courseTitle': 'Math'}
      ],
      'GET /api/learning-goals/7': goal(activity: 'Classes'),
      'POST /api/learning-goals': {'message': 'Goal created.', 'goalId': 7},
      'PUT /api/learning-goals/7': {'message': 'Goal updated.', 'goalId': 7},
    });
    await show(tester, const GoalForm(period: 'Monthly'));
    await tap(tester, find.text('Create goal'));
    expect(find.text('Enter a goal title.'), findsOneWidget);
    expect(requests.any((r) => r.method == 'POST'), isFalse);
    await tap(tester, find.text('OK'));
    await tester.enterText(find.byType(TextField).at(0), 'Read');
    await tester.enterText(find.byType(TextField).at(2), '5');
    await tap(tester, find.text('Create goal'));
    final created = body(sent('POST', '/api/learning-goals'));
    expect(created['courseId'], 1);
    expect(created['period'], 'Monthly');
    expect(created['targetValue'], 5);
    expect(created['endDate'], goalEnd('Monthly', created['startDate']));
  });

  testWidgets('a learning goal is edited', (tester) async {
    serve({
      'GET /api/learning-goals/courses': <Object>[],
      'GET /api/learning-goals/7': goal(activity: 'Classes'),
      'PUT /api/learning-goals/7': {'message': 'Goal updated.', 'goalId': 7},
    });
    await show(tester, const GoalForm(goalId: 7));
    await tap(tester, find.text('Save changes'));
    final saved = body(sent('PUT', '/api/learning-goals/7'));
    expect(saved['title'], 'Finish 3 topics');
    expect(saved['endDate'], '2027-01-07');
  });

  testWidgets('learning goals show an error with a retry', (tester) async {
    serve({});
    await show(tester, const LearningGoals());
    expect(find.text('No GET /api/learning-goals'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    // The home page stays usable without the card.
    await show(tester, scrolled(const GoalsCard()));
    expect(find.text('My Learning Goals'), findsNothing);
  });

  test('goal end dates', () {
    expect(goalEnd('Weekly', '2026-12-29'), '2027-01-04');
    expect(goalEnd('Monthly', '2028-02-10'), '2028-02-29');
  });

  // ------------------------------------------------------ menus and links

  testWidgets('the student menu has the new names and opens the goals',
      (tester) async {
    serve({'GET /api/learning-goals': goalData([])});
    final scaffold = GlobalKey<ScaffoldState>();
    await show(
        tester, Scaffold(key: scaffold, drawer: const StudentDrawer()));
    scaffold.currentState!.openDrawer();
    await wait(tester);
    for (final name in [
      'Cancellation Requests',
      'Tutor Replacement',
      'Verify Attendance',
    ]) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    await tap(tester, find.text('My Learning Goals'));
    expect(find.byType(LearningGoals), findsOneWidget);
  });

  testWidgets('a goal notification opens the goal', (tester) async {
    SharedPreferences.setMockInitialValues({'role': 'Student'});
    AuthStore.instance.role = 'Student';
    addTearDown(() => AuthStore.instance.role = null);
    serve({
      'GET /api/Notification/my-notifications': {
        'notifications': [
          {
            'notificationId': 3,
            'notificationType': 'LearningGoal',
            'title': 'Goal completed',
            'message': 'Well done.',
            'isRead': true,
            'createdAt': '2027-01-01T10:00:00',
            'actionRoute': 'LearningGoal',
            'actionId': 7
          }
        ]
      },
      'GET /api/learning-goals/7': goal(),
    });
    await show(tester, const NotificationScreen());
    await tap(tester, find.text('Goal completed'));
    expect(find.byType(GoalDetail), findsOneWidget);
  });

  testWidgets('the course plans say how long and how often', (tester) async {
    serve({
      'GET /api/Student/all-courses': [
        {'course_id': 1, 'course_name': 'Math'}
      ],
      'GET /api/Student/my-courses': <Object>[],
    });
    await show(tester, const StudentAddCourses());
    await tap(tester, find.textContaining('Top').last);
    for (final text in [
      '16 weeks, 1 one-hour class per week, 16 hours in total',
      '8 weeks, 2 one-hour classes per week, 16 hours in total',
      '4 weeks, 4 one-hour classes per week, 16 hours in total',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
  });
}
