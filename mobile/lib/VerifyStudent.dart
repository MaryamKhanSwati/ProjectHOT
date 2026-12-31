// Public student course verification. No account is needed.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/api_config.dart';
import 'package:house_of_tutor/services/attendance_service.dart' show AttendanceException, niceDate;
import 'package:http/http.dart' as http;

const _byCnic = 'CNIC';
const _byCertificate = 'Certificate number';
const _timeout = Duration(seconds: 20);
const _amber = Color(0xffb7791f);

const Map<String, (IconData, Color)> _looks = {
  'COURSE_COMPLETED': (Icons.verified, Color(0xff15803d)),
  'CURRENTLY_STUDYING': (Icons.school, attendancePrimary),
  'COURSE_NOT_COMPLETED': (Icons.info, _amber),
  'NO_MATCHING_RECORD': (Icons.search_off, _amber),
  'VERIFICATION_FAILED': (Icons.cancel, attendanceDanger),
  'CERTIFICATE_NOT_VALID': (Icons.cancel, attendanceDanger),
};

/// The first problem with the typed details, or null.
String? checkVerification({
  required bool byCnic,
  required String cnic,
  required String number,
  required String name,
  required int? courseId,
}) {
  if (byCnic && cnic.replaceAll(RegExp(r'[\s-]'), '').length != 13) {
    return "Enter the student's 13-digit CNIC.";
  }
  if (!byCnic && number.trim().isEmpty) return 'Enter the certificate number.';
  if (name.trim().isEmpty) return "Enter the student's full name.";
  if (courseId == null) return 'Select a course.';
  return null;
}

/// Public request: no login token is read or sent. Throws the message to show.
Future<dynamic> publicVerification(
  String path, {
  Map<String, Object?>? body,
  http.Client? client,
}) async {
  final sender = client ?? http.Client();
  final uri = Uri.parse('$apiBaseUrl/api/Verification/$path');
  http.Response? response;
  dynamic data;
  try {
    response = await (body == null
            ? sender.get(uri, headers: {'Accept': 'application/json'})
            : sender.post(uri,
                headers: {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
                body: jsonEncode(body)))
        .timeout(_timeout);
    data = jsonDecode(utf8.decode(response.bodyBytes));
  } catch (_) {
    if (response == null) {
      throw const AttendanceException(
          'Unable to connect to server. Check your connection and try again.');
    }
  } finally {
    if (client == null) sender.close();
  }
  if (response.statusCode < 200 || response.statusCode >= 300 || data == null) {
    final message = data is Map ? data['message'] : null;
    throw AttendanceException(
        message?.toString() ?? 'Something went wrong. Please try again.',
        statusCode: response.statusCode);
  }
  return data;
}

class VerificationCard extends StatelessWidget {
  const VerificationCard(this.result, {super.key});

  final Map<String, dynamic> result;

  Widget _line(String label, Object? value) {
    final text = value?.toString() ?? '';
    if (text.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: attendanceBorder))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label,
                style:
                    const TextStyle(fontSize: 13, color: attendanceMuted)),
          ),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: attendanceText)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = _looks[result['result']] ?? _looks['VERIFICATION_FAILED']!;
    final quiz = result['finalAssessment'];
    final certificate = result['certificateNumber'];

    return AttendanceCard(
      borderColor: look.$2,
      children: [
        Semantics(
          liveRegion: true,
          child: Row(
            children: [
              Icon(look.$1, size: 28, color: look.$2),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${result['title'] ?? ''}',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: look.$2)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Text('${result['message'] ?? ''}',
              style: const TextStyle(fontSize: 13, color: attendanceText)),
        ),
        _line('Student', result['studentName']),
        _line('Course', result['courseName']),
        _line('Status', result['courseStatus']),
        _line('Start date', niceDate(result['startDate']?.toString())),
        _line(
            'Completion date', niceDate(result['completionDate']?.toString())),
        _line('Tutor', result['tutorName']),
        _line('Certificate',
            certificate == null ? null : '$certificate (valid)'),
        if (result['result'] == 'COURSE_COMPLETED')
          _line(
            'Final assessment',
            quiz is Map
                ? '${quiz['result']}: ${quiz['obtainedMarks']} / '
                    '${quiz['totalMarks']} (${quiz['percentage']}%)'
                : 'No passed final assessment on record',
          ),
      ],
    );
  }
}

class VerifyStudent extends StatefulWidget {
  const VerifyStudent({super.key, this.client});

  /// Used by tests in place of the network.
  final http.Client? client;

  @override
  State<VerifyStudent> createState() => _VerifyStudentState();
}

class _VerifyStudentState extends State<VerifyStudent> {
  final _cnic = TextEditingController();
  final _number = TextEditingController();
  final _name = TextEditingController();

