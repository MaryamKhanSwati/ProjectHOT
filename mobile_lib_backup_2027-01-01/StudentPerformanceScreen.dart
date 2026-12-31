import 'package:house_of_tutor/ClassFeedbackScreens.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicDashboard.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/PerformanceInsights.dart';
import 'package:house_of_tutor/TutorStudyPlans.dart';
import 'package:house_of_tutor/services/attendance_service.dart';
import 'package:house_of_tutor/services/performance_service.dart';

// ====================================================================
// MY PERFORMANCE (student) / STUDENT PERFORMANCE (tutor)
// ====================================================================
//
// Student: opens their own report.
// Tutor  : pass tutorMode: true to choose one of their students first, or
//          initialStudentId to open on one (from an early warning).

const _tealDark = Color(0xff0f665b);
const _tealSoft = Color(0xffe3f4f1);
const _tealBorder = Color(0xffb4dfd7);
const _success = Color(0xff15803d);
const _successBg = Color(0xffdcfce7);
const _dangerBg = Color(0xfffee2e2);
const _warning = Color(0xffb45309);

class StudentPerformanceScreen extends StatefulWidget {
  const StudentPerformanceScreen({
    super.key,
    this.tutorMode = false,
    this.initialStudentId,
  });

  final bool tutorMode;
  final int? initialStudentId;

  @override
  State<StudentPerformanceScreen> createState() =>
      _StudentPerformanceScreenState();
}

class _StudentPerformanceScreenState extends State<StudentPerformanceScreen> {
  List<PerformanceStudent> _students = [];
  late int? _selectedId = widget.initialStudentId;

  PerformanceReport? _report;
  String? _error;
  bool _loading = true;
  int _refreshCount = 0;

  // Only the newest request may update the screen, so a slow answer for the
  // previous student never appears under the newly selected one.
  int _latest = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ==================================================================
  // DATA
  // ==================================================================

