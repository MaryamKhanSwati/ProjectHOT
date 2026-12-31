import 'package:house_of_tutor/services/auth_store.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/ScheduleUi.dart' show scheduleAlert, schedulePrimary;
import 'package:house_of_tutor/StudentFindNonVisitingTutor.dart';
import 'package:house_of_tutor/StudentFindTutor.dart';
import 'package:house_of_tutor/services/academic_service.dart';

typedef _Data = ({List<Map<String, dynamic>> forMe, List<Map<String, dynamic>> asked});

/// Tutors recommended to the student, and other students asking for one.
class Recommendations extends StatefulWidget {
  const Recommendations({super.key});

  @override
  State<Recommendations> createState() => _RecommendationsState();
}

class _RecommendationsState extends State<Recommendations> {
  static const _tabs = ['For me', 'Requests to me'];

  final _page = GlobalKey<AttendancePageState<_Data>>();
  String _tab = _tabs.first;

  Future<_Data> _load() async {
    final results = await Future.wait([
      AcademicService.get('/api/Recommendation/for-me'),
      AcademicService.get('/api/Recommendation/requests-to-me'),
    ]);
    return (
      forMe: rows((results[0] as Map)['items']),
      asked: rows((results[1] as Map)['items']),
    );
  }

  @override
  Widget build(BuildContext context) => AttendancePage<_Data>(
        key: _page,
        title: 'Recommendations',
        load: _load,
        builder: (context, data) => [
          AttendanceTabs(
              options: _tabs, value: _tab, onChanged: (tab) => setState(() => _tab = tab)),
          if (_tab == _tabs.first) ...[
            if (data.forMe.isEmpty)
              const AttendanceEmpty(
                  'No recommendations yet. Ask a student from the Find Tutor screen.'),
            for (final item in data.forMe) _forMe(item),
          ] else ...[
            if (data.asked.isEmpty)
              const AttendanceEmpty('Nobody is waiting for your recommendation.'),
            for (final item in data.asked)
              _AskedCard(
                key: ValueKey(item['id']),
                item: item,
                onDone: () => _page.currentState?.reload(),
              ),
          ],
        ],
      );

  /// Opens the tutor search of the recommended course.
  Future<void> _find(Map<String, dynamic> item) async {
    try {
      final courses = rows(await AcademicService.get('/api/Student/my-courses'));
      if (!mounted) return;
      final open = courses.any((c) => c['course_id'] == item['course_id']);
      if (!open) {
        return showAttendanceMessage(
            context,
            'Add ${item['course_name']} to your courses first. You cannot search '
            'while you already have a tutor for it.',
            error: true);
      }
      final courseId = item['course_id'] as int;
      final name = '${item['course_name']}';
      final visiting = item['teaching_mode'] == 'Visiting';
      await AuthStore.instance.hydrate();
      final lat = AuthStore.instance.lastLat, lng = AuthStore.instance.lastLng;
      if (!mounted) return;
      if (visiting && (lat == null || lng == null)) {
        return showAttendanceMessage(
            context, 'Save your location in your profile first.',
            error: true);
      }
      await openAttendancePage(
          context,
          visiting
              ? StudentFindTutor(
                  courseId: courseId,
                  courseName: name,
                  userLat: lat,
                  userLng: lng,
                  recommendedTutorId: item['tutor_id'] as int,
                )
              : StudentFindTutorNonVisiting(
                  courseId: courseId,
                  courseName: name,
                  recommendedTutorId: item['tutor_id'] as int,
                ));
    } catch (error) {
      if (mounted) showAttendanceMessage(context, '$error', error: true);
    }
  }

  Widget _forMe(Map<String, dynamic> item) {
    final recommended = item['status'] == 'Recommended';
    final message = '${item['message'] ?? ''}';
    return AttendanceCard(children: [
      AttendanceTitle(recommended
          ? '${item['student_name']} recommended you ${item['tutor_name']} for ${item['course_name']}'
          : 'You asked ${item['student_name']} about ${item['course_name']}'),
      if (recommended && message.isNotEmpty) AttendanceNote('"$message"'),
      if (recommended)
        AttendanceButton(title: 'Find this tutor', onPressed: () => _find(item))
      else
        AttendanceNote(
            item['status'] == 'Declined' ? 'No recommendation.' : 'Waiting for an answer.'),
      AttendanceNote(day(item['date'])),
    ]);
  }
}

