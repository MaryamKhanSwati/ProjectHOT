import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart' show confirmAcademic;
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/FilePreviewScreen.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/attendance_service.dart';
import 'package:house_of_tutor/services/download_service.dart';

const int _maxBytes = 10 * 1024 * 1024;
const List<String> _types = ['pdf', 'jpg', 'jpeg', 'png'];

String _path(Map<String, dynamic> material) =>
    '/api/StudyMaterial/${material['materialId']}/file';

void _view(BuildContext context, Map<String, dynamic> material) =>
    openAttendancePage(
        context,
        FilePreviewScreen(
            path: _path(material), name: '${material['fileName']}'));

String _fileLine(Map<String, dynamic> m) =>
    '${m['fileName']} · ${fileSize(m['sizeBytes'])} · ${localDateTime(m['uploadedAt'])}';

/// Why a chosen file cannot be shared, or null when it can.
String? materialFileProblem(String name, int size) {
  if (!_types.contains(name.split('.').last.toLowerCase())) {
    return '$name: only PDF, JPG, JPEG and PNG files are allowed.';
  }
  if (size > _maxBytes) return 'Choose up to 5 files of 10 MB or less each.';
  return null;
}

// ====================================================================
// STUDENT
// ====================================================================

class StudentMaterials extends StatefulWidget {
  const StudentMaterials({super.key});

  @override
  State<StudentMaterials> createState() => _StudentMaterialsState();
}

class _StudentMaterialsState extends State<StudentMaterials> {
  /// Null shows all courses.
  dynamic _courseId;

  @override
  Widget build(BuildContext context) =>
      RefScreen<List<Map<String, dynamic>>>(
        title: 'Study Material',
        load: () async =>
            maps(await AcademicService.get('/api/StudyMaterial/student')),
        builder: (context, materials, reload, loading) {
          if (materials.isEmpty) {
            return [
              const AttendanceEmpty('Your tutors have not shared any files yet.')
            ];
          }
          final titles = {
            for (final m in materials) m['courseId']: '${m['courseTitle']}'
          };
          final shown = materials
              .where((m) => _courseId == null || m['courseId'] == _courseId);
          return [
            AttendanceDropdown<dynamic>(
              label: 'Course',
              placeholder: '',
              options: [
                const AttendanceOption<dynamic>(null, 'All courses'),
                for (final entry in titles.entries)
                  AttendanceOption<dynamic>(entry.key, entry.value),
              ],
              selected: [_courseId],
              onChanged: (values) => setState(() => _courseId = values.first),
            ),
            for (final m in shown)
              AttendanceCard(children: [
                AttendanceTitle('${m['title']}'),
                AttendanceNote(
                    '${m['courseTitle']} · ${m['topicName'] ?? 'Whole course'}'),
                AttendanceNote('Tutor: ${m['tutorName']}'),
                if ('${m['description'] ?? ''}'.isNotEmpty)
                  AttendanceNote('${m['description']}'),
                AttendanceNote(_fileLine(m)),
                RefButtonRow(
                  AttendanceButton(
                      title: 'View',
                      outlined: true,
                      onPressed: () => _view(context, m)),
                  AttendanceButton(
                      title: 'Download',
                      onPressed: () => DownloadService.download(
                          context, _path(m), '${m['fileName']}')),
                ),
              ]),
          ];
        },
      );
}

// ====================================================================
// TUTOR
// ====================================================================

class _TutorData {
  const _TutorData(this.courses, this.topics, this.materials);

  final List<Map<String, dynamic>> courses;
  final List<Map<String, dynamic>> topics;
  final List<Map<String, dynamic>> materials;
}

class TutorMaterials extends StatefulWidget {
  const TutorMaterials({super.key});

  @override
  State<TutorMaterials> createState() => _TutorMaterialsState();
}

class _TutorMaterialsState extends State<TutorMaterials> {
  bool _adding = false;

  Future<_TutorData> _load() async {
    final results = await Future.wait([
      AcademicService.get('/api/StudyMaterial/options'),
      AcademicService.get('/api/StudyMaterial/tutor'),
    ]);
    final options = asMap(results[0]);
    return _TutorData(maps(options['courses']), maps(options['topics']),
        maps(results[1]));
  }

  Future<void> _remove(
      Map<String, dynamic> item, Future<void> Function() reload) async {
    final confirmed = await confirmAcademic(context, 'Delete this file?',
        'Your students can no longer open "${item['title']}".');
    if (!confirmed || !mounted) return;
    final done = await runFeatureAction(
        context,
        () => AcademicService.delete(
            '/api/StudyMaterial/${item['materialId']}'));
    if (done) await reload();
  }

