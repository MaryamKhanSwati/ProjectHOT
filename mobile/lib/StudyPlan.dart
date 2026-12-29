import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/StudentAssessments.dart';
import 'package:house_of_tutor/StudyPreferences.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

// ====================================================================
// SMART STUDY PLAN  (student, /api/study-plan)
// ====================================================================

// Status names the shared badge already has a colour for.
const _tagColors = {
  'High': 'Absent',
  'Medium': 'Late',
  'Low': 'Scheduled',
  'Weak': 'Absent',
  'Needs Improvement': 'Late',
  'Average': 'Scheduled',
  'Strong': 'Present',
};

Widget _tag(dynamic label, [String suffix = '']) => AttendanceBadge(
    status: _tagColors['$label'] ?? '$label', label: '$label$suffix');

Widget _tags(List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 6, runSpacing: 6, children: children),
    );

String _dayTitle(String date, String today) {
  const names = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
    'Sunday',
  ];
  final parsed = DateTime.tryParse(date);
  final name = date == today
      ? 'Today'
      : parsed == null
          ? ''
          : names[parsed.weekday - 1];
  return '$name · ${niceDate(date)}';
}

class StudyTaskCard extends StatelessWidget {
  const StudyTaskCard(this.task,
      {super.key, this.children = const [], this.showDate = false});

  final Map<String, dynamic> task;
  final List<Widget> children;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final status = '${task['status']}';
    return AttendanceCard(children: [
      AttendanceTitle('${task['topicName']}'),
      AttendanceNote(
          '${task['courseTitle']} · ${task['activity']} · ${task['minutes']} minutes'
          '${showDate ? ' · ${niceDate('${task['taskDate']}')}' : ''}'),
      _tags([
        _tag(task['priority'], ' priority'),
        AttendanceBadge(
          status: status == 'Pending'
              ? 'Late'
              : status == 'Completed'
                  ? 'Present'
                  : status,
          label: status,
        ),
        if (task['fromTutor'] == true)
          const AttendanceBadge(status: 'Scheduled', label: 'From tutor'),
      ]),
      ...children,
    ]);
  }
}

class StudyTopicCard extends StatelessWidget {
  const StudyTopicCard(this.topic, {super.key});

  final Map<String, dynamic> topic;

  @override
  Widget build(BuildContext context) {
    final covered = topic['completed'] == true;
    return AttendanceCard(children: [
      AttendanceTitle('${topic['topicName']}'),
      AttendanceNote(
          '${topic['courseTitle']}${topic['latest'] != null ? ' · Latest result ${percent(topic['latest'])}' : ''}'),
      _tags([
        _tag(topic['category']),
        AttendanceBadge(
          status: covered ? 'Present' : 'Late',
          label: covered ? 'Covered in class' : 'Not covered yet',
        ),
      ]),
      AttendanceNote('${topic['reason']}'),
    ]);
  }
}

/// Learning progress, shared by the student and the tutor.
class StudyProgressView extends StatelessWidget {
  const StudyProgressView(this.progress, {super.key});

  final Map progress;