  Future<void> _load() async {
    final request = ++_latest;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (widget.tutorMode) {
        final students = await PerformanceService.students();
        if (!mounted || request != _latest) return;
        setState(() {
          _students = students;
          _selectedId ??=
              students.isEmpty ? null : students.first.studentId;
        });
      }

      final studentId = _selectedId;
      final PerformanceReport? report;
      if (!widget.tutorMode) {
        report = await PerformanceService.mine();
      } else if (studentId != null) {
        report = await PerformanceService.ofStudent(studentId);
      } else {
        report = null;
      }

      if (!mounted || request != _latest) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _latest) return;
      setState(() {
        _error = error is AttendanceException
            ? error.message
            : widget.tutorMode
                ? 'Unable to load student performance.'
                : 'Unable to load your performance report.';
        _loading = false;
      });
    }
  }

  Future<void> _refresh() {
    setState(() => _refreshCount++);
    return _load();
  }

  void _chooseStudent(int studentId) {
    if (studentId == _selectedId) return;
    setState(() {
      _selectedId = studentId;
      _report = null;
    });
    _load();
  }

  // ==================================================================
  // UI
  // ==================================================================

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: attendanceBackground,
        appBar: AppBar(
          backgroundColor: attendancePrimary,
          foregroundColor: Colors.white,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.tutorMode ? 'Student Performance' : 'My Performance',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 18.5, fontWeight: FontWeight.w800),
              ),
              const Text(
                'Attendance, grades & progress',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh performance',
              icon: const Icon(Icons.refresh),
              onPressed: _refresh,
            ),
          ],
        ),
        body: SafeArea(child: _content()),
      );

  Widget _content() {
    final report = _report;
    final error = _error;

    if (report == null) {
      if (_loading) {
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: attendancePrimary),
              SizedBox(height: 12),
              Text('Loading performance…',
                  style: TextStyle(
                      color: attendanceMuted, fontWeight: FontWeight.w600)),
            ],
          ),
        );
      }
      if (error != null) {
        return _state(
          icon: Icons.error_outline,
          color: attendanceDanger,
          background: _dangerBg,
          title: 'Unable to load report',
          text: error,
          onRetry: _load,
        );
      }
      // With students to choose from, keep the picker on screen.
      if (!widget.tutorMode || _students.isEmpty) {
        return widget.tutorMode
            ? _state(
                icon: Icons.people_outline,
                color: attendancePrimary,
                background: _tealSoft,
                title: 'No linked students',
                text: 'No linked students found.',
              )
            : _state(text: 'No performance report available.');
      }
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: RefreshIndicator(
          color: attendancePrimary,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
            children: [
              if (widget.tutorMode)
                AttendanceDropdown<int>(
                  label: 'Student',
                  placeholder: 'Choose student…',
                  selected: [?_selectedId],
                  onChanged: (ids) => _chooseStudent(ids.first),
                  options: [
                    for (final student in _students)
                      AttendanceOption(student.studentId, student.name),
                  ],
                ),
              if (widget.tutorMode && report != null) _banner(report),
              if (error != null)
                AttendanceCard(borderColor: attendanceDanger, children: [
                  Text(error,
                      style: const TextStyle(color: attendanceDanger)),
                ]),
              if (report != null)
                ..._reportSections(report)
              else if (_loading)
                const AttendanceLoader(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _state({
    IconData? icon,
    Color? color,
    Color? background,
    String? title,
    required String text,
    VoidCallback? onRetry,
  }) =>
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: AttendanceCard(children: [
              if (icon != null)
                Center(
                  child: CircleAvatar(
                    radius: 29,
                    backgroundColor: background,
                    child: Icon(icon, size: 30, color: color),
                  ),
                ),
              if (title != null) ...[
                const SizedBox(height: 12),
                Text(title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: attendanceText)),
              ],
              const SizedBox(height: 6),
              Text(text,
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(fontSize: 13, color: attendanceMuted)),
              if (onRetry != null)
                AttendanceButton(title: 'Try Again', onPressed: onRetry),
            ]),
          ),
        ),
      );

  Widget _banner(PerformanceReport report) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: _tealSoft,
          border: Border.all(color: _tealBorder),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 20,
              backgroundColor: Colors.white,
              child: Icon(Icons.school, size: 20, color: _tealDark),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(report.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: _tealDark)),
                  const Text('Academic & attendance overview',
                      style:
                          TextStyle(fontSize: 12, color: attendanceMuted)),
                ],
              ),
            ),
          ],
        ),
      );

  List<Widget> _reportSections(PerformanceReport report) => [
        AttendanceButton(
          title: 'Assessment progress',
          onPressed: () => openAttendancePage(
            context,
            AcademicDashboard(
              path: widget.tutorMode
                  ? '/api/academics/tutor/students/${report.studentId}'
                  : '/api/academics/me',
              title: widget.tutorMode ? report.studentName : 'My Progress',
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (!widget.tutorMode || _selectedId != null)
          PerformanceInsights(
            viewer: widget.tutorMode ? 'tutor' : 'student',
            studentId: _selectedId,
            refreshKey: _refreshCount,
            onOpenPlan: widget.tutorMode
                ? (id, name) => openAttendancePage(
                    context, TutorStudyPlanDetail(studentId: id, name: name))
                : null,
          ),
        _metrics(report),
        if (!widget.tutorMode || _selectedId != null)
          ClassFeedbackCard(
            viewer: widget.tutorMode ? 'tutor' : 'student',
            studentId: widget.tutorMode ? _selectedId : null,
            refreshKey: _refreshCount,
          ),
        ..._section(
          'Course Performance',
          Icons.menu_book,
          report.courses.map(_courseCard).toList(),
          'No course performance records yet.',
        ),
        ..._section(
          'Course Grades',
          Icons.grade,
          report.marks.map(_gradeCard).toList(),
          'No course grades added yet.',
        ),
        ..._section(
          'Attendance History',
          Icons.fact_check,
          report.attendance.map(_attendanceCard).toList(),
          'No attendance history yet.',
          emptyIcon: Icons.event_available,
        ),
        ..._section(
          'Tutor Feedback',
          Icons.notes,
          report.notes.map(_feedbackCard).toList(),
          'No tutor feedback yet.',
        ),
      ];

  static String _percent(double value) => '${value.toStringAsFixed(1)}%';

  Widget _metrics(PerformanceReport report) {
    final records = report.attendanceRecords;
    final average = report.averageMarks;
    final total = report.totalClasses;
    final completed = report.completedClasses;

    final cards = [
      _metricCard(
        title: 'Attendance',
        value: records > 0 ? _percent(report.attendancePercentage) : 'No records',
        progress: records > 0 ? report.attendancePercentage / 100 : 0,
        helper: records > 0
            ? '$records attendance record${records == 1 ? '' : 's'}'
            : 'Appears after a class is marked.',
      ),
      _metricCard(
        title: 'Average Marks',
        value: average != null
            ? _percent(average)
            : report.gradedCourses > 0
                ? '${report.gradedCourses} course '
                    'grade${report.gradedCourses == 1 ? '' : 's'}'
                : 'No grades',
        progress: (average ?? 0) / 100,
        helper: 'Numeric grades averaged; letter grades listed below.',
      ),
      _metricCard(
        title: 'Class Progress',
        value: '$completed / $total classes',
        progress: total == 0 ? 0 : completed / total,
        helper: 'Accepted & completed bookings; cancelled excluded.',
      ),
    ];

    return LayoutBuilder(
      builder: (context, box) => MediaQuery.sizeOf(context).width >= 900
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final card in cards) ...[
                  if (card != cards.first) const SizedBox(width: 10),
                  Expanded(child: card),
                ],
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: cards,
            ),
    );
  }

  Widget _bar(double progress, Color color) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: LinearProgressIndicator(
          value: progress.clamp(0.0, 1.0),
          minHeight: 7,
          borderRadius: BorderRadius.circular(4),
          color: color,
          backgroundColor: attendanceBorder,
        ),
      );

  Widget _metricCard({
    required String title,
    required String value,
    required double progress,
    required String helper,
  }) {
    final pct = progress.clamp(0.0, 1.0) * 100;
    final color = pct >= 75
        ? attendancePrimary
        : pct >= 50
            ? _warning
            : attendanceDanger;

    return AttendanceCard(children: [
      Row(
        children: [
          Expanded(
            child: Text(title.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: attendanceMuted)),
          ),
          Text('${pct.toStringAsFixed(0)}%',
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: color)),
        ],
      ),
      _bar(progress, color),
      Text(value,
          style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: attendanceText)),
      AttendanceNote(helper),
    ]);
  }

  /// A heading with the number of entries, then the entries.
  List<Widget> _section(
    String title,
    IconData icon,
    List<Widget> entries,
    String empty, {
    IconData? emptyIcon,
  }) =>
      [
        Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 8),
          child: Row(
            children: [
              Icon(icon, size: 18, color: attendancePrimary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: attendanceText)),
              ),
              OutlinedLabel('${entries.length}', color: attendanceMuted),
            ],
          ),
        ),
        if (entries.isEmpty)
          AttendanceCard(children: [
            Row(
              children: [
                Icon(emptyIcon ?? icon, size: 22, color: attendanceMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(empty,
                      style: const TextStyle(
                          fontSize: 13, color: attendanceMuted)),
                ),
              ],
            ),
          ])
        else
          ...entries,
      ];

  Widget _courseCard(CoursePerformance course) {
    final ratio = course.totalClasses == 0
        ? 0.0
        : course.completedClasses / course.totalClasses;
    return AttendanceCard(children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: AttendanceTitle(course.courseTitle)),
          if (course.grade != null) ...[
            const SizedBox(width: 8),
            // "Scheduled" is the teal badge colour.
            AttendanceBadge(status: 'Scheduled', label: 'Grade ${course.grade}'),
          ],
        ],
      ),
      _bar(ratio, attendancePrimary),
      AttendanceNote(
          '${course.completedClasses} of ${course.totalClasses} booked classes completed (${_percent(course.completionPercentage)})'),
      AttendanceNote(course.attendanceRecords > 0
          ? 'Attendance: ${_percent(course.attendancePercentage)} (${course.attendanceRecords} records)'
          : 'No attendance records for this course'),
    ]);
  }

  Widget _gradeCard(CourseGrade mark) {
    final marks = mark.marksObtained;
    return AttendanceCard(children: [
      Row(
        children: [
          Expanded(child: AttendanceTitle(mark.title)),
          if (mark.grade != null)
            AttendanceBadge(status: 'Scheduled', label: mark.grade),
        ],
      ),
      AttendanceNote(marks != null
          ? 'Score: ${marks.toStringAsFixed(marks % 1 == 0 ? 0 : 1)} / 100'
          : 'Numeric score not recorded'),
    ]);
  }

  /// "5/3/2026 14:07", as the reference app shows attendance and feedback dates.
  static String _dateTime(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    final local = date.isUtc ? date.toLocal() : date;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.day}/${local.month}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  Widget _row(IconData icon, Color color, Color background,
          List<Widget> children) =>
      AttendanceCard(children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          ],
        ),
      ]);

  static const _itemTitle = TextStyle(
      fontSize: 14, fontWeight: FontWeight.w700, color: attendanceText);

  Widget _attendanceCard(PerformanceAttendance item) {
    final present =
        item.attendanceStatus == 'Present' || item.attendanceStatus == 'Late';
    final date = item.date;
    return _row(
      present ? Icons.check_circle : Icons.cancel,
      present ? _success : attendanceDanger,
      present ? _successBg : _dangerBg,
      [
        Text('${item.attendanceStatus} · ${item.courseTitle}',
            style: _itemTitle),
        AttendanceNote(
            [?item.classType, if (date != null) _dateTime(date)].join(' · ')),
        if (item.remarks != null) AttendanceNote(item.remarks!),
      ],
    );
  }

  Widget _feedbackCard(TutorFeedbackNote note) {
    final created = note.createdAt;
    final rating = note.rating;
    return _row(Icons.format_quote, _tealDark, _tealSoft, [
      Text(note.note, style: _itemTitle),
      AttendanceNote([
        ?note.courseTitle,
        ?note.tutorName,
        if (rating != null && rating != 0) 'Rating: $rating/5',
      ].join(' · ')),
      if (created != null) AttendanceNote(_dateTime(created)),
    ]);
  }
}