  @override
  Widget build(BuildContext context) => RefScreen<_TutorData>(
        title: 'Study Material',
        load: _load,
        builder: (context, data, reload, loading) => [
          if (_adding)
            _UploadForm(
              courses: data.courses,
              topics: data.topics,
              onCancel: () => setState(() => _adding = false),
              onDone: () {
                setState(() => _adding = false);
                reload();
              },
            )
          else if (data.courses.isEmpty)
            const AttendanceEmpty(
                'You can share files after the Admin verifies one of your courses.')
          else
            AttendanceButton(
                title: 'Share a file',
                onPressed: () => setState(() => _adding = true)),
          AttendanceSection('Shared files (${data.materials.length})'),
          if (data.materials.isEmpty)
            const AttendanceEmpty('Nothing shared yet.'),
          for (final m in data.materials)
            AttendanceCard(children: [
              AttendanceTitle('${m['title']}'),
              AttendanceNote(
                  '${m['courseTitle']} · ${m['topicName'] ?? 'Whole course'}'),
              if ('${m['description'] ?? ''}'.isNotEmpty)
                AttendanceNote('${m['description']}'),
              AttendanceNote(_fileLine(m)),
              RefButtonRow(
                AttendanceButton(
                    title: 'View',
                    outlined: true,
                    onPressed: () => _view(context, m)),
                AttendanceButton(
                    title: 'Delete',
                    outlined: true,
                    danger: true,
                    onPressed: () => _remove(m, reload)),
              ),
            ]),
        ],
      );
}

class _UploadForm extends StatefulWidget {
  const _UploadForm({
    required this.courses,
    required this.topics,
    required this.onDone,
    required this.onCancel,
  });

  final List<Map<String, dynamic>> courses;
  final List<Map<String, dynamic>> topics;
  final VoidCallback onDone;
  final VoidCallback onCancel;

  @override
  State<_UploadForm> createState() => _UploadFormState();
}

class _UploadFormState extends State<_UploadForm> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  dynamic _courseId;
  dynamic _topicId;
  PlatformFile? _file;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    try {
      final picked = await FilePicker.platform
          .pickFiles(type: FileType.custom, allowedExtensions: _types);
      final file = picked?.files.firstOrNull;
      if (file == null || !mounted) return;
      final problem = materialFileProblem(file.name, file.size);
      if (problem != null) {
        await showNotice(context, 'Files', problem);
        return;
      }
      setState(() => _file = file);
    } catch (error) {
      if (mounted) await showNotice(context, 'File error', error.toString());
    }
  }

  Future<void> _upload() async {
    setState(() => _busy = true);
    try {
      final result = asMap(await AttendanceService.read(ApiClient.uploadFile(
        '/api/StudyMaterial',
        file: File(_file!.path!),
        fields: {
          'courseId': '$_courseId',
          'title': _title.text.trim(),
          'description': _description.text.trim(),
          if (_topicId != null) 'topicId': '$_topicId',
        },
      )));
      if (!mounted) return;
      await showNotice(context, 'Shared', '${result['message']}');
      if (mounted) widget.onDone();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not shared', error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    void changed(String _) => setState(() {});
    final ready = _courseId != null &&
        _title.text.trim().isNotEmpty &&
        _file != null;
    return AttendanceCard(children: [
      const AttendanceTitle('Share a file'),
      const SizedBox(height: 10),
      AttendanceDropdown<dynamic>(
        label: 'Course',
        placeholder: 'Select a course',
        options: [
          for (final c in widget.courses)
            AttendanceOption<dynamic>(c['courseId'], '${c['courseTitle']}'),
        ],
        selected: [?_courseId],
        onChanged: (values) => setState(() {
          _courseId = values.first;
          _topicId = null;
        }),
      ),
      AttendanceDropdown<dynamic>(
        label: 'Topic (optional)',
        placeholder: '',
        options: [
          const AttendanceOption<dynamic>(null, 'Whole course'),
          for (final t in widget.topics)
            if (t['courseId'] == _courseId)
              AttendanceOption<dynamic>(t['topicId'], '${t['topicName']}'),
        ],
        selected: [_topicId],
        onChanged: (values) => setState(() => _topicId = values.first),
      ),
      RefInput(
          label: 'Title',
          controller: _title,
          maxLength: 150,
          onChanged: changed),
      RefInput(
          label: 'Description (optional)',
          controller: _description,
          multiline: true,
          maxLength: 500),
      AttendanceButton(
          title: _file?.name ?? 'Choose a PDF, JPG or PNG (up to 10 MB)',
          outlined: true,
          onPressed: _busy ? null : _choose),
      AttendanceButton(
          title: 'Share with my students',
          busy: _busy,
          onPressed: ready ? _upload : null),
      AttendanceButton(
          title: 'Cancel',
          outlined: true,
          onPressed: _busy ? null : widget.onCancel),
    ]);
  }
}
