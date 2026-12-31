import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/StudentFindNonVisitingTutor.dart';
import 'package:house_of_tutor/StudentFindTutor.dart';
import 'package:house_of_tutor/TopicStudyBooking.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/auth_store.dart';

// Help with one topic of an enrolled course: the form, then the requests already
// sent.

const String _routeName = 'topic-study';

Route<void> topicStudyRoute() => MaterialPageRoute(
      settings: const RouteSettings(name: _routeName),
      builder: (_) => const TopicStudyScreen(),
    );

/// Goes back to the Topic Help screen, or opens it when it is not underneath.
void openTopicStudy(NavigatorState navigator) {
  var found = false;
  navigator.popUntil((route) {
    found = route.settings.name == _routeName;
    return found || route.isFirst;
  });
  if (!found) navigator.push(topicStudyRoute());
}

const List<String> _levels = ['Beginner', 'Medium', 'Advanced'];

typedef _Data = ({
  List<Map<String, dynamic>> courses,
  List<Map<String, dynamic>> requests
});

class TopicStudyScreen extends StatefulWidget {
  const TopicStudyScreen({super.key});

  @override
  State<TopicStudyScreen> createState() => _TopicStudyScreenState();
}

class _TopicStudyScreenState extends State<TopicStudyScreen> {
  final _problem = TextEditingController();
  int? _courseId;
  int? _topicId;
  String _level = 'Beginner';
  int _sessions = 1;
  bool _busy = false;

  @override
  void dispose() {
    _problem.dispose();
    super.dispose();
  }

  Future<_Data> _load() async {
    final courses =
        maps(await AcademicService.get('/api/Student/topic-study/courses'));
    final requests =
        maps(await AcademicService.get('/api/Student/topic-study'));
    return (courses: courses, requests: requests);
  }

