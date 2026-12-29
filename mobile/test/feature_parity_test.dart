// Tutor monitoring, smart study plan, early warnings and progress tracking.
// The API is faked with responses in the shape the backend controllers return.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/AcademicDashboard.dart';
import 'package:house_of_tutor/AdminMonitoringDetail.dart';
import 'package:house_of_tutor/AdminTutorMonitoring.dart';
import 'package:house_of_tutor/EarlyWarnings.dart';
import 'package:house_of_tutor/NotificationScreen.dart';
import 'package:house_of_tutor/StudentPerformanceScreen.dart';
import 'package:house_of_tutor/StudyPlan.dart';
import 'package:house_of_tutor/StudyPreferences.dart';
import 'package:house_of_tutor/TutorStudyPlans.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/auth_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _trend = {
  'status': 'Declining',
  'previous': 70,
  'recent': 50.5,
  'change': -19.5,
  'resultsUsed': 4,
};

const _topic = {
  'topicId': 5,
  'topicName': 'Joins',
  'courseTitle': 'Databases',
  'status': 'Needs Attention',
  'average': 40,
  'latest': 35,
  'assessments': 2,
  'trend': 'Declining',
  'recommendation': 'Practise joins',
  'feedback': null,
};

Map<String, dynamic> _insights(int studentId) => {
      'studentId': studentId,
      'studentName': 'Ali Khan',
      'risk': 'High Risk',
      'trend': _trend,
      'average': 52.25,
      'results': 4,
      'attendancePercentage': 80.0,
      'attendanceRecords': 10,
      'strengths': [],
      'toImprove': [_topic],
      'suggestions': ['Revise before the next quiz'],
      'subjects': [
        {
          'courseId': 2,
          'courseTitle': 'Databases',
          'risk': 'High Risk',
          'results': 4,
          'average': 52.25,
          'trend': _trend,
          'attendancePercentage': 80.0,
          'reasons': ['Two results below 50%'],
          'note': null,
          'outlook': null,
          'actions': ['Arrange extra practice'],
          'topics': [_topic],
        },
      ],
      'limits': {'weak': 50, 'strong': 80, 'trendMargin': 5},
    };

const _warnings = {
  'totalStudents': 3,
  'highRisk': 1,
  'moderateRisk': 0,
  'items': [
    {
      'studentId': 7,
      'studentName': 'Ali Khan',
      'courseId': 2,
      'courseTitle': 'Databases',
      'risk': 'High Risk',
      'trend': _trend,
      'results': 4,
      'lastResultsAverage': 45.0,
      'attendancePercentage': null,
      'attendanceRecords': 0,
      'reasons': ['Two results below 50%'],
      'note': null,
      'actions': ['Arrange extra practice'],
      'weakTopics': [
        {'topicId': 5, 'topicName': 'Joins'},
      ],
    },
  ],
};

Map<String, dynamic> _task(int id, {String status = 'Pending'}) => {
      'studyTaskId': id,
      'topicId': 5,
      'topicName': 'Joins $id',
      'courseTitle': 'Databases',
      'activity': 'Practice',
      'taskDate': '2026-12-20',
      'minutes': 30,
      'priority': 'High',
      'status': status,
      'reason': 'Weak in the last quiz',
      'fromTutor': true,
      'canUndo': false,
    };

const _progress = {
  'totalTopics': 10,
  'completedTopics': 4,
  'pendingTopics': 6,
  'weakTopics': 1,
  'revisionTopics': 0,
  'overallPercentage': 40.0,
  'today': {'date': '2026-12-29', 'planned': 1, 'completed': 0, 'percentage': 0},
  'weekPlanned': 5,
  'weekCompleted': 2,
  'weekPercentage': 40.0,
  'weekMinutes': 60,
  'weeklyGoalMinutes': 120,
  'days': [
    {'day': 'Mon', 'planned': 1, 'completed': 1, 'percentage': 100},
  ],
  'weeks': [
    {'start': '2026-12-22', 'minutes': 60},
  ],
};