class _AskedCard extends StatefulWidget {
  const _AskedCard({super.key, required this.item, required this.onDone});

  final Map<String, dynamic> item;
  final VoidCallback onDone;

  @override
  State<_AskedCard> createState() => _AskedCardState();
}

class _AskedCardState extends State<_AskedCard> {
  final _message = TextEditingController();
  int? _tutorId;
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send(String path, Map<String, Object?> body) async {
    setState(() => _busy = true);
    final ok = await academicAction(context, () => AcademicService.post(path, body));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final tutors = rows(item['tutors']);
    _tutorId ??= tutors.isEmpty ? null : tutors.first['tutor_id'] as int;
    return AttendanceCard(children: [
      AttendanceTitle('${item['student_name']} asks for a ${item['course_name']} tutor'),
      AttendanceNote(day(item['date'])),
      if (tutors.isEmpty)
        const AttendanceNote('You have no available tutor for this course.')
      else ...[
        Wrap(spacing: 8, children: [
          for (final t in tutors)
            ChoiceChip(
              label: Text('${t['tutor_name']}'),
              selected: _tutorId == t['tutor_id'],
              onSelected: (_) => setState(() => _tutorId = t['tutor_id'] as int),
            ),
        ]),
        TextField(
          controller: _message,
          maxLength: 255,
          decoration: attendanceInput('Message (optional)'),
        ),
        AttendanceButton(
          title: 'Recommend',
          busy: _busy,
          onPressed: () => _send('/api/Recommendation/answer/${item['id']}',
              {'tutorId': _tutorId, 'message': _message.text.trim()}),
        ),
      ],
      AttendanceButton(
        title: 'Decline',
        outlined: true,
        onPressed: _busy
            ? null
            : () => _send('/api/Recommendation/decline/${item['id']}', const {}),
      ),
    ]);
  }
}

/// Button on the tutor search screens: ask students of this course for a tutor.
class AskStudentButton extends StatelessWidget {
  const AskStudentButton(
      {super.key, required this.courseId, required this.courseName});

  final int courseId;
  final String courseName;

  Future<void> _ask(BuildContext context) async {
    final sent = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _AskStudentDialog(courseId: courseId, courseName: courseName),
    );
    if (sent != null && context.mounted) {
      await scheduleAlert(context, 'Sent', sent);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => _ask(context),
          style: OutlinedButton.styleFrom(
            foregroundColor: schedulePrimary,
            backgroundColor: Colors.white,
            side: const BorderSide(color: schedulePrimary),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            textStyle:
                const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          icon: const Icon(Icons.group, size: 18),
          label: const Text('Ask a student to recommend a tutor'),
        ),
      );
}

/// Pops the server's message once the request is sent.
class _AskStudentDialog extends StatefulWidget {
  const _AskStudentDialog({required this.courseId, required this.courseName});

  final int courseId;
  final String courseName;

  @override
  State<_AskStudentDialog> createState() => _AskStudentDialogState();
}