  @override
  Widget build(BuildContext context) {
    final today = progress['today'] as Map;
    final weeks = rows(progress['weeks']);
    final most = weeks.fold<num>(
        1, (m, w) => (w['minutes'] as num) > m ? w['minutes'] as num : m);
    final goal = progress['weeklyGoalMinutes'] as num? ?? 0;
    final minutes = progress['weekMinutes'] as num? ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AcademicMetrics({
          'Total topics': '${progress['totalTopics']}',
          'Covered in class': '${progress['completedTopics']}',
          'Pending topics': '${progress['pendingTopics']}',
          'Weak topics': '${progress['weakTopics']}',
          'Under revision': '${progress['revisionTopics']}',
          'Study tasks this week':
              '${progress['weekCompleted']}/${progress['weekPlanned']}',
        }),
        PercentBars([
          ('Overall learning progress', progress['overallPercentage'] as num?),
          ("Today's study tasks", today['percentage'] as num?),
          ("This week's study tasks", progress['weekPercentage'] as num?),
          if (goal > 0)
            (
              'Weekly goal: $minutes of $goal minutes',
              (100 * minutes / goal) > 100 ? 100 : 100 * minutes / goal
            ),
        ]),
        const AttendanceSection('This week, day by day'),
        PercentBars([
          for (final d in rows(progress['days']))
            (
              '${d['day']} · ${d['completed']} of ${d['planned']} done',
              d['percentage'] as num?
            ),
        ]),
        const AttendanceSection('Minutes studied, last 6 weeks'),
        AttendanceCard(children: [
          for (final w in weeks)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AttendanceNote(
                      'Week of ${niceDate('${w['start']}')}: ${w['minutes']} minutes'),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: (w['minutes'] as num) / most,
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(5),
                    color: attendancePrimary,
                    backgroundColor: attendanceBorder,
                  ),
                ],
              ),
            ),
        ]),
        const AttendanceNote(
            'Self-study is kept separate from class attendance. Topics are covered only through your classes.'),
      ],
    );
  }
}

const _adviceKinds = {
  'Practice': 'Practice',
  'Revision': 'Revision',
  'PlanChange': 'Plan change',
  'Feedback': 'Feedback',
};

class StudyAdviceText extends StatelessWidget {
  const StudyAdviceText(this.advice, {super.key});

  final Map<String, dynamic> advice;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AttendanceTitle(
              '${_adviceKinds[advice['kind']] ?? advice['kind']}${advice['topicName'] != null ? ': ${advice['topicName']}' : ''}'),
          AttendanceNote('${advice['courseTitle']} · ${advice['tutorName']}'),
          if ((advice['message'] ?? '') != '')
            AttendanceNote('${advice['message']}'),
        ],
      );
}

class StudyPlan extends StatefulWidget {
  const StudyPlan({super.key});

  @override
  State<StudyPlan> createState() => _StudyPlanState();
}

class _StudyPlanState extends State<StudyPlan> {
  final _page = GlobalKey<AttendancePageState<Map<String, dynamic>>>();
  String _tab = 'Today';
  bool _busy = false;

  Future<void> _reload() async => _page.currentState?.reload();

  /// Saves one change and loads the plan again. True when it was saved.
  Future<bool> _run(String path, String method, [Object? body]) async {
    if (_busy) return false;
    setState(() => _busy = true);
    var saved = true;
    try {
      final url = '/api/study-plan/$path';
      if (method == 'PUT') {
        await AcademicService.put(url, body);
      } else {
        await AcademicService.post(url, body);
      }
    } catch (error) {
      saved = false;
      if (mounted) await showNotice(context, 'Study plan', error.toString());
    }
    await _reload();
    if (mounted) setState(() => _busy = false);
    return saved;
  }

  Future<bool> _setStatus(Map task, String status) => _run(
      'tasks/${task['studyTaskId']}/status', 'PUT', {'status': status});

  Future<void> _open(Widget page) async {
    await openAttendancePage(context, page);
    await _reload();
  }

  Future<void> _details(Map<String, dynamic> task) => showDialog<void>(
        context: context,
        builder: (_) => _TaskDialog(task: task, run: _run),
      );

  List<Widget> _taskList(List<Map<String, dynamic>> tasks) => [
        for (final task in tasks)
          StudyTaskCard(task, children: [
            if (task['status'] == 'Pending')
              AttendanceButton(
                title: 'Mark as completed',
                busy: _busy,
                onPressed: () => _setStatus(task, 'Completed'),
              ),
            AttendanceButton(
              title: 'Details',
              outlined: true,
              onPressed: () => _details(task),
            ),
          ]),
      ];

