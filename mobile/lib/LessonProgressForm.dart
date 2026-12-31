// Tutor: what was covered in a finished class.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/LessonWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

const _statuses = ['Completed', 'Partially Completed', 'Pending'];

class LessonProgressForm extends StatelessWidget {
  const LessonProgressForm({super.key, required this.lessonId});

  final int lessonId;

  @override
  Widget build(BuildContext context) => AttendancePage<Map>(
        title: 'Lesson Progress',
        load: () async =>
            await AcademicService.get('/api/lesson-plans/$lessonId') as Map,
        builder: (context, data) => [_Form(data['lesson'] as Map)],
      );
}

class _Form extends StatefulWidget {
  const _Form(this.lesson);

  final Map lesson;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late final List<Map<String, dynamic>> _objectives =
      rows(widget.lesson['objectives']);
  late final Map<int, String?> _status = {
    for (final o in _objectives)
      (o['objectiveId'] as num).toInt():
          widget.lesson['progressUpdatedAt'] != null
              ? o['status']?.toString()
              : null,
  };
  late final _minutes = TextEditingController(
      text:
          '${widget.lesson['actualMinutes'] ?? widget.lesson['plannedMinutes'] ?? ''}');
  late final _remarks =
      TextEditingController(text: '${widget.lesson['remarks'] ?? ''}');
  late bool _covered = widget.lesson['fullyCovered'] == true;
  bool _busy = false;

  @override
  void dispose() {
    _minutes.dispose();
    _remarks.dispose();
    super.dispose();
  }

  bool get _allDone => _status.values.every((s) => s == 'Completed');

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await academicAction(
      context,
      () => AcademicService.put(
          '/api/lesson-plans/tutor/${widget.lesson['lessonId']}/progress', {
        'actualMinutes': int.tryParse(_minutes.text) ?? 0,
        'fullyCovered': _covered && _allDone,
        'remarks': _remarks.text,
        'objectives': [
          for (final entry in _status.entries)
            {'objectiveId': entry.key, 'status': entry.value},
        ],
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final lesson = widget.lesson;

    if (lesson['canSaveProgress'] != true) {
      return const AttendanceEmpty(
          'Progress can be saved when the class has ended.');
    }

    final allDone = _allDone;
    final allChosen = _status.values.every((s) => s != null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AttendanceCard(children: [
          AttendanceTitle('${lesson['title'] ?? ''}'),
          AttendanceNote('${lessonWho(lesson)} · ${lesson['topicName']}'),
          AttendanceNote(lessonWhen(lesson)),
        ]),
        const AttendanceSection('Learning objectives'),
        for (final o in _objectives)
          AttendanceCard(children: [
            AttendanceTitle('${o['text'] ?? ''}'),
            if (o['carriedForward'] == true)
              AttendanceNote(
                  'Carried forward from ${lessonDate(o['originalDate'])}'),
            for (final status in _statuses)
              AttendanceCheckRow(
                label: status,
                multiple: false,
                checked:
                    _status[(o['objectiveId'] as num).toInt()] == status,
                onTap: () => setState(() =>
                    _status[(o['objectiveId'] as num).toInt()] = status),
              ),
          ]),
        AttendanceCard(children: [
          const SizedBox(height: 4),
          TextField(
            controller: _minutes,
            maxLength: 3,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: attendanceInput('Actual class duration (minutes)'),
          ),
          Opacity(
            opacity: allDone ? 1 : 0.5,
            child: IgnorePointer(
              ignoring: !allDone,
              child: AttendanceCheckRow(
                label: 'The planned lesson was fully covered',
                checked: _covered && allDone,
                note: allDone
                    ? null
                    : 'Possible when every objective is completed.',
                onTap: () => setState(() => _covered = !_covered),
              ),
            ),
          ),
          TextField(
            controller: _remarks,
            maxLength: 1000,
            minLines: 1,
            maxLines: 5,
            decoration: attendanceInput('Remarks (optional)'),
          ),
          AttendanceNote(
              'Visible to the student${lesson['groupName'] != null ? 's of this group' : ''}.'),
        ]),
        if (!allDone && allChosen)
          const AttendanceNote(
              'Unfinished objectives will continue in the next class.'),
        AttendanceButton(
          title: 'Save progress',
          busy: _busy,
          onPressed: allChosen && _minutes.text.isNotEmpty ? _save : null,
        ),
      ],
    );
  }
}
