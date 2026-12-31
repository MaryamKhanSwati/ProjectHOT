import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/StudentGroup.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() => ApiClient.testClient = null);

  testWidgets('group and invitation cards fit a small phone', (tester) async {
    SharedPreferences.setMockInitialValues({});
    Map<String, dynamic> group(bool creator) => {
          'studyGroupId': creator ? 1 : 2,
          'groupName': 'Programming Fundamentals Evening Study Group',
          'tutorName': 'Muhammad Usman Tariq',
          'courseTitle': 'Object Oriented Programming',
          'totalMembers': 3,
          'maxStudents': 10,
          'status': 'Open',
          'isCreator': creator,
        };
    ApiClient.testClient = MockClient((request) async {
      final path = request.url.path;
      final Object body = path.endsWith('my-study-groups')
          ? [group(true), group(false)]
          : path.endsWith('my-group-invitations')
              ? [
                  {
                    'invitationId': 1,
                    'groupName': 'Calculus Group',
                    'invitedByStudentName': 'Hafsa',
                    'totalMembers': 2,
                  }
                ]
              : <Object>[];
      return http.Response(jsonEncode(body), 200);
    });
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: StudentGroup()));
    await tester.pumpAndSettle();
    expect(find.text('Manage Classmates'), findsOneWidget);
    // The creator may leave too, so both cards have the button.
    await tester.scrollUntilVisible(find.text('Leave Group').first, 200,
        scrollable: find.byType(Scrollable).last);

    await tester.tap(find.text('Invitations'));
    await tester.pumpAndSettle();
    expect(find.text('Accept'), findsOneWidget);

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Create Study Group'), findsWidgets);
  });
}