  Widget get _setup => AttendanceCard(children: [
        const AttendanceTitle('Start your study plan'),
        const AttendanceNote(
            'Choose how much time you can study each day. Your plan is then made from your subjects, results and classes.'),
        AttendanceButton(
          title: 'Choose study time',
          onPressed: () => _open(const StudyPreferences()),
        ),
      ]);

  List<Widget> _today(Map<String, dynamic> data) {
    final configured = data['configured'] == true;
    final missed = rows(data['missed']);
    final suggested = rows(data['suggestedDates']);
    final advice = rows(data['recommendations']);
    final today = rows(data['today']);
    final upcoming = rows(data['upcomingAssessments']);
    final progress = (data['progress'] as Map)['today'] as Map;

    return [
      if (!configured) _setup,
      if (missed.isNotEmpty) ...[
        const AttendanceSection('Missed tasks'),
        for (final task in missed)
          StudyTaskCard(task, showDate: true, children: [
            AttendanceNote(_suggestion(suggested, task)),
            AttendanceButton(
              title: 'Details',
              outlined: true,
              onPressed: () => _details(task),
            ),
          ]),
        if (suggested.isNotEmpty)
          AttendanceButton(
            title: 'Accept all suggested dates',
            busy: _busy,
            onPressed: () => _run('tasks/accept-suggested', 'POST'),
          ),
      ],
      if (advice.isNotEmpty) const AttendanceSection('Advice from your tutor'),
      for (final item in advice) _adviceCard(item),
      if (configured) ...[
        const AttendanceSection("Today's study plan"),
        if (today.isNotEmpty)
          PercentBars([
            (
              '${progress['completed']} of ${progress['planned']} tasks done',
              progress['percentage'] as num?
            ),
          ])
        else
          const AttendanceEmpty('No study tasks for today.'),
        ..._taskList(today),
      ],
      const AttendanceSection('Upcoming assessments'),
      if (upcoming.isEmpty) const AttendanceEmpty('No upcoming assessments.'),
      for (final a in upcoming) _assessmentCard(a),
    ];
  }

  static String _suggestion(List<Map<String, dynamic>> suggested, Map task) {
    for (final s in suggested) {
      if (s['studyTaskId'] == task['studyTaskId']) {
        return 'Suggested new date: ${niceDate('${s['date']}')}';
      }
    }
    return 'No free day found. Choose a date yourself.';
  }

  Widget _adviceCard(Map<String, dynamic> advice) {
    final adds = advice['kind'] == 'Practice' || advice['kind'] == 'Revision';
    Future<bool> answer(bool accept) => _run(
        'recommendations/${advice['recommendationId']}/respond',
        'POST',
        {'accept': accept});

    return AttendanceCard(children: [
      StudyAdviceText(advice),
      AttendanceButton(
        title: adds ? 'Add to plan' : 'Mark as read',
        busy: _busy,
        onPressed: () => answer(true),
      ),
      if (adds)
        AttendanceButton(
          title: 'Dismiss',
          outlined: true,
          onPressed: _busy ? null : () => answer(false),
        ),
    ]);
  }

  Widget _assessmentCard(Map<String, dynamic> a) {
    final pending = texts(a['pendingTopics']);
    return AttendanceCard(
      onTap: () => _open(
          StudentAssessmentDetail(assessmentId: a['assessmentId'] as int)),
      children: [
        AttendanceTitle('${a['title']}'),
        AttendanceNote(
            '${a['courseTitle']} · ${assessmentTypes[a['type']] ?? a['type']} · ${niceDate('${a['date']}')} '
            '(${a['inDays'] == 0 ? 'today' : 'in ${a['inDays']} day(s)'})'),
        if (pending.isNotEmpty)
          AttendanceNote('Not covered yet: ${pending.join(', ')}'),
      ],
    );
  }

