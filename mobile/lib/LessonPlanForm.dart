// Tutor: create or edit the lesson plan of a scheduled class.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/LessonWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

const int _maxObjectives = 30;

class LessonPlanForm extends StatelessWidget {
  const LessonPlanForm(
      {super.key, required this.requestId, this.studyGroupId});

  final int requestId;
  final int? studyGroupId;

  @override
  Widget build(BuildContext context) => AttendancePage<Map>(
        title: 'Lesson Plan',
        load: () async => await AcademicService.get(
            '/api/lesson-plans/tutor/classes/$requestId'
            '${studyGroupId == null ? '' : '?studyGroupId=$studyGroupId'}') as Map,
        builder: (context, data) => [_Form(data)],
      );
}

class _Objective {
  _Objective({this.objectiveId, String text = ''})
      : text = TextEditingController(text: text);

  final int? objectiveId;
  final TextEditingController text;
}

class _Form extends StatefulWidget {
  const _Form(this.data);

  final Map data;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late final Map? _lesson = widget.data['lesson'] as Map?;
  late int? _topicId = (_lesson?['topicId'] as num?)?.toInt();
  late final _title =
      TextEditingController(text: '${_lesson?['title'] ?? ''}');
  late final _description =
      TextEditingController(text: '${_lesson?['description'] ?? ''}');
  late final _minutes = TextEditingController(
      text:
          '${_lesson?['plannedMinutes'] ?? widget.data['classMinutes'] ?? ''}');
  final List<_Objective> _objectives = [];
  final List<TextEditingController> _removed = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final own = rows(_lesson?['objectives'])
        .where((o) => o['carriedForward'] != true)
        .toList();
    if (own.isNotEmpty ||
        _lesson != null ||
        rows(widget.data['carried']).isNotEmpty) {
      _objectives.addAll([
        for (final o in own)
          _Objective(
              objectiveId: (o['objectiveId'] as num?)?.toInt(),
              text: '${o['text'] ?? ''}'),
      ]);
    } else {
      _objectives.add(_Objective());
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _minutes.dispose();
    for (final objective in _objectives) {
      objective.text.dispose();
    }
    for (final controller in _removed) {
      controller.dispose();
    }
    super.dispose();
  }

  // Objectives of earlier lessons are added by the server and cannot be
  // changed here.
  List<Map> get _carried => _lesson != null
      ? rows(_lesson['objectives'])
          .where((o) => o['carriedForward'] == true)
          .toList()
      : [for (final c in rows(widget.data['carried'])) c['objective'] as Map];

  List<Map<String, Object>> get _written => [
        for (final o in _objectives)
          if (o.text.text.trim().isNotEmpty)
            {
              if (o.objectiveId != null) 'objectiveId': o.objectiveId!,
              'text': o.text.text.trim(),
            },
      ];

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final body = {
      'requestId': widget.data['requestId'],
      'studyGroupId': widget.data['studyGroupId'],
      'topicId': _topicId,
      'title': _title.text,
      'description': _description.text,
      'plannedMinutes': int.tryParse(_minutes.text) ?? 0,
      'objectives': _written,
    };
    final ok = await academicAction(
      context,
      () => _lesson != null
          ? AcademicService.put(
              '/api/lesson-plans/tutor/${_lesson['lessonId']}', body)
          : AcademicService.post('/api/lesson-plans/tutor', body),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  Widget _field(
    TextEditingController controller,
    String label,
    int maxLength, {
    int maxLines = 1,
    bool digits = false,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          maxLength: maxLength,
          minLines: 1,
          maxLines: maxLines,
          keyboardType: digits ? TextInputType.number : null,
          inputFormatters:
              digits ? [FilteringTextInputFormatter.digitsOnly] : null,
          onChanged: (_) => setState(() {}),
          decoration: attendanceInput(label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final lesson = _lesson;

    if (lesson != null
        ? lesson['canEdit'] != true
        : data['canPlan'] != true) {
      return const AttendanceEmpty(
          'The class has already started, so its plan can no longer be changed.');
    }

    final topics = rows(data['topics']);
    final carried = _carried;
    final ready = _topicId != null &&
        _title.text.trim().isNotEmpty &&
        (int.tryParse(_minutes.text) ?? 0) > 0 &&
        _written.length + carried.length > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AttendanceCard(children: [
          AttendanceTitle('${data['courseTitle'] ?? ''}'),
          AttendanceNote(lessonWho(data)),
          AttendanceNote(lessonWhen(data)),
        ]),
        AttendanceCard(children: [
          const SizedBox(height: 4),
          if (topics.isNotEmpty)
            AttendanceDropdown<int>(
              label: 'Topic',
              placeholder: 'Select a topic',
              selected: [if (_topicId != null) _topicId!],
              options: [
                for (final t in topics)
                  AttendanceOption(
                      (t['topicId'] as num).toInt(), '${t['topicName']}'),
              ],
              onChanged: (value) =>
                  setState(() => _topicId = value.firstOrNull),
            )
          else
            const AttendanceNote(
                'This subject has no topics yet. Ask the Admin to add them.'),
          const SizedBox(height: 4),
          _field(_title, 'Lesson title', 200),
          _field(_minutes, 'Planned duration (minutes)', 3, digits: true),
          _field(_description, 'Description or instructions (optional)', 1000,
              maxLines: 5),
        ]),
        if (carried.isNotEmpty)
          AttendanceCard(children: [
            const AttendanceTitle('From earlier lessons'),
            const AttendanceNote(
                'These unfinished objectives are part of this lesson.'),
            for (final o in carried) ObjectiveRow(o, carried: true),
          ]),
        const AttendanceSection('Learning objectives'),
        AttendanceCard(children: [
          const SizedBox(height: 4),
          for (var i = 0; i < _objectives.length; i++)
            Row(
              key: ObjectKey(_objectives[i]),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: _field(
                        _objectives[i].text, 'Objective ${i + 1}', 300,
                        maxLines: 3)),
                IconButton(
                  tooltip: 'Remove objective ${i + 1}',
                  onPressed: () => setState(
                      () => _removed.add(_objectives.removeAt(i).text)),
                  icon: const Icon(Icons.delete_outline,
                      color: attendanceDanger),
                ),
              ],
            ),
          AttendanceButton(
            title: 'Add objective',
            outlined: true,
            onPressed: _objectives.length >= _maxObjectives
                ? null
                : () => setState(() => _objectives.add(_Objective())),
          ),
        ]),
        AttendanceButton(
          title: lesson != null ? 'Save changes' : 'Save lesson plan',
          busy: _busy,
          onPressed: ready ? _save : null,
        ),
      ],
    );
  }
}
