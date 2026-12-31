import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart'
    show AcademicMetrics, PercentBars, confirmAcademic;
import 'package:house_of_tutor/FeatureWidgets.dart'
    show FeatureDateField, getObject, runFeatureAction, showNotice;
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

// ====================================================================
// LEARNING GOALS (student): weekly and monthly targets, and badges
// ====================================================================

const String _api = '/api/learning-goals';

const List<AttendanceOption<String>> _activities = [
  AttendanceOption('Classes', 'Classes attended',
      note: 'Counted from your accepted attendance'),
  AttendanceOption('StudyHours', 'Study hours',
      note: 'Attended classes and completed study tasks'),
  AttendanceOption('StudyTasks', 'Self-study tasks',
      note: 'Completed in your Smart Study Plan'),
  AttendanceOption('Topics', 'Course topics',
      note: 'Covered in classes you attended'),
  AttendanceOption('Assignments', 'Assignments', note: 'Submitted assignments'),
  AttendanceOption('Other', 'Other (e.g. a course milestone)',
      note: 'You update the progress yourself'),
];

const List<AttendanceOption<String>> _periods = [
  AttendanceOption('Weekly', 'Weekly', note: 'Up to 7 days'),
  AttendanceOption('Monthly', 'Monthly', note: 'Up to 31 days'),
];

AttendanceOption<String>? _activity(dynamic value) =>
    _activities.where((a) => a.value == value).firstOrNull;

/// Weekly: seven days. Monthly: to the end of the start month.
String goalEnd(String period, String start) {
  final day = DateTime.parse(start);
  return toApiDate(period == 'Weekly'
      ? DateTime(day.year, day.month, day.day + 6)
      : DateTime(day.year, day.month + 1, 0));
}

int _whole(dynamic value) => value is num ? value.toInt() : 0;

/// Colours the shared badge already knows.
String _tone(dynamic status) => switch (status) {
      'Completed' => 'Present',
      'Overdue' => 'Absent',
      'Pending' => 'Late',
      _ => 'Scheduled',
    };

IconData _badgeIcon(dynamic name) => switch (name) {
      'emoji-events' => Icons.emoji_events,
      'date-range' => Icons.date_range,
      'event' => Icons.event,
      'star' => Icons.star,
      'explore' => Icons.explore,
      'school' => Icons.school,
      _ => Icons.flag,
    };

Widget _chips(List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 6, runSpacing: 6, children: children),
    );

class _GoalCard extends StatelessWidget {
  const _GoalCard(this.goal, {this.onTap});

  final Map<String, dynamic> goal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final percentage = goal['percentage'] as num? ?? 0;
    return AttendanceCard(onTap: onTap, children: [
      AttendanceTitle('${goal['title']}'),
      AttendanceNote('${goal['courseTitle']}'),
      _chips([
        AttendanceBadge(status: 'Scheduled', label: '${goal['period']}'),
        AttendanceBadge(
            status: _tone(goal['status']), label: '${goal['status']}'),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: Text(
              '${goal['completed']} of ${goal['target']} ${goal['unit']}',
              style: const TextStyle(color: refText)),
        ),
        Text('$percentage%',
            style: const TextStyle(
                fontWeight: FontWeight.w700, color: refText)),
      ]),
      const SizedBox(height: 4),
      LinearProgressIndicator(
        value: (percentage / 100).clamp(0.0, 1.0).toDouble(),
        minHeight: 9,
        borderRadius: BorderRadius.circular(5),
        color: switch (goal['status']) {
          'Overdue' => refDanger,
          'Completed' => refSuccess,
          _ => refPrimary,
        },
        backgroundColor: refBorder,
      ),
      const SizedBox(height: 6),
      AttendanceNote('Remaining: ${goal['remaining']} ${goal['unit']} · '
          'Deadline: ${niceDate('${goal['endDate']}')}'),
    ]);
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard(this.badge);

  final Map<String, dynamic> badge;

  @override
  Widget build(BuildContext context) {
    final earned = badge['earned'] == true;
    return AttendanceCard(children: [
      Row(children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: earned ? refPrimary : refBorder,
          child: Icon(_badgeIcon(badge['icon']),
              size: 26, color: earned ? Colors.white : refMuted),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AttendanceTitle('${badge['name']}'),
              AttendanceNote('${badge['description']}'),
              AttendanceNote(earned
                  ? 'Earned on ${niceDate('${badge['earnedOn']}')}'
                  : 'Progress: ${badge['current']} of ${badge['target']}'),
            ],
          ),
        ),
      ]),
    ]);
  }
}

// ====================================================================
// LIST
// ====================================================================

