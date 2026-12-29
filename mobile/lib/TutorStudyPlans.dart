import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/StudyPlan.dart';
import 'package:house_of_tutor/services/academic_service.dart';

// ====================================================================
// STUDY PLANS  (tutor, /api/study-plan/tutor/...)
// ====================================================================

class TutorStudyPlans extends StatefulWidget {
  const TutorStudyPlans({super.key});

  @override
  State<TutorStudyPlans> createState() => _TutorStudyPlansState();
}

class _TutorStudyPlansState extends State<TutorStudyPlans> {
  final _page = GlobalKey<AttendancePageState<List<Map<String, dynamic>>>>();

  Future<void> _open(Map<String, dynamic> student) async {
    await openAttendancePage(
      context,
      TutorStudyPlanDetail(
          studentId: student['studentId'] as int,
          name: '${student['name']}'),
    );
    _page.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) =>
      AttendancePage<List<Map<String, dynamic>>>(
        key: _page,
        title: 'Study Plans',
        load: () async => rows(
            await AcademicService.get('/api/study-plan/tutor/students')),
        builder: (context, students) => [
          if (students.isEmpty) const AttendanceEmpty('No enrolled students.'),
          for (final s in students)
            AttendanceCard(onTap: () => _open(s), children: [
              AttendanceTitle('${s['name']}'),
              AttendanceNote(s['hasPlan'] == true
                  ? 'This week: ${s['weekCompleted']} of ${s['weekPlanned']} study tasks done · ${s['missedTasks']} missed'
                  : 'No study plan yet'),
              if ((s['weakTopics'] as num? ?? 0) > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AttendanceBadge(
                        status: 'Absent',
                        label: '${s['weakTopics']} weak topic(s)'),
                  ),
                ),
            ]),
        ],
      );
}

const _kinds = [
  AttendanceOption('Practice', 'Practise a topic'),
  AttendanceOption('Revision', 'Revise a topic'),
  AttendanceOption('PlanChange', 'Change the study plan'),
  AttendanceOption('Feedback', 'Feedback on progress'),
];

const _answers = {
  'Pending': 'Waiting for the student',
  'Accepted': 'Accepted',
  'Dismissed': 'Dismissed',
};

class TutorStudyPlanDetail extends StatefulWidget {
  const TutorStudyPlanDetail({super.key, required this.studentId, this.name});

  final int studentId;
  final String? name;

  @override
  State<TutorStudyPlanDetail> createState() => _TutorStudyPlanDetailState();
}

class _TutorStudyPlanDetailState extends State<TutorStudyPlanDetail> {
  final _page = GlobalKey<AttendancePageState<Map<String, dynamic>>>();
  String _tab = 'Topics';

  @override
  Widget build(BuildContext context) {
    final name = widget.name ?? '';
    return AttendancePage<Map<String, dynamic>>(
      key: _page,
      title: name.isEmpty ? 'Study Plan' : name,
      load: () =>
          getObject('/api/study-plan/tutor/students/${widget.studentId}'),
      builder: (context, data) => [
        AttendanceTabs(
          options: const ['Topics', 'Plan', 'Progress', 'Advice'],
          value: _tab,
          onChanged: (value) => setState(() => _tab = value),
        ),
        if (_tab == 'Topics') ..._topics(data),
        if (_tab == 'Plan') ..._plan(data),
        if (_tab == 'Progress') StudyProgressView(data['progress'] as Map),
        if (_tab == 'Advice') ..._advice(data),
      ],
    );
  }

  List<Widget> _topics(Map<String, dynamic> data) {
    final weak = rows(data['weakTopics']);
    final all = rows(data['topics']);
    return [
      const AttendanceSection('Weak topics'),
      if (weak.isEmpty)
        const AttendanceEmpty('No weak topics in published results.'),
      for (final t in weak) StudyTopicCard(t),
      const AttendanceSection('All topics'),
      if (all.isEmpty)
        const AttendanceEmpty('These subjects have no topics yet.'),
      for (final t in all) StudyTopicCard(t),
    ];
  }

