import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/ComplaintUserScreen.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/auth_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _complaint(int id, {required bool mine}) => {
      'complaint_id': id,
      'complainant_user_id': mine ? 1 : 2,
      'complainant_name': mine ? 'Sara Ahmed' : 'Parent',
      'complainant_role': mine ? 'Tutor' : 'Parent',
      'accused_user_id': mine ? 3 : 1,
      'accused_name': mine ? 'Ali Khan' : 'Sara Ahmed',
      'accused_role': mine ? 'Student' : 'Tutor',
      'student_name': 'Ali Khan',
      'related_request_id': 5,
      'complaint_reason': 'Communication Issues',
      'complaint_description': 'Messages are not answered for days.',
      'status': 'Pending',
      'created_at': '2026-12-01T10:00:00',
      'updated_at': '2026-12-01T10:00:00',
      'can_edit': mine,
      'can_delete': mine,
    };

void main() {
  final calls = <String>[];
  Map<String, dynamic>? sent;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthStore.instance.role = 'Tutor';
    calls.clear();
    sent = null;
    var deleted = false;
    ApiClient.testClient = MockClient((request) async {
      calls.add('${request.method} ${request.url.path}');
      if (request.method == 'DELETE') {
        deleted = true;
        return http.Response('{"message":"Complaint deleted."}', 200);
      }
      if (request.method == 'PUT') {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{"message":"Complaint updated."}', 200);
      }
      final data = switch (request.url.pathSegments.last) {
        'my' => [if (!deleted) _complaint(8, mine: true)],
        'received' => [_complaint(9, mine: false)],
        'eligible-people' => [
            {
              'user_id': 3,
              'full_name': 'Ali Khan',
              'role': 'Student',
              'requests': [
                {'request_id': 5, 'course_name': 'Databases'},
              ],
            },
          ],
        _ => [],
      };
      return http.Response(jsonEncode({'success': true, 'data': data}), 200);
    });
  });

  tearDown(() {
    ApiClient.testClient = null;
    AuthStore.instance.role = null;
  });

  Future<void> open(WidgetTester tester, String tab) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ComplaintUserScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text(tab));
    await tester.pumpAndSettle();
  }

  testWidgets('received complaints are read only and can be filtered',
      (tester) async {
    await open(tester, 'Received');

    expect(find.text('By: Parent of Ali Khan (Parent)'), findsOneWidget);
    expect(find.text('Student: Ali Khan'), findsOneWidget);
    expect(find.text('View Details'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);

    await tester.tap(find.text('All').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resolved').last);
    await tester.pumpAndSettle();

    expect(find.text('No complaints match these filters.'), findsOneWidget);
    expect(find.text('Complaint #9'), findsNothing);
  });

  testWidgets('edits an own complaint', (tester) async {
    await open(tester, 'Submitted');
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byType(TextField), 'Still no reply after a week.');
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(calls, contains('PUT /api/Complaint/8'));
    expect(sent, {
      'related_request_id': 5,
      'complaint_reason': 'Communication Issues',
      'other_reason': null,
      'complaint_description': 'Still no reply after a week.',
    });
  });

  testWidgets('deletes only after confirmation', (tester) async {
    await open(tester, 'Submitted');

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('DELETE')), isEmpty);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete').last);
    await tester.pumpAndSettle();

    expect(calls, contains('DELETE /api/Complaint/8'));
    expect(find.text('You have not submitted any complaints yet.'),
        findsOneWidget);
  });
}
