// Shared pieces of the lesson planning screens, and the home screen summaries.
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/StudentLessons.dart';
import 'package:house_of_tutor/TutorLessons.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart'
    show niceDate, niceTime;

// Lesson and objective statuses use the colours of the attendance badges.
const Map<String, String> _tint = {
  'Completed': 'Present',
  'Covered': 'Present',
  'Planned': 'Scheduled',
  'In progress': 'Scheduled',
  'Partially completed': 'Late',
  'Partially Completed': 'Late',
  'Waiting for progress': 'Late',
  'Pending': 'Absent',
  'Cancelled': 'Absent',
};

Widget lessonBadge(dynamic status) =>
    AttendanceBadge(status: _tint[status] ?? '', label: '${status ?? ''}');

Widget countBadge(String label, [String tint = '']) =>
    AttendanceBadge(status: tint, label: label);

String lessonDate(dynamic value) => niceDate(value?.toString());

String lessonWho(Map item) => item['groupName'] != null
    ? 'Group: ${item['groupName']}'
    : '${item['studentName'] ?? ''}';

String lessonWhen(Map item) => '${lessonDate(item['classDate'])}, '
    '${niceTime(item['startTime']?.toString())} - '
    '${niceTime(item['endTime']?.toString())}';

/// "23 Dec 2026, 2:30 pm" of a server time such as "2026-12-23T14:30:00".
String lessonDayTime(dynamic value) {
  final text = value?.toString() ?? '';
  if (text.length < 16) return lessonDate(text);
  return '${lessonDate(text)}, ${niceTime(text.substring(11, 16))}';
}

class ObjectiveRow extends StatelessWidget {
  const ObjectiveRow(this.objective,
      {super.key, this.showStatus = true, this.note, this.carried});

  final Map objective;
  final bool showStatus;
  final String? note;

  /// Overrides the objective's own `carriedForward`.
  final bool? carried;

  @override
  Widget build(BuildContext context) {
    final o = objective;
    final carriedForward = carried ?? o['carriedForward'] == true;

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: attendanceBorder))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${o['text'] ?? ''}',
                    style: const TextStyle(
                        fontSize: 14, color: attendanceText)),
                if (carriedForward)
                  AttendanceNote(
                      'Carried forward from ${lessonDate(o['originalDate'])}'
                      '${o['originalTitle'] != null ? ' (${o['originalTitle']})' : ''}'),
                if (o['completedIn'] != null && o['status'] != 'Completed')
                  AttendanceNote(
                      'Completed in the class of ${lessonDate(o['completedIn'])}')
                else if (o['continuedIn'] != null)
                  AttendanceNote(
                      'Continued in the class of ${lessonDate(o['continuedIn'])}'),
                if (note != null) AttendanceNote(note!),
                if (carriedForward)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: countBadge('Carried forward', 'Late'),
                  ),
              ],
            ),
          ),
          if (showStatus) ...[
            const SizedBox(width: 8),
            lessonBadge(o['status']),
          ],
        ],
      ),
    );
  }
}

class LessonCard extends StatelessWidget {
  const LessonCard(this.lesson,
      {super.key,
      this.onTap,
      this.forStudent = false,
      this.showObjectives = false});

  final Map lesson;
  final VoidCallback? onTap;
  final bool forStudent;
  final bool showObjectives;

  @override
  Widget build(BuildContext context) {
    final objectives = rows(lesson['objectives']);
    final done = objectives.where((o) => o['status'] == 'Completed').length;
    final carried =
        objectives.where((o) => o['carriedForward'] == true).length;

    return AttendanceCard(
      onTap: onTap,
      children: [
        AttendanceTitle('${lesson['title'] ?? ''}'),
        AttendanceNote(
            '${lesson['courseTitle'] ?? ''} · ${lesson['topicName'] ?? ''}'),
        AttendanceNote(forStudent
            ? 'Tutor: ${lesson['tutorName']}'
                '${lesson['groupName'] != null ? ' · ${lessonWho(lesson)}' : ''}'
            : lessonWho(lesson)),
        AttendanceNote(lessonWhen(lesson)),
        AttendanceNote('Planned ${lesson['plannedMinutes']} min'
            '${lesson['actualMinutes'] == null ? '' : ' · Actual ${lesson['actualMinutes']} min'}'),
        if ('${lesson['remarks'] ?? ''}'.isNotEmpty)
          AttendanceNote('Remarks: ${lesson['remarks']}'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            lessonBadge(lesson['status']),
            countBadge('$done of ${objectives.length} objectives'),
            if (carried > 0) countBadge('$carried carried forward', 'Late'),
          ],
        ),
        if (showObjectives)
          for (final objective in objectives) ObjectiveRow(objective),
      ],
    );
  }
}

/// An objective that waits for a class whose plan is not made yet.
class WaitingCard extends StatelessWidget {
  const WaitingCard(this.item, {super.key, this.forStudent = false});

