import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

/// Create a draft, or edit one when [existing] is given. A published assignment
/// only offers the details that can still change.
class TutorAssessmentForm extends StatefulWidget {
  const TutorAssessmentForm({super.key, this.existing, this.initialType = 'Quiz'});

  final Map<String, dynamic>? existing;
  final String initialType;

  @override
  State<TutorAssessmentForm> createState() => _TutorAssessmentFormState();
}

class _TutorAssessmentFormState extends State<TutorAssessmentForm> {
  late final _title = TextEditingController(text: '${widget.existing?['title'] ?? ''}');
  late final _description =
      TextEditingController(text: '${widget.existing?['description'] ?? ''}');
  late final _instructions =
      TextEditingController(text: '${widget.existing?['instructions'] ?? ''}');
  late final _total = TextEditingController(
      text: widget.existing == null ? '' : num2(widget.existing!['totalMarks']));
  late final _passing = TextEditingController(
      text: widget.existing == null ? '' : num2(widget.existing!['passingMarks']));

  late String _type = '${widget.existing?['assessmentType'] ?? widget.initialType}';
  late int? _courseId = widget.existing?['courseId'] as int?;
  late int? _groupId = widget.existing?['studyGroupId'] as int?;
  late List<int> _topics =
      List<int>.from(widget.existing?['topicIds'] as List? ?? const []);
  late DateTime? _date =
      DateTime.tryParse('${widget.existing?['assessmentDate'] ?? ''}');
  late DateTime? _deadline =
      DateTime.tryParse('${widget.existing?['submissionDeadline'] ?? ''}');
  bool _busy = false;
  PlatformFile? _file;

  bool get _published =>
      widget.existing != null && widget.existing!['status'] != 'Draft';

