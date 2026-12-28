import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/AdminAllClasses.dart';

void main() {
  test('a class shows its date, day and time', () {
    final item = ClassItem.fromJson({
      'id': 1,
      'classDate': '2027-01-03',
      'day': 'Sun',
      'classTime': '3:00-4:00 pm',
    });
    expect(item.dateText, '03 Jan 2027');
    expect(item.dayText, 'Sunday');
    expect(item.timeText, '3:00-4:00 pm');
  });

  test('a weekly class without a date still shows its day', () {
    final item = ClassItem.fromJson(
        {'id': 2, 'day': 'Mon', 'classTime': '2:00-3:00 pm'});
    expect(item.dateText, 'No fixed date');
    expect(item.dayText, 'Monday');
  });
}