class LearningGoals extends StatefulWidget {
  const LearningGoals({super.key});

  @override
  State<LearningGoals> createState() => _LearningGoalsState();
}

class _LearningGoalsState extends State<LearningGoals> {
  String _tab = 'Goals';

  List<Widget> _cards(Iterable<Map<String, dynamic>> goals) => [
        for (final goal in goals)
          _GoalCard(goal,
              onTap: () => openAttendancePage(
                  context, GoalDetail(goalId: _whole(goal['goalId'])))),
      ];

  List<Widget> _goals(Map<String, dynamic> data) {
    final summary = asMap(data['summary']);
    final goals = maps(data['goals']);
    return [
      AcademicMetrics({
        'Total goals': '${summary['total']}',
        'Completed': '${summary['completed']}',
        'In progress': '${summary['inProgress']}',
        'Overdue': '${summary['overdue']}',
        'Pending': '${summary['pending']}',
        'Badges earned': '${data['badgesEarned']}',
      }),
      AttendanceButton(
          title: 'Create a new goal',
          onPressed: () => openAttendancePage(context, const GoalForm())),
      const SizedBox(height: 12),
      if (goals.isEmpty)
        const AttendanceEmpty('You have no learning goals yet.'),
      ..._cards(goals),
    ];
  }

  List<Widget> _period(Map<String, dynamic> data, String period) {
    final name = period.toLowerCase();
    final totals = asMap(data[name]);
    final current = maps(data['goals'])
        .where((g) => g['period'] == period && g['isCurrent'] == true)
        .toList();
    return [
      AttendanceSection('Current $name targets'),
      if (current.isEmpty)
        AttendanceEmpty('No $name target is running now.')
      else ...[
        PercentBars([
          (
            '${totals['completed']} of ${totals['current']} goals complete '
                '(average progress)',
            totals['percentage'] as num?
          ),
        ]),
        ..._cards(current),
      ],
      AttendanceButton(
          title: 'Create a new goal',
          outlined: true,
          onPressed: () =>
              openAttendancePage(context, GoalForm(period: period))),
    ];
  }

  List<Widget> _badges(Map<String, dynamic> data) {
    final badges = maps(data['badges']);
    final earned = badges.where((b) => b['earned'] == true).toList();
    final left = badges.where((b) => b['earned'] != true).toList();
    return [
      AttendanceSection('Earned (${data['badgesEarned']})'),
      if (earned.isEmpty) const AttendanceEmpty('No badges earned yet.'),
      for (final badge in earned) _BadgeCard(badge),
      const AttendanceSection('Still to earn'),
      if (left.isEmpty) const AttendanceEmpty('You have earned every badge.'),
      for (final badge in left) _BadgeCard(badge),
    ];
  }

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: 'My Learning Goals',
        load: () => getObject(_api),
        builder: (context, data, reload, loading) => [
          AttendanceTabs(
            options: const ['Goals', 'Weekly', 'Monthly', 'Badges'],
            value: _tab,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
          ...switch (_tab) {
            'Badges' => _badges(data),
            'Goals' => _goals(data),
            _ => _period(data, _tab),
          },
        ],
      );
}

// ====================================================================
// DETAIL (also opened from goal reminders)
// ====================================================================

class GoalDetail extends StatefulWidget {
  const GoalDetail({super.key, required this.goalId});

  final int goalId;

  @override
  State<GoalDetail> createState() => _GoalDetailState();
}

class _GoalDetailState extends State<GoalDetail> {
  bool _busy = false;

  Future<void> _delete() async {
    final yes = await confirmAcademic(context, 'Delete goal',
        'Delete this goal? Badges you earned are kept.');
    if (!yes || !mounted) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final ok = await runFeatureAction(
        context, () => AcademicService.delete('$_api/${widget.goalId}'));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) navigator.pop();
  }

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: 'Goal Details',
        load: () => getObject('$_api/${widget.goalId}'),
        builder: (context, goal, reload, loading) {
          final activity = _activity(goal['activity']);
          final days = _whole(goal['daysLeft']);
          final description = '${goal['description'] ?? ''}';
          return [
            _GoalCard(goal),
            AttendanceCard(children: [
              if (description.isNotEmpty) AttendanceNote(description),
              AttendanceNote(activity == null
                  ? 'Measures: ${goal['activity']}.'
                  : 'Measures: ${activity.label}. ${activity.note}.'),
              AttendanceNote('From ${niceDate('${goal['startDate']}')} '
                  'to ${niceDate('${goal['endDate']}')}'),
              AttendanceNote(days < 0
                  ? 'The deadline has passed.'
                  : days == 0
                      ? 'Ends today.'
                      : '$days day(s) left.'),
            ]),
            if (goal['canUpdate'] == true)
              _ManualProgress(goal: goal, onSaved: reload),
            AttendanceButton(
                title: 'Edit goal',
                outlined: true,
                onPressed: _busy
                    ? null
                    : () => openAttendancePage(
                        context, GoalForm(goalId: widget.goalId))),
            AttendanceButton(
                title: 'Delete goal',
                danger: true,
                outlined: true,
                busy: _busy,
                onPressed: _delete),
          ];
        },
      );
}

