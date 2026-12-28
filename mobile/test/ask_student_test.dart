import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/Recommendations.dart';
import 'package:house_of_tutor/StudentFindNonVisitingTutor.dart';
import 'package:house_of_tutor/StudentFindTutor.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const classmates = '/api/Recommendation/classmates/3';
const ask = '/api/Recommendation/ask';

const students = {
  'students': [
    {'student_id': 1, 'name': 'Ali', 'is_friend': true, 'already_asked': false},
    {'student_id': 2, 'name': 'Sara', 'is_friend': false, 'already_asked': true},
  ]
};

Map<String, Object> tutor(int id, String name) => {
      'tutor_id': id,
      'tutor_name': name,
      'hourly_rate': 500,
      'common_slots': [
        {'day': 'Monday', 'time': '10:00 - 11:00', 'is_available': true}
      ],
    };

final List<http.Request> calls = [];

/// Answers by path; anything else gets the tutor list.
void serve(Map<String, Future<http.Response> Function()> routes) {
  ApiClient.testClient = MockClient((request) async {
    calls.add(request);
    final route = routes[request.url.path];
    if (route != null) return route();
    return json({
      'tutors': [tutor(8, 'Bilal'), tutor(9, 'Hina')]
    });
  });
}

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

Future<http.Response> Function() reply(Object body, [int status = 200]) =>
    () async => json(body, status);

Future<void> open(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(1200, 6000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: home));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

const button = 'Ask a student to recommend a tutor';
const host = Scaffold(body: AskStudentButton(courseId: 3, courseName: 'Math'));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls.clear();
  });
  tearDown(() => ApiClient.testClient = null);

  testWidgets('spinner, then pick a classmate and send', (tester) async {
    final answer = Completer<http.Response>();
    serve({
      classmates: () => answer.future,
      ask: reply({'message': 'Your question was sent.'}),
    });
    await open(tester, host);
    await tester.tap(find.text(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Ask about Math'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    answer.complete(json(students));
    await tester.pumpAndSettle();
    expect(find.text('Friend'), findsOneWidget);
    expect(find.text('Asked'), findsOneWidget);

    await tap(tester, 'Ask');
    expect(find.text('Pick at least one student to ask.'), findsOneWidget);
    await tap(tester, 'OK');
    await tap(tester, 'Sara'); // already asked: cannot be picked again
    await tap(tester, 'Ali');
    await tap(tester, 'Ask');

    final post = calls.singleWhere((c) => c.method == 'POST');
    expect(post.url.path, ask);
    expect(jsonDecode(post.body), {
      'courseId': 3,
      'studentIds': [1]
    });
    expect(find.text('Ask about Math'), findsNothing);
    expect(find.text('Your question was sent.'), findsOneWidget);
  });

  testWidgets('a refusal keeps the dialog open', (tester) async {
    serve({
      classmates: reply(students),
      ask: reply({'message': 'You already asked them.'}, 400),
    });
    await open(tester, host);
    await tap(tester, button);
    await tap(tester, 'Ali');
    await tap(tester, 'Ask');
    expect(find.textContaining('You already asked them.'), findsOneWidget);
    await tap(tester, 'OK');
    expect(find.text('Ask about Math'), findsOneWidget);
    expect(find.text('Ask'), findsOneWidget);
  });

  testWidgets('no classmates', (tester) async {
    serve({classmates: reply({'students': []})});
    await open(tester, host);
    await tap(tester, button);
    expect(find.text('No other student has studied this course yet.'),
        findsOneWidget);
  });

  testWidgets('load error', (tester) async {
    serve({classmates: reply({'message': 'Course not found.'}, 404)});
    await open(tester, host);
    await tap(tester, button);
    expect(find.textContaining('Course not found.'), findsOneWidget);
    await tap(tester, 'OK');
    await tap(tester, 'Cancel');
    expect(find.text('Ask about Math'), findsNothing);
  });

  for (final (label, screen) in [
    (
      'visiting',
      (int? id) => StudentFindTutor(
          courseId: 3,
          courseName: 'Math',
          userLat: 33.6,
          userLng: 73.0,
          recommendedTutorId: id) as Widget
    ),
    (
      'non-visiting',
      (int? id) => StudentFindTutorNonVisiting(
          courseId: 3, courseName: 'Math', recommendedTutorId: id) as Widget
    ),
  ]) {
    testWidgets('$label screen has the button and no banner', (tester) async {
      serve({classmates: reply(students)});
      await open(tester, screen(null));
      expect(find.byType(AskStudentButton), findsOneWidget);
      expect(find.byTooltip(button), findsNothing);
      expect(find.text('Top pick'), findsNothing);
      expect(find.textContaining('Recommended:'), findsNothing);

      await tap(tester, button);
      expect(find.text('Ali'), findsOneWidget);
    });

    testWidgets('$label screen marks the recommended tutor', (tester) async {
      serve({});
      await open(tester, screen(9));
      expect(find.text('Recommended: Hina'), findsOneWidget);
      expect(find.text('Top pick'), findsOneWidget);
      // Shown first.
      expect(tester.getTopLeft(find.text('Hina')).dy,
          lessThan(tester.getTopLeft(find.text('Bilal')).dy));
    });
  }
}
