import 'package:house_of_tutor/services/auth_store.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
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
              : StudentFindTutorNonVisiting(courseId: courseId, courseName: name));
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

/// Asks classmates of a course to recommend a tutor.
Future<void> askStudentsToRecommend(BuildContext context, int courseId) async {
  List<Map<String, dynamic>> students;
  try {
    final data =
        await AcademicService.get('/api/Recommendation/classmates/$courseId') as Map;
    students = rows(data['students']);
  } catch (error) {
    if (context.mounted) showAttendanceMessage(context, '$error', error: true);
    return;
  }
  if (!context.mounted) return;
  if (students.isEmpty) {
    return showAttendanceMessage(context, 'No other student has studied this course yet.');
  }

  final picked = <int>{};
  final send = await showDialog<bool>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => AlertDialog(
        title: const Text('Ask a student'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(shrinkWrap: true, children: [
            for (final s in students)
              CheckboxListTile(
                title: Text('${s['name']}'),
                subtitle: s['already_asked'] == true
                    ? const Text('Asked')
                    : s['is_friend'] == true
                        ? const Text('Friend')
                        : null,
                value: s['already_asked'] == true || picked.contains(s['student_id']),
                onChanged: s['already_asked'] == true
                    ? null
                    : (on) => setState(() => on == true
                        ? picked.add(s['student_id'] as int)
                        : picked.remove(s['student_id'])),
              ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true), child: const Text('Ask')),
        ],
      ),
    ),
  );
  if (send != true || picked.isEmpty || !context.mounted) return;
  await academicAction(
      context,
      () => AcademicService.post('/api/Recommendation/ask',
          {'courseId': courseId, 'studentIds': picked.toList()}));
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