  List<Widget> _week(Map<String, dynamic> data) {
    if (data['configured'] != true) return [_setup];
    final week = rows(data['week']);
    final today = '${((data['progress'] as Map)['today'] as Map)['date']}';
    final days = {for (final t in week) '${t['taskDate']}'};
    return [
      if (days.isEmpty)
        const AttendanceEmpty('No study tasks in the next 7 days.'),
      for (final day in days) ...[
        AttendanceSection(_dayTitle(day, today)),
        ..._taskList(week.where((t) => t['taskDate'] == day).toList()),
      ],
      AttendanceButton(
        title: 'Study history',
        outlined: true,
        onPressed: () => _open(const StudyHistory()),
      ),
    ];
  }

  List<Widget> _topics(Map<String, dynamic> data) {
    final weak = rows(data['weakTopics']);
    final recommended = rows(data['recommendedTopics']);
    final withoutTopics = texts(data['coursesWithoutTopics']);
    return [
      const AttendanceSection('Weak topics'),
      if (weak.isEmpty)
        const AttendanceEmpty('No weak topics in published results.'),
      for (final t in weak) StudyTopicCard(t),
      const AttendanceSection('Recommended topics'),
      if (recommended.isEmpty)
        const AttendanceEmpty('Nothing to recommend yet.'),
      for (final t in recommended)
        AttendanceCard(children: [
          AttendanceTitle('${t['topicName']}'),
          AttendanceNote('${t['courseTitle']}. ${t['reason']}'),
          _tags([_tag(t['priority'], ' priority')]),
        ]),
      const AttendanceSection('All topics'),
      for (final t in rows(data['topics'])) StudyTopicCard(t),
      if (withoutTopics.isNotEmpty)
        AttendanceCard(children: [
          const AttendanceTitle('Subjects without topics'),
          AttendanceNote(
              '${withoutTopics.join(', ')}. These can be planned after the Admin adds their topics.'),
        ]),
    ];
  }

  @override
  Widget build(BuildContext context) => AttendancePage<Map<String, dynamic>>(
        key: _page,
        title: 'Smart Study Plan',
        load: () => getObject('/api/study-plan'),
        builder: (context, data) => [
          AttendanceTabs(
            options: const ['Today', 'Week', 'Topics', 'Progress'],
            value: _tab,
            onChanged: (value) => setState(() => _tab = value),
          ),
          if (data['realisticDate'] != null)
            AttendanceCard(children: [
              const AttendanceTitle('Your target date is too early'),
              AttendanceNote(
                  'With ${data['dailyMinutes']} minutes a day you could finish around ${niceDate('${data['realisticDate']}')}, not ${niceDate('${data['targetDate']}')}. Add study time or choose a later date.'),
            ]),
          if (_tab == 'Today') ..._today(data),
          if (_tab == 'Week') ..._week(data),
          if (_tab == 'Topics') ..._topics(data),
          if (_tab == 'Progress') StudyProgressView(data['progress'] as Map),
          if (data['configured'] == true)
            AttendanceButton(
              title: 'Study time and reminders',
              outlined: true,
              onPressed: () => _open(const StudyPreferences()),
            ),
        ],
      );
}

/// Details of one task: complete it, move it or set it back.
class _TaskDialog extends StatefulWidget {
  const _TaskDialog({required this.task, required this.run});

  final Map<String, dynamic> task;
  final Future<bool> Function(String path, String method, [Object? body]) run;