  Future<void> _pickFile() async {
    final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: assessmentFileTypes);
    final file = picked?.files.single;
    if (file == null || !mounted) return;
    if (file.size > 10 * 1024 * 1024) {
      showAttendanceMessage(context, 'Choose a file of 10 MB or less.', error: true);
      return;
    }
    setState(() => _file = file);
  }

  @override
  void dispose() {
    for (final c in [_title, _description, _instructions, _total, _passing]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _problem() {
    final total = num.tryParse(_total.text.trim());
    final passing = num.tryParse(_passing.text.trim());
    if (_courseId == null) return 'Choose a subject.';
    if (_title.text.trim().isEmpty) return 'Enter a title.';
    if (total == null || total <= 0) return 'Enter total marks above zero.';
    if (passing == null || passing < 0) return 'Enter passing marks.';
    if (passing > total) return 'Passing marks cannot be more than total marks.';
    if (_date == null) return 'Choose the assessment date.';
    if (_type == 'Assignment' && _deadline == null) return 'Choose the submission deadline.';
    return null;
  }

  Future<void> _save() async {
    final problem = _problem();
    if (problem != null) {
      showAttendanceMessage(context, problem, error: true);
      return;
    }
    final body = {
      'courseId': _courseId,
      'studyGroupId': _groupId,
      'assessmentType': _type,
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'instructions': _instructions.text.trim(),
      'totalMarks': num.parse(_total.text.trim()),
      'passingMarks': num.parse(_passing.text.trim()),
      'assessmentDate': isoLocal(_date!).split('T').first,
      'submissionDeadline': _type == 'Assignment' ? isoLocal(_deadline!) : null,
      'topicIds': _topics,
    };
    setState(() => _busy = true);
    final id = widget.existing?['assessmentId'];
    int? created;
    var ok = await academicAction(context, () async {
      if (id != null) return AcademicService.put('/api/assessments/$id', body);
      final result = await AcademicService.post('/api/assessments', body);
      created = (result as Map)['assessmentId'] as int?;
      return result;
    });
    final path = _file?.path;
    if (ok && created != null && path != null && mounted) {
      // The draft is saved even if this fails; the file can be attached from it,
      // so the form still closes and no second draft is made.
      await academicAction(
          context,
          () => AttendanceService.read(ApiClient.uploadFile(
              '/api/assessments/$created/question-file',
              file: File(path),
              fields: const {})));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, true);
  }

  Widget _field(TextEditingController controller, String label,
          {int lines = 1, int? max, bool number = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: controller,
          maxLines: lines,
          maxLength: max,
          keyboardType: number
              ? const TextInputType.numberWithOptions(decimal: true)
              : null,
          decoration: attendanceInput(label),
        ),
      );

  @override
  Widget build(BuildContext context) =>
      AttendancePage<List<Map<String, dynamic>>>(
        title: widget.existing == null
            ? 'New Assessment'
            : _published
                ? 'Update Assignment'
                : 'Edit Draft',
        load: () async =>
            rows(await AcademicService.get('/api/assessments/options')),
        builder: (context, courses) {
          final course =
              courses.where((c) => c['courseId'] == _courseId).firstOrNull;
          return [
            if (courses.isEmpty)
              const AttendanceEmpty('You have no enrolled students yet.'),
            if (!_published) AttendanceDropdown<String>(
              label: 'Assessment type',
              placeholder: 'Choose type',
              selected: [_type],
              onChanged: (v) => setState(() => _type = v.first),
              options: [
                for (final t in assessmentTypes.entries) AttendanceOption(t.key, t.value)
              ],
            ),
            if (!_published) AttendanceDropdown<int>(
              label: 'Subject',
              placeholder: 'Choose subject',
              selected: [?_courseId],
              onChanged: (v) => setState(() {
                _courseId = v.first;
                _groupId = null;
                _topics = [];
              }),
              options: [
                for (final c in courses)
                  AttendanceOption(c['courseId'] as int, '${c['courseTitle']}',
                      note: '${c['studentCount']} student(s)'),
              ],
            ),
            if (!_published && course != null && rows(course['groups']).isNotEmpty)
              AttendanceDropdown<int>(
                label: 'Students',
                placeholder: 'All my students in this subject',
                selected: [?_groupId],
                onChanged: (v) => setState(() => _groupId = v.first == 0 ? null : v.first),
                options: [
                  const AttendanceOption(0, 'All my students in this subject'),
                  for (final g in rows(course['groups']))
                    AttendanceOption(g['studyGroupId'] as int, '${g['groupName']}'),
                ],
              ),
            if (!_published && course != null)
              AttendanceDropdown<int>(
                label: 'Topics covered',
                placeholder: 'Choose topics',
                multiple: true,
                selected: _topics,
                onChanged: (v) => setState(() => _topics = v),
                options: [
                  for (final t in rows(course['topics']))
                    AttendanceOption(t['topicId'] as int, '${t['topicName']}'),
                ],
              ),
            _field(_title, 'Title', max: 150),
            _field(_description, 'Description', lines: 3, max: 1000),
            _field(_instructions, 'Instructions for students', lines: 3, max: 2000),
            if (!_published) _field(_total, 'Total marks', number: true),
            if (!_published) _field(_passing, 'Passing marks', number: true),
            if (!_published) AttendanceField(
              label: 'Assessment date',
              value: _date == null ? null : day(_date!.toIso8601String()),
              placeholder: 'Choose date',
              icon: Icons.event,
              onTap: () async {
                final picked = await pickDay(context, _date);
                if (picked != null && mounted) setState(() => _date = picked);
              },
            ),
            if (_type == 'Assignment')
              AttendanceField(
                label: 'Submission deadline',
                value: _deadline == null ? null : dayTime(_deadline!.toIso8601String()),
                placeholder: 'Choose date and time',
                icon: Icons.schedule,
                onTap: () async {
                  final picked = await pickDayTime(context, _deadline);
                  if (picked != null && mounted) setState(() => _deadline = picked);
                },
              ),
            if (widget.existing == null) ...[
              if (_file != null) AttendanceNote('Selected: ${_file!.name}'),
              AttendanceButton(
                title: _file == null ? 'Attach file (optional)' : 'Choose another file',
                outlined: true,
                onPressed: _pickFile,
              ),
            ],
            AttendanceButton(
                title: _published ? 'Save changes' : 'Save draft',
                busy: _busy,
                onPressed: _save),
          ];
        },
      );
}