class _AskStudentDialogState extends State<_AskStudentDialog> {
  /// Null while loading.
  List<Map<String, dynamic>>? _students;
  final _picked = <int>{};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await AcademicService.get(
          '/api/Recommendation/classmates/${widget.courseId}') as Map;
      if (mounted) setState(() => _students = rows(data['students']));
    } catch (error) {
      if (!mounted) return;
      setState(() => _students = []);
      await scheduleAlert(context, 'Error', '$error');
    }
  }

  Future<void> _send() async {
    if (_picked.isEmpty) {
      return scheduleAlert(
          context, 'Choose a student', 'Pick at least one student to ask.');
    }
    setState(() => _busy = true);
    try {
      final data = await AcademicService.post('/api/Recommendation/ask',
          {'courseId': widget.courseId, 'studentIds': _picked.toList()});
      if (mounted) {
        Navigator.pop(context, '${data is Map ? data['message'] ?? '' : ''}');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      await scheduleAlert(context, 'Error', '$error');
    }
  }

  Widget _row(Map<String, dynamic> student) {
    final asked = student['already_asked'] == true;
    final id = student['student_id'] as int;
    final note = asked
        ? 'Asked'
        : student['is_friend'] == true
            ? 'Friend'
            : '';
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: schedulePrimary,
      title: Text('${student['name']}', style: const TextStyle(fontSize: 14)),
      secondary: Text(note,
          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
      value: asked || _picked.contains(id),
      onChanged: asked || _busy
          ? null
          : (on) =>
              setState(() => on == true ? _picked.add(id) : _picked.remove(id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final students = _students;
    return AlertDialog(
      backgroundColor: Colors.white,
      title: Text(
        'Ask about ${widget.courseName.isEmpty ? 'this course' : widget.courseName}',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: students == null
            ? const Center(
                heightFactor: 1,
                child: CircularProgressIndicator(color: schedulePrimary))
            : students.isEmpty
                ? const Text('No other student has studied this course yet.',
                    style: TextStyle(color: Color(0xFF64748B)))
                : ListView(
                    shrinkWrap: true,
                    children: [for (final s in students) _row(s)],
                  ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          style:
              TextButton.styleFrom(foregroundColor: const Color(0xFF64748B)),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _send,
          style: FilledButton.styleFrom(backgroundColor: schedulePrimary),
          child: Text(_busy ? 'Sending...' : 'Ask'),
        ),
      ],
    );
  }
}

/// Above the search results when a recommended tutor was opened.
class RecommendedBanner extends StatelessWidget {
  const RecommendedBanner(
      {super.key, required this.tutorId, required this.tutors});

  final int tutorId;
  final List<dynamic> tutors;

  @override
  Widget build(BuildContext context) {
    var name = 'Recommended tutor';
    for (final t in tutors) {
      if (t is Map && '${t['tutor_id'] ?? t['tutorId']}' == '$tutorId') {
        name = '${t['tutor_name'] ?? name}';
      }
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.star, size: 19, color: recommendedColor),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Recommended: $name',
                  style: const TextStyle(
                      color: Color(0xFF92400E),
                      fontSize: 13,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              const Text(
                'This tutor is shown first. Tap an available slot to select '
                'them, then continue with the existing enrollment request.',
                style: TextStyle(
                    color: Color(0xFFA16207), fontSize: 12, height: 1.4),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

/// Border of the recommended tutor's card.
const recommendedColor = Color(0xFFF59E0B);

class TopPickBadge extends StatelessWidget {
  const TopPickBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text('Top pick',
            style: TextStyle(
                color: Color(0xFFB45309),
                fontSize: 11,
                fontWeight: FontWeight.w800)),
      );
}

/// Recommends the student's own tutor to another student.
class RecommendTutorDialog extends StatefulWidget {
  const RecommendTutorDialog(
      {super.key, required this.tutorId, required this.courseId, required this.tutorName});

  final int tutorId;
  final int courseId;
  final String tutorName;

  @override
  State<RecommendTutorDialog> createState() => _RecommendTutorDialogState();
}

class _RecommendTutorDialogState extends State<RecommendTutorDialog> {
  final _name = TextEditingController();
  final _message = TextEditingController();
  List<Map<String, dynamic>> _students = [];
  int? _studentId;
  int _search = 0;

  @override
  void initState() {
    super.initState();
    _find('');
  }

  @override
  void dispose() {
    _name.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _find(String name) async {
    final request = ++_search;
    try {
      final data = await AcademicService.get(
          '/api/Student/search-students?name=${Uri.encodeQueryComponent(name.trim())}') as Map;
      if (!mounted || request != _search) return;
      setState(() => _students = rows(data['students']));
    } catch (error) {
      if (mounted) showAttendanceMessage(context, '$error', error: true);
    }
  }

  Future<void> _send() async {
    final ok = await academicAction(
        context,
        () => AcademicService.post('/api/Recommendation/send', {
              'studentId': _studentId,
              'courseId': widget.courseId,
              'tutorId': widget.tutorId,
              'message': _message.text.trim(),
            }));
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Recommend ${widget.tutorName}'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: _name,
              onChanged: (value) {
                _studentId = null;
                _find(value);
              },
              decoration: attendanceInput('Search student by name'),
            ),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final s in _students)
                  ListTile(
                    title: Text('${s['fullName']}'),
                    selected: _studentId == s['studentId'],
                    trailing: _studentId == s['studentId'] ? const Icon(Icons.check) : null,
                    onTap: () => setState(() => _studentId = s['studentId'] as int),
                  ),
              ]),
            ),
            TextField(
              controller: _message,
              maxLength: 255,
              decoration: attendanceInput('Message (optional)'),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
              onPressed: _studentId == null ? null : _send, child: const Text('Recommend')),
        ],
      );
}