  final Map item;
  final bool forStudent;

  @override
  Widget build(BuildContext context) {
    final objective = item['objective'] as Map;
    final heading = [
      item['courseTitle'],
      objective['topicName'],
      if (!forStudent || item['groupName'] != null) lessonWho(item),
    ].where((part) => '${part ?? ''}'.isNotEmpty).join(' · ');
    final next = item['nextClassDate'] != null
        ? 'Next class: ${lessonDate(item['nextClassDate'])}'
        : 'No coming class yet';

    return AttendanceCard(
      children: [
        AttendanceNote(heading),
        ObjectiveRow(
          objective,
          carried: false,
          note: 'First planned on ${lessonDate(objective['originalDate'])}. $next',
        ),
      ],
    );
  }
}

class SubjectCard extends StatelessWidget {
  const SubjectCard(this.subject, {super.key, this.forStudent = false});

  final Map subject;
  final bool forStudent;

  @override
  Widget build(BuildContext context) {
    final percentage = (subject['percentage'] as num?) ?? 0;

    return AttendanceCard(
      children: [
        AttendanceTitle('${subject['courseTitle'] ?? ''}'),
        AttendanceNote(forStudent
            ? 'Tutor: ${subject['tutorName']}'
            : lessonWho(subject)),
        AttendanceNote('${subject['coveredTopics']} of '
            '${subject['totalTopics']} topics covered ($percentage%)'),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: (percentage / 100).clamp(0.0, 1.0).toDouble(),
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          color: attendancePrimary,
          backgroundColor: attendanceBorder,
        ),
        for (final topic in rows(subject['topics']))
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: attendanceBorder))),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${topic['topicName'] ?? ''}',
                          style: const TextStyle(
                              fontSize: 14, color: attendanceText)),
                      if (((topic['objectives'] as num?) ?? 0) > 0)
                        AttendanceNote('${topic['completed']} of '
                            '${topic['objectives']} objectives completed'),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                lessonBadge(topic['status']),
              ],
            ),
          ),
      ],
    );
  }
}

// ====================================================================
// HOME SCREEN SUMMARIES
// They show nothing if they cannot be loaded, so the home screens always work.
// ====================================================================

class _HomeLessonCard extends StatefulWidget {
  const _HomeLessonCard({required this.tutor});

  final bool tutor;

  @override
  State<_HomeLessonCard> createState() => _HomeLessonCardState();
}

class _HomeLessonCardState extends State<_HomeLessonCard> {
  Map? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await AcademicService.get(
          '/api/lesson-plans/${widget.tutor ? 'tutor' : 'student'}');
      if (mounted && data is Map) setState(() => _data = data);
    } catch (_) {
      // The home screen works without the summary.
    }
  }

  Future<void> _open() async {
    await openAttendancePage(context,
        widget.tutor ? const TutorLessons() : const StudentLessons());
    if (mounted) _load();
  }

  Widget _card(Map data) {
    final pending = rows(data['pending']).length;

    if (widget.tutor) {
      final today = rows(data['today']);
      final missing = [...today, ...rows(data['upcoming'])]
          .where((c) => c['canPlan'] == true)
          .length;
      final planned = today.where((c) => c['lesson'] != null).length;
      final waiting = rows(data['waitingForProgress']).length;

      return AttendanceCard(
        onTap: _open,
        children: [
          const AttendanceTitle('Lesson Planning'),
          AttendanceNote(today.isNotEmpty
              ? 'Today: $planned of ${today.length} class(es) planned'
              : 'No classes today.'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (missing > 0)
                countBadge('$missing coming without a plan', 'Absent'),
              if (waiting > 0)
                countBadge('$waiting waiting for progress', 'Late'),
              if (pending > 0)
                countBadge('$pending pending objective(s)', 'Late'),
            ],
          ),
        ],
      );
    }

    final next = rows(data['upcoming']).firstOrNull;
    return AttendanceCard(
      onTap: _open,
      children: [
        const AttendanceTitle('My Lessons'),
        AttendanceNote(next != null
            ? 'Next: ${next['title']} (${next['courseTitle']}), '
                '${lessonDate(next['classDate'])}'
            : 'No coming lesson is planned yet.'),
        if (pending > 0) ...[
          const SizedBox(height: 6),
          Wrap(children: [
            countBadge('$pending pending objective(s)', 'Late')
          ]),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return data == null ? const SizedBox.shrink() : _card(data);
  }
}

class TutorLessonCard extends StatelessWidget {
  const TutorLessonCard({super.key});

  @override
  Widget build(BuildContext context) => const _HomeLessonCard(tutor: true);
}

class StudentLessonCard extends StatelessWidget {
  const StudentLessonCard({super.key});

  @override
  Widget build(BuildContext context) => const _HomeLessonCard(tutor: false);
}