  List<Widget> _plan(Map<String, dynamic> data) {
    final missed = rows(data['missed']);
    final week = rows(data['week']);
    return [
      if (data['configured'] != true)
        const AttendanceEmpty('The student has not chosen a study time yet.'),
      if (missed.isNotEmpty) const AttendanceSection('Missed tasks'),
      for (final t in missed) StudyTaskCard(t, showDate: true),
      const AttendanceSection('Next 7 days'),
      if (week.isEmpty) const AttendanceEmpty('No study tasks planned.'),
      for (final t in week) StudyTaskCard(t, showDate: true),
    ];
  }

  List<Widget> _advice(Map<String, dynamic> data) {
    final sent = rows(data['recommendations']);
    return [
      _AdviceForm(
        key: const ValueKey('advice-form'),
        data: data,
        onSent: () async => _page.currentState?.reload(),
      ),
      const AttendanceSection('Sent advice'),
      if (sent.isEmpty) const AttendanceEmpty('Nothing sent yet.'),
      for (final r in sent)
        AttendanceCard(children: [
          StudyAdviceText(r),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: AttendanceBadge(
              status: r['status'] == 'Accepted'
                  ? 'Present'
                  : r['status'] == 'Dismissed'
                      ? 'Absent'
                      : 'Late',
              label: _answers[r['status']] ?? '${r['status']}',
            ),
          ),
        ]),
    ];
  }
}

class _AdviceForm extends StatefulWidget {
  const _AdviceForm({super.key, required this.data, required this.onSent});

  final Map<String, dynamic> data;
  final Future<void> Function() onSent;

  @override
  State<_AdviceForm> createState() => _AdviceFormState();
}

class _AdviceFormState extends State<_AdviceForm>
    with AutomaticKeepAliveClientMixin {
  final _message = TextEditingController();
  String _kind = 'Practice';
  int? _courseId;
  int? _topicId;
  bool _busy = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final courses = rows(widget.data['courses']);
    if (courses.isNotEmpty) _courseId = courses.first['courseId'] as int;
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  bool get _needsTopic => _kind == 'Practice' || _kind == 'Revision';

  Future<void> _send() async {
    setState(() => _busy = true);
    final ok = await runFeatureAction(
      context,
      () => AcademicService.post(
          '/api/study-plan/tutor/students/${widget.data['studentId']}/recommendations',
          {
            'kind': _kind,
            'courseId': _courseId,
            'topicId': _needsTopic ? _topicId : null,
            'message': _message.text,
          }),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) {
        _topicId = null;
        _message.clear();
      }
    });
    if (ok) await widget.onSent();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final courses = rows(widget.data['courses']);
    if (courses.isEmpty) {
      return const AttendanceEmpty(
          'This student has no active subject with you.');
    }
    final canSend =
        _needsTopic ? _topicId != null : _message.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AttendanceDropdown<String>(
          label: 'Type of advice',
          placeholder: '',
          selected: [_kind],
          onChanged: (v) => setState(() => _kind = v.first),
          options: _kinds,
        ),
        AttendanceDropdown<int>(
          label: 'Subject',
          placeholder: '',
          selected: [?_courseId],
          onChanged: (v) => setState(() {
            _courseId = v.first;
            _topicId = null;
          }),
          options: [
            for (final c in courses)
              AttendanceOption(c['courseId'] as int, '${c['courseTitle']}'),
          ],
        ),
        if (_needsTopic)
          AttendanceDropdown<int>(
            label: 'Topic',
            placeholder: 'Select a topic',
            selected: [?_topicId],
            onChanged: (v) => setState(() => _topicId = v.first),
            options: [
              for (final t in rows(widget.data['topics']))
                if (t['courseId'] == _courseId)
                  AttendanceOption(t['topicId'] as int, '${t['topicName']}',
                      note: t['category'] as String?),
            ],
          ),
        TextField(
          controller: _message,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          onChanged: (_) => setState(() {}),
          decoration: attendanceInput(
              _needsTopic ? 'Message (optional)' : 'Message'),
        ),
        AttendanceButton(
          title: 'Send to student',
          busy: _busy,
          onPressed: canSend ? _send : null,
        ),
      ],
    );
  }
}