const _plan = {
  'studentId': 7,
  'studentName': 'Ali Khan',
  'configured': true,
  'dailyMinutes': 60,
  'targetDate': '2027-01-10',
  'realisticDate': '2027-02-01',
  'coursesWithoutTopics': ['Physics'],
  'courses': [
    {'courseId': 2, 'courseTitle': 'Databases'},
  ],
  'weakTopics': [],
  'recommendedTopics': [],
  'topics': [
    {
      'topicId': 5,
      'courseId': 2,
      'topicName': 'Joins',
      'courseTitle': 'Databases',
      'latest': 35,
      'category': 'Weak',
      'completed': true,
      'reason': 'Low result',
    },
  ],
  'upcomingAssessments': [],
  'recommendations': [
    {
      'recommendationId': 9,
      'kind': 'Practice',
      'message': 'Do 5 queries',
      'status': 'Pending',
      'topicName': 'Joins',
      'courseTitle': 'Databases',
      'tutorName': 'Sara',
    },
  ],
  'progress': _progress,
};

const _case = {
  'monitoringId': 4,
  'tutorId': 3,
  'startedByUserId': 1,
  'startedBy': 'Admin',
  'tutor': {
    'fullName': 'Sara Ahmed',
    'email': 'sara@example.com',
    'phone': '0300',
    'accountStatus': 'Active',
    'qualification': 'BSCS',
    'teachingMode': 'Online',
    'location': null,
  },
  'reason': 'Attendance Issues',
  'description': 'Missed two classes.',
  'priority': 'High',
  'status': 'Active',
  'startDate': '2026-12-01',
  'endDate': null,
  'endDatePassed': false,
  'resolution': null,
  'resolvedAt': null,
  'flags': ['3 complaints in total'],
  'history': [
    {
      'historyId': 1,
      'entryType': 'Started',
      'previousStatus': null,
      'newStatus': 'Active',
      'details': 'Missed two classes.',
      'changedBy': 'Admin',
      'changedByRole': 'Admin',
      'createdAt': '2026-12-01T10:00:00',
    },
  ],
  'otherCases': [],
};

const _report = {
  'studentId': 7,
  'studentName': 'Ali Khan',
  'attendancePercentage': 80.0,
  'attendanceRecords': 10,
  'averageMarks': null,
  'gradedCourses': 1,
  'totalClasses': 4,
  'completedClasses': 1,
  'courses': [],
  'marks': [
    {'courseId': 2, 'title': 'Databases', 'grade': 'A', 'totalMarks': 100},
  ],
  'attendance': [],
  'notes': [],
};

const _academics = {
  'studentName': 'Ali Khan',
  'summary': {'trend': null},
  'subjects': [],
  'topics': [],
  'results': [],
  'assignments': [],
  'monthly': [],
  'thresholds': {'weak': 50},
};

Object? _get(String path, Map<String, String> query) {
  if (path.endsWith('/insights')) {
    return _insights(7);
  }
  if (path.endsWith('/activity')) {
    return {
      'categories': ['Classes', 'Complaints'],
      'total': 1,
      'items': [
        {
          'category': 'Classes',
          'title': 'Class missed',
          'details': 'Ali Khan',
          'at': '2026-12-02T10:00:00',
          'dateOnly': true,
          'attention': true,
        },
      ],
    };
  }
  if (path.endsWith('/feedback-complaints')) {
    return {'averageRating': null, 'complaints': [], 'feedback': []};
  }
  return switch (path) {
    '/api/performance/warnings' => _warnings,
    '/api/performance/students' => [
        {'studentId': 7, 'name': 'Ali Khan'},
      ],
    '/api/performance/students/7' || '/api/performance/mine' => _report,
    '/api/study-plan' => {
        ..._plan,
        'today': [_task(1)],
        'week': [_task(1)],
        'missed': [_task(2)],
        'suggestedDates': [
          {'studyTaskId': 2, 'date': '2026-12-30'},
        ],
      },
    '/api/study-plan/preferences' => {
        'configured': true,
        'dailyMinutes': 60,
        'studyDays': ['Mon', 'Tue'],
        'preferredTime': '18:00:00',
        'weeklyGoalMinutes': 300,
        'targetDate': null,
        'remindDaily': true,
        'remindWeekly': true,
        'remindAssessments': true,
        'remindRevision': true,
      },
    '/api/study-plan/tutor/students/7' => {
        ..._plan,
        'today': [],
        'week': [],
        'missed': [],
        'suggestedDates': [],
      },
    '/api/Admin/monitoring' => [
        {
          'monitoringId': 4,
          'tutorId': 3,
          'tutorName': 'Sara Ahmed',
          'accountStatus': 'Active',
          'reason': 'Attendance Issues',
          'description': 'Missed two classes.',
          'priority': 'High',
          'status': 'UnderReview',
          'startDate': '2026-12-01',
          'endDate': null,
          'complaintCount': 2,
          'averageRating': 3.5,
          'endDatePassed': false,
        },
      ],
    '/api/Admin/monitoring/tutors' => {
        'reasons': ['Attendance Issues', 'Other'],
        'tutors': [
          {
            'tutorId': 3,
            'fullName': 'Sara Ahmed',
            'email': 'sara@example.com',
            'teachingMode': null,
            'accountStatus': 'Active',
            'openCase': null,
            'totalCases': 0,
          },
        ],
      },
    '/api/Admin/monitoring/4' => _case,
    '/api/academics/parent/children/7' => _academics,
    _ => null,
  };
}