class _ManualProgress extends StatefulWidget {
  const _ManualProgress({required this.goal, required this.onSaved});

  final Map<String, dynamic> goal;
  final Future<void> Function() onSaved;

  @override
  State<_ManualProgress> createState() => _ManualProgressState();
}

class _ManualProgressState extends State<_ManualProgress> {
  late final _value =
      TextEditingController(text: '${_whole(widget.goal['completed'])}');
  bool _busy = false;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = int.tryParse(_value.text.trim());
    if (value == null || value < 0) {
      return showNotice(context, 'Progress', 'Enter the amount completed.');
    }
    setState(() => _busy = true);
    final ok = await runFeatureAction(
        context,
        () => AcademicService.put(
            '$_api/${widget.goal['goalId']}/progress', {'value': value}));
    if (ok) await widget.onSaved();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => AttendanceCard(children: [
        const AttendanceTitle('Update your progress'),
        RefInput(
          label: 'Completed out of ${widget.goal['target']}',
          controller: _value,
          maxLength: 5,
          keyboardType: TextInputType.number,
        ),
        AttendanceButton(
            title: 'Save progress', busy: _busy, onPressed: _save),
      ]);
}

// ====================================================================
// CREATE AND EDIT (the API checks every value again)
// ====================================================================

class GoalForm extends StatelessWidget {
  const GoalForm({super.key, this.goalId, this.period});

  final int? goalId;
  final String? period;

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: goalId == null ? 'New Goal' : 'Edit Goal',
        load: () async => {
          'courses': maps(await AcademicService.get('$_api/courses')),
          if (goalId != null) 'goal': await getObject('$_api/$goalId'),
        },
        builder: (context, data, reload, loading) => [
          _GoalFields(
            courses: maps(data['courses']),
            goal: data['goal'] as Map<String, dynamic>?,
            period: period ?? 'Weekly',
          ),
        ],
      );
}

class _GoalFields extends StatefulWidget {
  const _GoalFields(
      {required this.courses, required this.goal, required this.period});

  final List<Map<String, dynamic>> courses;
  final Map<String, dynamic>? goal;
  final String period;

  @override
  State<_GoalFields> createState() => _GoalFieldsState();
}

