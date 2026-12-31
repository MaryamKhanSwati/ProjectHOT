import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/StudentFindTutor.dart';
import 'package:house_of_tutor/StudentGroup.dart';
import 'package:house_of_tutor/StudentTodayClasses.dart';

void main() {
  testWidgets('plan banner shows the plan and the slots to pick',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: PlanSlotBanner(requiredSlots: 2))));
    expect(find.text('Medium: 8 x 2 · select 2 slots per tutor'),
        findsOneWidget);
  });

  test('a group without its own maximum uses the Admin limit', () {
    expect(StudyGroupItem.fromJson({}).maxStudents, 10);
    expect(StudyGroupItem.fromJson({'maxStudents': 4}).maxStudents, 4);
  });

  test("today's class reads the study group name", () {
    expect(TodayClass.fromJson({'group_name': 'Alpha'}).groupName, 'Alpha');
    expect(TodayClass.fromJson({}).groupName, '');
  });
}
