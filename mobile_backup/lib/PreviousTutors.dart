import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/services/format_slot.dart';

/// Shown on a search result the student rated before, or was recommended.
class TutorHistoryNote extends StatelessWidget {
  const TutorHistoryNote({super.key, required this.tutor});

  final dynamic tutor;

  @override
  Widget build(BuildContext context) {
    final data = tutor is Map ? tutor as Map : const {};
    final rating = data['my_rating'];
    final course = data['my_rated_course'];
    final recommended = rows(data['recommended_by']);
    final extra = [
      for (final slot in rows(data['common_slots']))
        if (slot['in_my_schedule'] == false) formatSlot(slot['day'], slot['time'])
    ];
    if (data['is_previous_tutor'] != true && recommended.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (data['is_previous_tutor'] == true)
          _line(Icons.star, 'Your previous tutor. You rated them $rating★'
              '${course == null ? '' : ' in $course'}.'),
        for (final r in recommended)
          _line(
              Icons.thumb_up,
              '${r['name']} recommended this tutor to you'
              '${'${r['message'] ?? ''}'.isEmpty ? '' : ': "${r['message']}"'}'),
        if (extra.isNotEmpty)
          _line(Icons.schedule, 'Not in your schedule: ${extra.join(', ')}'),
      ]),
    );
  }

  Widget _line(IconData icon, String text) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: Colors.teal),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: Colors.teal)),
          ),
        ],
      );
}

/// Whether a chosen slot of [tutorId] is outside the student's own schedule.
/// Only previous tutors offer such slots.
bool isOutsideSchedule(List<dynamic> tutors, int tutorId, String day, String time) {
  bool same(dynamic a, String b) =>
      '${a ?? ''}'.trim().toLowerCase() == b.trim().toLowerCase();
  for (final tutor in tutors) {
    if (tutor is! Map || '${tutor['tutor_id']}' != '$tutorId') continue;
    for (final slot in rows(tutor['common_slots'])) {
      if (same(slot['day'], day) && same(slot['time'], time)) {
        return slot['in_my_schedule'] == false;
      }
    }
  }
  return false;
}

/// Asks before slots outside the student's schedule are requested. True when
/// there are none, or the student agrees to add them.
Future<bool> confirmAddToSchedule(BuildContext context, List<String> outside) async {
  if (outside.isEmpty) return true;
  return confirmAcademic(context, 'Add to your schedule?',
      'These slots are not in your schedule:\n\n${outside.join('\n')}\n\nAdd them and send the request?');
}

/// Tutors the student studied with and rated come first, otherwise in order.
List<dynamic> previousFirst(List<dynamic> tutors) {
  bool previous(dynamic t) => t is Map && t['is_previous_tutor'] == true;
  return [...tutors.where(previous), ...tutors.where((t) => !previous(t))];
}

/// The card of [tutors] at [index], under "Your previous tutors" or
/// "Other tutors" where that part of the list starts.
Widget tutorWithHeading(List<dynamic> tutors, int index, Widget card) {
  bool previous(int i) =>
      tutors[i] is Map && tutors[i]['is_previous_tutor'] == true;
  final title = previous(index)
      ? (index == 0 ? 'Your previous tutors' : null)
      : (index > 0 && previous(index - 1) ? 'Other tutors' : null);
  if (title == null) return card;
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
    ),
    card,
  ]);
}