class _GoalFieldsState extends State<_GoalFields> {
  // Kept from the first load, so a refresh never replaces typed values.
  late final Map<String, dynamic>? _goal = widget.goal;
  late final _title = TextEditingController(text: '${_goal?['title'] ?? ''}');
  late final _description =
      TextEditingController(text: '${_goal?['description'] ?? ''}');
  late final _target = TextEditingController(
      text: _goal == null ? '' : '${_whole(_goal['target'])}');
  late int? _courseId = _goal != null
      ? _whole(_goal['courseId'])
      : widget.courses.length == 1
          ? _whole(widget.courses.first['courseId'])
          : null;
  late String _period = '${_goal?['period'] ?? widget.period}';
  late String _measure = '${_goal?['activity'] ?? 'Classes'}';
  late String _start = '${_goal?['startDate'] ?? toApiDate(DateTime.now())}';
  late String _end = '${_goal?['endDate'] ?? goalEnd(_period, _start)}';
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _target.dispose();
    super.dispose();
  }

  void _setRange(String period, String start) => setState(() {
        _period = period;
        _start = start;
        _end = goalEnd(period, start);
      });

  Future<void> _save() async {
    final target = int.tryParse(_target.text.trim()) ?? 0;
    final problem = _title.text.trim().isEmpty
        ? 'Enter a goal title.'
        : _courseId == null
            ? 'Choose a subject.'
            : target < 1
                ? 'The target must be a whole number above 0.'
                : _end.compareTo(_start) < 0
                    ? 'The end date cannot be before the start date.'
                    : null;
    if (problem != null) return showNotice(context, 'Learning goal', problem);

    final body = {
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'courseId': _courseId,
      'period': _period,
      'activity': _measure,
      'targetValue': target,
      'startDate': _start,
      'endDate': _end,
    };
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final ok = await runFeatureAction(
        context,
        () => _goal == null
            ? AcademicService.post(_api, body)
            : AcademicService.put('$_api/${_goal['goalId']}', body));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final options = [
      for (final course in widget.courses)
        AttendanceOption<int>(
            _whole(course['courseId']), '${course['courseTitle']}'),
    ];
    // The subject of a saved goal stays available after the student leaves it.
    final goal = _goal;
    if (goal != null &&
        !options.any((o) => o.value == _whole(goal['courseId']))) {
      options.add(AttendanceOption(
          _whole(goal['courseId']), '${goal['courseTitle']}'));
    }
    if (options.isEmpty) {
      return const AttendanceEmpty(
          'You need an enrolled subject before you can set a goal.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RefInput(
          label: 'Goal title',
          controller: _title,
          maxLength: 150,
          placeholder: 'For example: Finish 3 topics',
        ),
        RefInput(
          label: 'Description (optional)',
          controller: _description,
          maxLength: 1000,
          multiline: true,
          placeholder: 'What do you want to achieve?',
        ),
        AttendanceDropdown<int>(
          label: 'Subject',
          placeholder: 'Choose a subject',
          options: options,
          selected: [if (_courseId != null) _courseId!],
          onChanged: (v) => setState(() => _courseId = v.firstOrNull),
        ),
        AttendanceDropdown<String>(
          label: 'Target type',
          placeholder: '',
          options: _periods,
          selected: [_period],
          onChanged: (v) => _setRange(v.first, _start),
        ),
        AttendanceDropdown<String>(
          label: 'What to measure',
          placeholder: '',
          options: _activities,
          selected: [_measure],
          onChanged: (v) => setState(() => _measure = v.first),
        ),
        AttendanceNote(_activity(_measure)?.note ?? ''),
        const SizedBox(height: 8),
        RefInput(
          label: _measure == 'StudyHours' ? 'Target (hours)' : 'Target',
          controller: _target,
          maxLength: 4,
          keyboardType: TextInputType.number,
          placeholder: 'For example: 5',
        ),
        FeatureDateField(
          label: 'Start date',
          value: _start,
          onChanged: (v) => _setRange(_period, v),
        ),
        FeatureDateField(
          label: 'End date (deadline)',
          value: _end,
          onChanged: (v) => setState(() => _end = v),
        ),
        AttendanceButton(
          title: goal == null ? 'Create goal' : 'Save changes',
          busy: _busy,
          onPressed: _save,
        ),
      ],
    );
  }
}

// ====================================================================
// HOME CARD (shows nothing when it cannot be loaded)
// ====================================================================

String _line(String name, Map<String, dynamic> period) =>
    _whole(period['current']) == 0
        ? '$name: no target running'
        : '$name: ${period['completed']} of ${period['current']} goals '
            'complete, ${period['percentage']}% average';

class GoalsCard extends StatelessWidget {
  const GoalsCard({super.key});

  @override
  Widget build(BuildContext context) => RefLoad<Map<String, dynamic>>(
        load: () => getObject(_api),
        builder: (context, data, error, loading, reload) {
          if (data == null) return const SizedBox.shrink();
          final summary = asMap(data['summary']);
          final badges = maps(data['badges']);
          final recent = badges.where((b) => b['earned'] == true).toList()
            ..sort((a, b) => '${b['earnedOn']}'.compareTo('${a['earnedOn']}'));
          final current = maps(data['goals']).where(
              (g) => g['isCurrent'] == true && g['status'] != 'Completed');
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: AttendanceCard(
              onTap: () => openAttendancePage(context, const LearningGoals()),
              children: [
                const AttendanceTitle('My Learning Goals'),
                if (_whole(summary['total']) == 0)
                  const AttendanceNote(
                      'Tap to set your first weekly or monthly goal.')
                else ...[
                  AttendanceNote('${summary['total']} total · '
                      '${summary['completed']} completed · '
                      '${summary['inProgress']} in progress · '
                      '${summary['overdue']} overdue'),
                  AttendanceNote(_line('This week', asMap(data['weekly']))),
                  AttendanceNote(_line('This month', asMap(data['monthly']))),
                  for (final g in current.take(3))
                    AttendanceNote('${g['title']}: ${g['completed']} of '
                        '${g['target']} ${g['unit']}, ${g['remaining']} left '
                        '(${g['percentage']}%)'),
                ],
                AttendanceNote('Achievements: ${data['badgesEarned']} of '
                    '${badges.length} badges earned'),
                if (recent.isNotEmpty)
                  _chips([
                    for (final badge in recent.take(3))
                      AttendanceBadge(
                          status: 'Present', label: '${badge['name']}'),
                  ]),
              ],
            ),
          );
        },
      );
}
