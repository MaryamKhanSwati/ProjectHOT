// Tutor: lesson planning.
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/LessonDetail.dart';
import 'package:house_of_tutor/LessonPlanForm.dart';
import 'package:house_of_tutor/LessonWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

class TutorLessons extends StatefulWidget {
  const TutorLessons({super.key});

  @override
  State<TutorLessons> createState() => _TutorLessonsState();
}

class _TutorLessonsState extends State<TutorLessons> {
  final _page = GlobalKey<AttendancePageState<Map>>();
  String _tab = 'Lessons';

  // The screen is loaded again after returning from a lesson or a form.
  Future<void> _go(Widget screen) async {
    await openAttendancePage(context, screen);
    if (mounted) _page.currentState?.reload();
  }

  void _open(Map lesson) =>
      _go(LessonDetail(lessonId: (lesson['lessonId'] as num).toInt()));

  Widget _classCard(Map item) {
    final lesson = item['lesson'];
    if (lesson is Map) return LessonCard(lesson, onTap: () => _open(lesson));
    final waiting = (item['waitingObjectives'] as num?) ?? 0;

    return AttendanceCard(
      children: [
        AttendanceTitle('${item['courseTitle'] ?? ''}'),
        AttendanceNote(lessonWho(item)),
        AttendanceNote(lessonWhen(item)),
        AttendanceNote('No lesson plan'
            '${waiting > 0 ? ' · $waiting earlier objective(s) will be added' : ''}'),
        if (item['canPlan'] == true)
          AttendanceButton(
            title: 'Create lesson plan',
            onPressed: () => _go(LessonPlanForm(
              requestId: (item['requestId'] as num).toInt(),
              studyGroupId: (item['studyGroupId'] as num?)?.toInt(),
            )),
          )
        else
          const AttendanceNote(
              'The class has started, so a plan can no longer be added.'),
      ],
    );
  }

  List<Widget> _group(String title, dynamic lessons, [String? empty]) {
    final list = rows(lessons);
    return [
      AttendanceSection(title),
      if (list.isEmpty && empty != null) AttendanceEmpty(empty),
      for (final lesson in list)
        LessonCard(lesson, onTap: () => _open(lesson)),
    ];
  }

  List<Widget> _lessons(Map data) {
    final today = rows(data['today']);
    final upcoming = rows(data['upcoming']);
    return [
      const AttendanceSection('Today'),
      if (today.isEmpty) const AttendanceEmpty('No classes today.'),
      for (final item in today) _classCard(item),
      if (rows(data['waitingForProgress']).isNotEmpty)
        ..._group('Waiting for progress', data['waitingForProgress']),
      const AttendanceSection('Upcoming'),
      if (upcoming.isEmpty)
        const AttendanceEmpty('No classes in the next 14 days.'),
      for (final item in upcoming) _classCard(item),
      ..._group('Partially completed', data['partiallyCompleted'],
          'No partially completed lessons.'),
      ..._group(
          'Completed', data['completed'], 'No completed lessons yet.'),
    ];
  }

  List<Widget> _pending(Map data) {
    final pending = rows(data['pending']);
    final carried = rows(data['carriedForward']);
    return [
      const AttendanceSection('Pending objectives'),
      if (pending.isEmpty)
        const AttendanceEmpty('Nothing is waiting for a new lesson plan.'),
      for (final item in pending) WaitingCard(item),
      const AttendanceSection('Carried forward to coming lessons'),
      if (carried.isEmpty)
        const AttendanceEmpty('No carried-forward objectives.'),
      for (final item in carried)
        AttendanceCard(
          onTap: () => _open(item),
          children: [
            AttendanceTitle('${item['lessonTitle'] ?? ''}'),
            AttendanceNote(
                '${lessonWho(item)} · ${lessonDate(item['classDate'])}'),
            ObjectiveRow(item['objective'] as Map),
          ],
        ),
    ];
  }

  List<Widget> _progress(Map data) {
    final subjects = rows(data['subjects']);
    return [
      const AttendanceNote(
          'A topic is covered when every objective planned for it is completed.'),
      const SizedBox(height: 8),
      if (subjects.isEmpty)
        const AttendanceEmpty(
            'Progress appears after your first lesson plan.'),
      for (final subject in subjects) SubjectCard(subject),
    ];
  }

  @override
  Widget build(BuildContext context) => AttendancePage<Map>(
        key: _page,
        title: 'Lesson Planning',
        load: () async =>
            await AcademicService.get('/api/lesson-plans/tutor') as Map,
        builder: (context, data) => [
          AttendanceTabs(
            options: const ['Lessons', 'Pending', 'History', 'Progress'],
            value: _tab,
            onChanged: (value) => setState(() => _tab = value),
          ),
          if (_tab == 'Lessons') ..._lessons(data),
          if (_tab == 'Pending') ..._pending(data),
          if (_tab == 'History') _History(onOpen: _go),
          if (_tab == 'Progress') ..._progress(data),
        ],
      );
}

class _History extends StatefulWidget {
  const _History({required this.onOpen});

  final Future<void> Function(Widget screen) onOpen;

  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  String _person = '';
  String _course = '';
  Map? _data;
  String? _error;
  bool _loading = true;
  int _latest = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = ++_latest;
    setState(() {
      _loading = true;
      _error = null;
    });
    final query = [
      if (_person.isNotEmpty) _person.replaceFirst(':', '='),
      if (_course.isNotEmpty) 'courseId=$_course',
    ].join('&');
    try {
      final data = await AcademicService.get(
          '/api/lesson-plans/tutor/history${query.isEmpty ? '' : '?$query'}');
      if (mounted && id == _latest) {
        setState(() {
          _data = data as Map;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted && id == _latest) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Widget _filter(String label, String value,
          List<AttendanceOption<String>> options, ValueChanged<String> set) =>
      AttendanceDropdown<String>(
        label: label,
        placeholder: 'All',
        selected: [value],
        options: [const AttendanceOption('', 'All'), ...options],
        onChanged: (chosen) {
          set(chosen.firstOrNull ?? '');
          _load();
        },
      );

  Future<void> _open(Map lesson) async {
    await widget.onOpen(
        LessonDetail(lessonId: (lesson['lessonId'] as num).toInt()));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;

    if (data == null) {
      if (_error != null) {
        return AttendanceCard(children: [
          AttendanceNote(_error!),
          AttendanceButton(
              title: 'Try again', outlined: true, onPressed: _load),
        ]);
      }
      return AttendanceEmpty(_loading ? 'Loading...' : 'No lessons yet.');
    }

    final lessons = rows(data['lessons']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _filter('Student or group', _person, [
          for (final s in rows(data['students']))
            AttendanceOption('studentId:${s['id']}', '${s['name']}'),
          for (final g in rows(data['groups']))
            AttendanceOption('studyGroupId:${g['id']}', 'Group: ${g['name']}'),
        ], (value) => _person = value),
        _filter('Subject', _course, [
          for (final c in rows(data['courses']))
            AttendanceOption('${c['id']}', '${c['name']}'),
        ], (value) => _course = value),
        if (_error != null) AttendanceNote(_error!),
        if (lessons.isEmpty) const AttendanceEmpty('No lessons found.'),
        for (final lesson in lessons)
          LessonCard(lesson, onTap: () => _open(lesson)),
      ],
    );
  }
}