void main() {
  /// "METHOD /path?query" of every request.
  final calls = <String>[];
  final bodies = <String, dynamic>{};
  var failing = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthStore.instance.role = 'Tutor';
    calls.clear();
    bodies.clear();
    failing = false;
    ApiClient.testClient = MockClient((request) async {
      final url = request.url;
      final call =
          '${request.method} ${url.path}${url.query.isEmpty ? '' : '?${url.query}'}';
      calls.add(call);
      if (failing) {
        return http.Response('{"message":"This student is not enrolled."}', 403);
      }
      if (request.method != 'GET') {
        if (request.body.isNotEmpty) {
          bodies['${request.method} ${url.path}'] = jsonDecode(request.body);
        }
        return http.Response(
            '{"message":"Saved on server.","monitoringId":4}', 200);
      }
      final data = _get(url.path, url.queryParameters);
      return data == null
          ? http.Response('{"message":"Not found."}', 404)
          : http.Response(jsonEncode(data), 200);
    });
  });

  tearDown(() {
    ApiClient.testClient = null;
    AuthStore.instance.role = null;
  });

  /// Tall enough that every card of a list is built.
  Future<void> open(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(420, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pumpAndSettle();
  }

  /// A fixed time instead of pumpAndSettle: a button keeps its spinner turning
  /// until the result popup is closed, so the screen never becomes still.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  testWidgets('early warnings are filtered by risk level', (tester) async {
    await open(tester, const EarlyWarnings());

    expect(find.text('1 of 3 students need attention'), findsOneWidget);
    expect(find.text('Attendance data is not available'), findsOneWidget);
    expect(find.text('Weak topics: Joins'), findsOneWidget);
    expect(find.text('Last 3 results: 45% on average'), findsOneWidget);

    await tap(tester, 'Moderate');
    expect(find.textContaining('No students at this level.'), findsOneWidget);
  });

  testWidgets('performance details open on the warned student', (tester) async {
    await open(tester, const EarlyWarnings());
    await tap(tester, 'Performance details');

    expect(calls, contains('GET /api/performance/students/7'));
    expect(calls, contains('GET /api/performance/students/7/insights'));
    expect(find.text('Recommend topics or give advice'), findsOneWidget);
    expect(find.text('Arrange extra practice'), findsOneWidget);
  });

  testWidgets('a student sees insights but not the tutor actions',
      (tester) async {
    await open(tester, const StudentPerformanceScreen());

    expect(calls, contains('GET /api/performance/mine/insights'));
    expect(find.text('Your recent assessment performance has declined. '
        'Additional revision may help.'), findsOneWidget);
    expect(find.text('Suggestions for you'), findsOneWidget);
    expect(find.text('Recommended actions'), findsNothing);
    expect(find.text('Average Marks'.toUpperCase()), findsOneWidget);
    expect(find.text('1 course grade'), findsOneWidget);
    expect(find.text('Numeric score not recorded'), findsOneWidget);
    expect(find.text('No attendance history yet.'), findsOneWidget);

    expect(find.text('Practise joins'), findsNothing);
    await tap(tester, 'Show topics (1)');
    expect(find.text('Practise joins'), findsOneWidget);
  });

  testWidgets('a parent sees insights for their child', (tester) async {
    // The overview shows figures the fake report does not fill in.
    await open(
        tester,
        const AcademicDashboard(
            path: '/api/academics/parent/children/7', title: 'Child Progress'));

    expect(calls, contains('GET /api/performance/children/7/insights'));
    expect(find.text("Suggestions for the student"), findsOneWidget);
  });

  testWidgets('the server message is shown when loading fails', (tester) async {
    failing = true;
    await open(tester, const EarlyWarnings());

    expect(find.text('This student is not enrolled.'), findsOneWidget);
    failing = false;
    await tap(tester, 'Try again');
    expect(find.text('1 of 3 students need attention'), findsOneWidget);
  });

  testWidgets('dashboard cards stay hidden when they cannot load',
      (tester) async {
    failing = true;
    await open(
        tester,
        const Scaffold(
            body: Column(children: [EarlyWarningCard(), StudyPlanCard()])));

    expect(find.text('Early Warnings'), findsNothing);
    expect(find.text('Smart Study Plan'), findsNothing);
  });

  testWidgets('study plan: complete, accept dates and answer advice',
      (tester) async {
    await open(tester, const StudyPlan());

    expect(find.text('Your target date is too early'), findsOneWidget);
    expect(find.text('Suggested new date: 30 Dec 2026'), findsOneWidget);

    await tap(tester, 'Accept all suggested dates');
    expect(calls, contains('POST /api/study-plan/tasks/accept-suggested'));

    await tap(tester, 'Add to plan');
    expect(bodies['POST /api/study-plan/recommendations/9/respond'],
        {'accept': true});

    await tap(tester, 'Mark as completed');
    expect(bodies['PUT /api/study-plan/tasks/1/status'],
        {'status': 'Completed'});

    await tap(tester, 'Progress');
    expect(find.text('Weekly goal: 60 of 120 minutes'), findsOneWidget);
    expect(find.text('2/5'), findsOneWidget);

    await tap(tester, 'Topics');
    expect(find.textContaining('Physics. These can be planned'),
        findsOneWidget);
  });

  testWidgets('study plan: a task can be moved to another day', (tester) async {
    await open(tester, const StudyPlan());
    await tap(tester, 'Details');

    expect(find.text('Why: Weak in the last quiz'), findsOneWidget);
    await tap(tester, 'Select');
    await tap(tester, 'OK');
    await tap(tester, 'Move task');

    final sent = bodies['POST /api/study-plan/tasks/1/reschedule'] as Map;
    expect(sent['date'], matches(r'^\d{4}-\d{2}-\d{2}$'));
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('study preferences cap the weekly goal and save', (tester) async {
    await open(tester, const StudyPreferences());

    expect(find.text('At most 120 minutes with this study time.'),
        findsOneWidget);
    await tap(tester, 'Save');

    final sent = bodies['PUT /api/study-plan/preferences'] as Map;
    expect(sent['weeklyGoalMinutes'], 120);
    expect(sent['studyDays'], ['Mon', 'Tue']);
    expect(sent['preferredTime'], '18:00:00');
    expect(find.text('Saved on server.'), findsOneWidget);
  });

  testWidgets('a tutor sends advice about a topic', (tester) async {
    await open(tester, const TutorStudyPlanDetail(studentId: 7, name: 'Ali'));
    await tap(tester, 'Advice');

    await tap(tester, 'Send to student'); // disabled until a topic is chosen
    expect(bodies, isEmpty);

    await tap(tester, 'Select a topic');
    await tap(tester, 'Joins');
    await tap(tester, 'Send to student');

    expect(bodies['POST /api/study-plan/tutor/students/7/recommendations'],
        {'kind': 'Practice', 'courseId': 2, 'topicId': 5, 'message': ''});
  });

  testWidgets('monitoring: search, filter and start a case', (tester) async {
    await open(tester, const AdminTutorMonitoring());

    expect(find.text('Under Review'), findsOneWidget);
    expect(find.text('2 complaint(s) · rated 3.5 of 5'), findsOneWidget);
    expect(calls, contains('GET /api/Admin/monitoring?status=&search='));

    await tester.enterText(find.byType(TextField), 'sara a');
    await tester.pump(const Duration(milliseconds: 450));
    await settle(tester);
    expect(calls.last, 'GET /api/Admin/monitoring?status=&search=sara+a');

    await tap(tester, 'All tutors');
    await tap(tester, 'Place under monitoring');
    await tap(tester, 'Start monitoring');
    expect(find.text('Select why this tutor is being monitored.'),
        findsOneWidget);
    await tap(tester, 'OK');

    await tap(tester, 'Select a reason');
    await tap(tester, 'Other');
    await tap(tester, 'Start monitoring');
    expect(find.text('Describe the issue.'), findsOneWidget);
    await tap(tester, 'OK');

    await tester.enterText(find.byType(TextField).last, ' Late twice ');
    await tap(tester, 'Start monitoring');

    final sent = bodies['POST /api/Admin/monitoring'] as Map;
    expect(sent['tutorId'], 3);
    expect(sent['reason'], 'Other');
    expect(sent['description'], 'Late twice');
    expect(sent['priority'], 'Medium');
    expect(sent['endDate'], isNull);
    expect(sent['notifyTutor'], false);
    expect(find.text('Monitoring case #4'), findsOneWidget);
  });

  testWidgets('monitoring case: status change is validated and confirmed',
      (tester) async {
    await open(tester, const AdminMonitoringDetail(monitoringId: 4));

    expect(find.text('• 3 complaints in total'), findsOneWidget);
    await tap(tester, 'Change status');
    expect(find.text('Select the new status.'), findsOneWidget);
    await tap(tester, 'OK');

    await tap(tester, 'Select a status');
    await tap(tester, 'Suspended');
    await tester.enterText(find.byType(TextField), 'Repeated absence');
    await tap(tester, 'Change status');
    expect(find.text('Change to Suspended?'), findsOneWidget);
    expect(bodies, isEmpty);

    await tester.tap(find.widgetWithText(TextButton, 'Change status'));
    await settle(tester);
    expect(bodies['PUT /api/Admin/monitoring/4/status'], {
      'status': 'Suspended',
      'reason': 'Repeated absence',
      'notifyTutor': false,
    });
    expect(find.text('Saved on server.'), findsOneWidget);
  });

  testWidgets('monitoring case: edit, activity, feedback and notes',
      (tester) async {
    await open(tester, const AdminMonitoringDetail(monitoringId: 4));

    await tap(tester, 'Edit case');
    await tap(tester, 'Save changes');
    expect(bodies['PUT /api/Admin/monitoring/4'], {
      'description': 'Missed two classes.',
      'priority': 'High',
      'endDate': null,
    });
    await tap(tester, 'OK');

    await tap(tester, 'Activity');
    expect(find.text('Class missed'), findsOneWidget);
    expect(find.textContaining('Classes · Class of '), findsOneWidget);
    await tap(tester, 'All time');
    expect(calls,
        contains('GET /api/Admin/monitoring/4/activity?category=&all=true'));

    await tap(tester, 'Feedback');
    expect(find.text('No complaints about this tutor.'), findsOneWidget);

    await tap(tester, 'History');
    expect(find.text('Monitoring started'), findsOneWidget);
    await tap(tester, 'Add note');
    expect(find.text('Write the note first.'), findsOneWidget);
    await tap(tester, 'OK');
    await tester.enterText(find.byType(TextField), 'Called the tutor');
    await tap(tester, 'Add note');
    expect(bodies['POST /api/Admin/monitoring/4/notes'],
        {'note': 'Called the tutor'});
  });

  for (final (role, route, type, label, page) in [
    ('Tutor', 'EarlyWarnings', 'StudyReminder', 'Study plan', EarlyWarnings),
    ('Student', 'StudyPlan', 'StudyRecommendation', 'Study advice', StudyPlan),
  ]) {
    testWidgets('a $route notification opens its screen', (tester) async {
      SharedPreferences.setMockInitialValues(
          {'token': 't', 'userId': 1, 'role': role, 'fullName': 'A'});
      final normal = ApiClient.testClient!;
      ApiClient.testClient = MockClient((request) async {
        if (request.url.path == '/api/Notification/my-notifications') {
          return http.Response(
              jsonEncode({
                'notifications': [
                  {
                    'notificationId': 1,
                    'notificationType': type,
                    'title': 'Open me',
                    'message': 'Message',
                    'isRead': true,
                    'actionRoute': route,
                  },
                ],
              }),
              200);
        }
        if (request.url.path == '/api/Notification/unread-count') {
          return http.Response('{"unreadCount":0}', 200);
        }
        return http.Response.fromStream(await normal.send(
            http.Request(request.method, request.url)..body = request.body));
      });

      await open(tester, const NotificationScreen());
      expect(find.textContaining(label), findsWidgets);
      await tap(tester, 'Open me');
      expect(find.byType(page), findsOneWidget);
    });
  }
}