  List<AttendanceOption<int>>? _courses;
  String? _coursesError;
  String _by = _byCnic;
  int? _courseId;
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;
  int _latest = 0;

  @override
  void initState() {
    super.initState();
    _loadCourses();
  }

  @override
  void dispose() {
    _cnic.dispose();
    _number.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _loadCourses() async {
    setState(() => _coursesError = null);
    try {
      final list =
          await publicVerification('courses', client: widget.client) as List;
      if (!mounted) return;
      setState(() => _courses = [
            for (final course in list)
              AttendanceOption<int>((course['courseId'] as num).toInt(),
                  '${course['courseTitle']}'),
          ]);
    } catch (e) {
      if (mounted) setState(() => _coursesError = e.toString());
    }
  }

  // A result belongs only to the details it was asked for.
  void _change([VoidCallback? apply]) {
    _latest += 1;
    setState(() {
      apply?.call();
      _busy = false;
      _error = null;
      _result = null;
    });
  }

  Future<void> _verify() async {
    final byCnic = _by == _byCnic;
    final problem = checkVerification(
      byCnic: byCnic,
      cnic: _cnic.text,
      number: _number.text,
      name: _name.text,
      courseId: _courseId,
    );
    setState(() {
      _result = null;
      _error = problem;
    });
    if (problem != null) return;

    final id = ++_latest;
    setState(() => _busy = true);
    try {
      final data = await publicVerification(
        'student',
        body: {
          if (byCnic) 'cnic': _cnic.text else 'certificateNumber': _number.text,
          'studentName': _name.text,
          'courseId': _courseId,
        },
        client: widget.client,
      );
      if (mounted && id == _latest) {
        setState(() => _result = Map<String, dynamic>.from(data as Map));
      }
    } catch (e) {
      if (mounted && id == _latest) setState(() => _error = e.toString());
    } finally {
      if (mounted && id == _latest) setState(() => _busy = false);
    }
  }

  Widget _input({
    required TextEditingController controller,
    required String label,
    required String hint,
    required int maxLength,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          maxLength: maxLength,
          keyboardType: keyboardType,
          textCapitalization: capitalization,
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: formatters,
          onChanged: (_) => _change(),
          decoration: attendanceInput(label).copyWith(
            hintText: hint,
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final courses = _courses;

    return Scaffold(
      backgroundColor: attendanceBackground,
      appBar: attendanceAppBar('Verify Student'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 40),
          children: [
            const AttendanceCard(children: [
              AttendanceTitle('Student course verification'),
              AttendanceNote(
                  'Check whether a student studied or completed a course at '
                  'House of Tutor. No account is needed.'),
            ]),
            AttendanceTabs(
              options: const [_byCnic, _byCertificate],
              value: _by,
              onChanged: (value) => _change(() => _by = value),
            ),
            AttendanceCard(children: [
              const SizedBox(height: 4),
              if (_by == _byCnic)
                KeyedSubtree(
                  key: const ValueKey(_byCnic),
                  child: _input(
                    controller: _cnic,
                    label: 'Student CNIC',
                    hint: '13 digits',
                    maxLength: 15,
                    keyboardType: TextInputType.number,
                  ),
                )
              else
                KeyedSubtree(
                  key: const ValueKey(_byCertificate),
                  child: _input(
                    controller: _number,
                    label: 'Certificate number',
                    hint: 'As printed on the certificate',
                    maxLength: 40,
                    capitalization: TextCapitalization.characters,
                  ),
                ),
              _input(
                controller: _name,
                label: 'Student full name',
                hint: 'As registered at House of Tutor',
                maxLength: 150,
                capitalization: TextCapitalization.words,
              ),
              if (courses != null)
                AttendanceDropdown<int>(
                  label: 'Course',
                  placeholder: 'Select a course',
                  options: courses,
                  selected: [if (_courseId != null) _courseId!],
                  onChanged: (value) =>
                      _change(() => _courseId = value.firstOrNull),
                )
              else if (_coursesError != null) ...[
                Text(_coursesError!,
                    style: const TextStyle(color: attendanceDanger)),
                AttendanceButton(
                  title: 'Load courses again',
                  outlined: true,
                  onPressed: _loadCourses,
                ),
              ] else
                const AttendanceLoader(),
              if (_error != null)
                Text(_error!,
                    style: const TextStyle(color: attendanceDanger)),
              AttendanceButton(
                title: 'Verify Student',
                busy: _busy,
                onPressed: courses == null ? null : _verify,
              ),
            ]),
            if (_result != null) VerificationCard(_result!),
          ],
        ),
      ),
    );
  }
}
