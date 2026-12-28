import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/services/format_slot.dart';

void main() {
  test('slots are shown in one form', () {
    expect(formatSlot('Tuesday', '05:00 pm - 06:00 pm'), 'Tue. 5:00-6:00 pm');
    expect(formatSlot('Mon', '8:00-9:00 am'), 'Mon. 8:00-9:00 am');
  });

  test('unreadable text is left as it is', () {
    expect(formatSlot('', 'after lunch'), 'after lunch');
  });
}