  @override
  State<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<_TaskDialog> {
  String? _date;
  bool _busy = false;

  Future<void> _send(String action, String method, Object body) async {
    setState(() => _busy = true);
    final saved = await widget.run(
        'tasks/${widget.task['studyTaskId']}/$action', method, body);
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    return AlertDialog(
      title: Text('${task['topicName']}'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AttendanceNote(
                  '${task['courseTitle']} · ${task['activity']} · ${task['minutes']} minutes'),
              AttendanceNote('Planned for ${niceDate('${task['taskDate']}')}'),
              AttendanceNote('Why: ${task['reason']}'),
              if (task['status'] == 'Pending') ...[
                AttendanceButton(
                  title: 'Mark as completed',
                  busy: _busy,
                  onPressed: () =>
                      _send('status', 'PUT', {'status': 'Completed'}),
                ),
                const AttendanceSection('Move to another day'),
                FeatureDateField(
                  label: 'New date',
                  value: _date,
                  firstDate: DateTime.now(),
                  onChanged: (value) => setState(() => _date = value),
                ),
                AttendanceButton(
                  title: 'Move task',
                  outlined: true,
                  busy: _busy,
                  onPressed: _date == null
                      ? null
                      : () => _send('reschedule', 'POST', {'date': _date}),
                ),
              ],
              if (task['canUndo'] == true)
                AttendanceButton(
                  title: 'Set back to pending',
                  outlined: true,
                  busy: _busy,
                  onPressed: () =>
                      _send('status', 'PUT', {'status': 'Pending'}),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class StudyHistory extends StatefulWidget {
  const StudyHistory({super.key});

  @override
  State<StudyHistory> createState() => _StudyHistoryState();
}

class _StudyHistoryState extends State<StudyHistory> {
  final _page = GlobalKey<AttendancePageState<List<Map<String, dynamic>>>>();
  String _from =
      toApiDate(DateTime.now().subtract(const Duration(days: 30)));
  String _to = toApiDate(DateTime.now());

  void _change(VoidCallback change) {
    setState(change);
    _page.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) =>
      AttendancePage<List<Map<String, dynamic>>>(
        key: _page,
        title: 'Study History',
        load: () async => rows(await AcademicService.get(
            '/api/study-plan/history?from=$_from&to=$_to')),
        builder: (context, tasks) => [
          Row(children: [
            Expanded(
              child: FeatureDateField(
                label: 'From',
                value: _from,
                onChanged: (value) => _change(() => _from = value),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FeatureDateField(
                label: 'To',
                value: _to,
                onChanged: (value) => _change(() => _to = value),
              ),
            ),
          ]),
          if (tasks.isEmpty)
            const AttendanceEmpty('No study tasks in these dates.'),
          for (final task in tasks) StudyTaskCard(task, showDate: true),
        ],
      );
}

/// Dashboard summary of the study plan. Shows nothing if it cannot be loaded,
/// so the dashboard always works.
class StudyPlanCard extends StatelessWidget {
  const StudyPlanCard({super.key});

  @override
  Widget build(BuildContext context) => LoadSection<Map<String, dynamic>>(
        reloadOnReturn: true,
        load: () => getObject('/api/study-plan'),
        builder: (context, data, error, loading, reload) {
          if (data == null) return const SizedBox.shrink();
          final pending = rows(data['today'])
              .where((t) => t['status'] == 'Pending')
              .toList();
          final weak = rows(data['weakTopics']);
          final missed = rows(data['missed']);
          final advice = rows(data['recommendations']);

          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: AttendanceCard(
              onTap: () => openAttendancePage(context, const StudyPlan()),
              children: [
                const AttendanceTitle('Smart Study Plan'),
                AttendanceNote(data['configured'] != true
                    ? 'Tap to choose your study time and start your plan.'
                    : pending.isNotEmpty
                        ? 'Today: ${pending.take(3).map((t) => '${t['topicName']} (${t['minutes']} min)').join(', ')}'
                        : 'No study tasks left for today.'),
                if (weak.isNotEmpty)
                  AttendanceNote(
                      'Weak topics: ${weak.take(3).map((t) => t['topicName']).join(', ')}'
                      '${weak.length > 3 ? ' and ${weak.length - 3} more' : ''}'),
                _tags([
                  if (pending.isNotEmpty)
                    AttendanceBadge(
                        status: 'Late',
                        label: '${pending.length} pending today'),
                  if (missed.isNotEmpty)
                    AttendanceBadge(
                        status: 'Absent', label: '${missed.length} missed'),
                  if (advice.isNotEmpty)
                    const AttendanceBadge(
                        status: 'Scheduled', label: 'Advice from tutor'),
                ]),
              ],
            ),
          );
        },
      );
}
