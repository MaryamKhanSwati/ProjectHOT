import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/MyFeedbackScreen.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _entry = {
  'id': 7,
  'rating': 4,
  'comment': 'Explains things clearly.',
  'date': '2026-12-01T10:00:00Z',
  'courseName': 'Databases',
  'reviewerName': 'Ali Khan',
  'reviewerRole': 'Student',
  'receiverName': 'Sara Ahmed',
  'enrolmentStatus': 'Completed',
};

void main() {
  Map<String, dynamic>? posted;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    posted = null;
    ApiClient.testClient = MockClient((request) async {
      if (request.method == 'POST') {
        posted = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{"message":"ok"}', 200);
      }
      final body = switch (request.url.pathSegments.last) {
        'received' => {
            'averageRating': 4.0,
            'totalCount': 1,
            'starCounts': [0, 0, 0, 1, 0],
            'items': [_entry],
          },
        'given' => [],
        'pending' => [
            {
              'counterpartId': 3,
              'counterpartName': 'Omar Raza',
              'courseId': 2,
              'courseName': 'Algorithms',
              'requestGroupId': 11,
              'status': 'Ongoing',
            },
          ],
        _ => _entry,
      };
      return http.Response(jsonEncode(body), 200);
    });
  });

  tearDown(() => ApiClient.testClient = null);

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MyFeedbackScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the summary and received feedback, then its details',
      (tester) async {
    await open(tester);

    expect(find.text('4.0'), findsOneWidget);
    expect(find.text('1 review'), findsOneWidget);
    expect(find.text('Ali Khan'), findsOneWidget);

    await tester.tap(find.text('Ali Khan'));
    await tester.pumpAndSettle();

    expect(find.text('Ali Khan (Student)'), findsOneWidget);
    expect(find.text('Explains things clearly.'), findsOneWidget);
  });

  testWidgets('submits feedback for a pending enrolment', (tester) async {
    await open(tester);
    await tester.tap(find.text('To Rate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Give Feedback'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Submit'));
    await tester.pump();
    expect(find.text('Please write a comment'), findsOneWidget);
    expect(posted, isNull);

    await tester.enterText(find.byType(TextField), 'Very helpful');
    await tester.ensureVisible(find.text('Submit'));
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(posted, {
      'counterpartId': 3,
      'courseId': 2,
      'requestGroupId': 11,
      'rating': 5,
      'comment': 'Very helpful',
    });
  });
}