  /// The ordinary tutor search, told which topic it is for.
  Future<void> _search(Map<String, dynamic> course, Map<String, dynamic> topic,
      {required bool visiting}) async {
    final info = TopicRequestInfo(
      courseId: course['courseId'] as int,
      topicId: topic['topicId'] as int,
      topicName: '${topic['topicName']}',
      level: _level,
      sessions: _sessions,
      problem: _problem.text.trim(),
    );
    final courseName = '${course['courseName']}';
    final Widget screen;
    if (visiting) {
      await AuthStore.instance.hydrate();
      final lat = AuthStore.instance.lastLat, lng = AuthStore.instance.lastLng;
      if (!mounted) return;
      if (lat == null || lng == null) {
        return showNotice(
            context, 'Location not found', 'Please enable location access.');
      }
      screen = StudentFindTutor(
          courseId: info.courseId,
          courseName: courseName,
          userLat: lat,
          userLng: lng,
          topic: info);
    } else {
      screen = StudentFindTutorNonVisiting(
          courseId: info.courseId, courseName: courseName, topic: info);
    }
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  Future<void> _answer(dynamic id, String path, Map<String, dynamic> body,
      Future<void> Function() reload) async {
    setState(() => _busy = true);
    try {
      final result = await AcademicService.put(
          '/api/Student/topic-study/$id/$path', body);
      if (mounted) {
        await showNotice(context, 'Topic request',
            '${result is Map ? result['message'] : 'Saved.'}');
      }
    } catch (error) {
      if (mounted) await showNotice(context, 'Not done', '$error');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await reload();
  }

  @override
  Widget build(BuildContext context) => RefScreen<_Data>(
        title: 'Topic Help',
        load: _load,
        builder: (context, data, reload, loading) => [
          const AttendanceSection('Ask a tutor to teach one topic'),
          if (data.courses.isEmpty)
            const AttendanceEmpty('Enrol in a course first.')
          else
            _form(data.courses),
          const AttendanceSection('My topic requests'),
          if (data.requests.isEmpty)
            const AttendanceEmpty('No topic requests yet.'),
          for (final r in data.requests) _request(r, reload),
        ],
      );

  Widget _form(List<Map<String, dynamic>> courses) {
    final course = courses.where((c) => c['courseId'] == _courseId).firstOrNull;
    final topics = maps(course?['topics']);
    final topic = topics.where((t) => t['topicId'] == _topicId).firstOrNull;
    return AttendanceCard(children: [
      AttendanceDropdown<int>(
        label: 'Course',
        placeholder: 'Choose an enrolled course',
        selected: [if (_courseId != null) _courseId!],
        onChanged: (ids) => setState(() {
          _courseId = ids.first;
          _topicId = null;
        }),
        options: [
          for (final c in courses)
            AttendanceOption(c['courseId'] as int, '${c['courseName']}'),
        ],
      ),
      if (course != null && topics.isEmpty)
        const AttendanceNote('This course has no topics yet.')
      else if (course != null)
        AttendanceDropdown<int>(
          label: 'Topic',
          placeholder: 'Choose the topic',
          searchable: true,
          selected: [if (_topicId != null) _topicId!],
          onChanged: (ids) => setState(() => _topicId = ids.first),
          options: [
            for (final t in topics)
              AttendanceOption(t['topicId'] as int, '${t['topicName']}'),
          ],
        ),
      RefInput(
        label: 'Your learning problem (optional)',
        controller: _problem,
        multiline: true,
        maxLength: 1000,
      ),
      const AttendanceNote('Level'),
      AttendanceTabs(
        options: _levels,
        value: _level,
        onChanged: (value) => setState(() => _level = value),
      ),
      AttendanceDropdown<int>(
        label: 'Duration (each class is 1 hour)',
        placeholder: '',
        selected: [_sessions],
        onChanged: (v) => setState(() => _sessions = v.first),
        options: [
          for (var i = 1; i <= 8; i++)
            AttendanceOption(i, '$i session(s), $i hour(s)'),
        ],
      ),
      const AttendanceNote(
          'Choose the tutor next, then a date and free hour for each session.'),
      AttendanceButton(
        title: 'Find Visiting Tutor',
        onPressed: topic == null
            ? null
            : () => _search(course!, topic, visiting: true),
      ),
      AttendanceButton(
        title: 'Find Non-Visiting Tutor',
        outlined: true,
        onPressed: topic == null
            ? null
            : () => _search(course!, topic, visiting: false),
      ),
    ]);
  }

  Widget _request(
      Map<String, dynamic> r, Future<void> Function() reload) {
    final suggested = r['status'] == 'Suggested';
    final id = r['topicRequestId'];
    return AttendanceCard(children: [
      AttendanceTitle('${r['topicName']}'),
      Align(
        alignment: Alignment.centerLeft,
        child: AttendanceBadge(status: '${r['status']}'),
      ),
      AttendanceNote(
          '${r['courseName']} · ${r['tutorName']} · ${r['teachingMode']} · ${r['level']}'),
      if (suggested)
        const AttendanceNote('Your tutor suggests these times instead:'),
      for (final s in maps(r['sessions'])) ...[
        AttendanceNote('${niceDate('${s['date']}')}, ${s['time']}'
            '${s['room'] != null ? ' · ${s['room']}' : ''}'
            '${s['status'] == 'Complete' ? ' · held' : ''}'),
        if (s['problem'] != null)
          AttendanceNote('Not available now: ${s['problem']}'),
      ],
      AttendanceNote('Estimated fee ${rupees(r['estimatedFee'])} '
          '(${r['sessionCount']} × ${rupees(r['hourlyFee'])})'),
      if (r['reason'] != null)
        AttendanceNote(
            '${suggested ? "Tutor's note" : 'Reason'}: ${r['reason']}'),
      if (suggested) ...[
        AttendanceButton(
          title: 'Accept these times',
          busy: _busy,
          onPressed: () =>
              _answer(id, 'suggestion', {'accept': true}, reload),
        ),
        AttendanceButton(
          title: 'Decline',
          outlined: true,
          danger: true,
          onPressed: _busy
              ? null
              : () => _answer(id, 'suggestion', {'accept': false}, reload),
        ),
      ],
      if (r['status'] == 'Pending')
        AttendanceButton(
          title: 'Cancel request',
          outlined: true,
          danger: true,
          onPressed:
              _busy ? null : () => _answer(id, 'cancel', const {}, reload),
        ),
    ]);
  }
}
