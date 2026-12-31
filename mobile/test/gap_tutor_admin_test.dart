import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/AdminAllClasses.dart';
import 'package:house_of_tutor/ChangePasswordScreen.dart';
import 'package:house_of_tutor/TeachingLevels.dart';

void main() {
  test('all classes search and status filter', () {
    final item = ClassItem.fromJson({
      'id': 1,
      'studentName': 'Ali',
      'tutorName': 'Sara',
      'subjectName': 'Maths',
      'status': 'Completed',
    });
    expect(item.matches('', 'All'), isTrue);
    expect(item.matches('sar', 'Completed'), isTrue);
    expect(item.matches('math', 'Pending'), isFalse);
    expect(item.matches('physics', 'All'), isFalse);
  });

  test('advanced level needs grade A or B and a rate inside the range', () {
    final ranges = <String, Map<String, dynamic>>{
      'Advanced': {'min_hourly_rate': 500, 'max_hourly_rate': 900},
    };
    expect(teachingLevelError({'Advanced': 600}, ranges, grade: 'b'), isNull);
    expect(teachingLevelError({'Advanced': 600}, ranges, grade: 'C'),
        contains('grade A or B'));
    expect(teachingLevelError({'Advanced': 1000}, ranges, grade: 'A'),
        contains('between'));
  });

  test('password change rules', () {
    expect(passwordChangeProblem('Old@1234', 'New@1234', 'New@1234'), isNull);
    expect(passwordChangeProblem('Old@1234', 'weak', 'weak'), isNotNull);
    expect(passwordChangeProblem('Same@123', 'Same@123', 'Same@123'),
        contains('different'));
    expect(passwordChangeProblem('Old@1234', 'New@1234', 'New@12345'),
        contains('match'));
  });
}
