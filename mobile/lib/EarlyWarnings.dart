import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/PerformanceInsights.dart';
import 'package:house_of_tutor/StudentPerformanceScreen.dart';
import 'package:house_of_tutor/TutorStudyPlans.dart';

// ====================================================================
// EARLY WARNINGS  (tutor, /api/performance/warnings)
// ====================================================================

const _path = '/api/performance/warnings';

/// Students who may need academic support, highest risk first.
/// One card per subject.
class EarlyWarnings extends StatefulWidget {
  const EarlyWarnings({super.key});

  @override
  State<EarlyWarnings> createState() => _EarlyWarningsState();
}

class _EarlyWarningsState extends State<EarlyWarnings> {
  final _page = GlobalKey<AttendancePageState<Map<String, dynamic>>>();
  String _filter = 'Attention';

  static final Map<String, bool Function(String)> _filters = {
    'Attention': (risk) => risk == 'High Risk' || risk == 'Moderate Risk',
    'High': (risk) => risk == 'High Risk',
    'Moderate': (risk) => risk == 'Moderate Risk',
    'All': (_) => true,
  };

  Future<void> _open(Widget page) async {
    await openAttendancePage(context, page);
    _page.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => AttendancePage<Map<String, dynamic>>(
        key: _page,
        title: 'Early Warnings',
        load: () => getObject(_path),
        builder: (context, data) {
          final all = rows(data['items']);
          final items =
              all.where((r) => _filters[_filter]!('${r['risk']}')).toList();
          final attention =
              (data['highRisk'] as int) + (data['moderateRisk'] as int);

          return [
            AttendanceCard(children: [
              AttendanceTitle(
                  '$attention of ${data['totalStudents']} students need attention'),
              AttendanceNote(
                  'High risk: ${data['highRisk']} · Moderate risk: ${data['moderateRisk']}'),
              const AttendanceNote(
                  'Worked out by fixed rules from your own assessments and classes. Use it to offer support, not as a penalty.'),
            ]),
            AttendanceTabs(
              options: _filters.keys.toList(),
              value: _filter,
              onChanged: (value) => setState(() => _filter = value),
            ),
            if (items.isEmpty)
              AttendanceEmpty(all.isEmpty
                  ? 'No enrolled students.'
                  : 'No students at this level. Students with fewer than 3 results in a subject are listed under All.'),
            for (final item in items) _card(item),
          ];
        },
      );

  Widget _card(Map<String, dynamic> item) {
    final results = item['results'] as int? ?? 0;
    final weakTopics = rows(item['weakTopics']);
    final reasons = texts(item['reasons']);
    final actions = texts(item['actions']);
    final studentId = item['studentId'] as int;

    return AttendanceCard(
      key: ValueKey('$studentId-${item['courseId']}'),
      children: [
        AttendanceTitle('${item['studentName']}'),
        AttendanceNote('${item['courseTitle']}'),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          RiskLabel('${item['risk']}'),
          TrendLabel(item['trend'] as Map),
        ]),
        AttendanceNote(results > 0
            ? 'Last ${results > 3 ? 3 : results} result${results == 1 ? '' : 's'}: ${insightPercent(item['lastResultsAverage'])} on average'
            : 'Not enough assessment history available'),
        AttendanceNote(item['attendancePercentage'] == null
            ? 'Attendance data is not available'
            : 'Attendance: ${insightPercent(item['attendancePercentage'])} (${item['attendanceRecords']} classes)'),
        if (weakTopics.isNotEmpty)
          AttendanceNote(
              'Weak topics: ${weakTopics.map((t) => t['topicName']).join(', ')}'),
        if (reasons.isNotEmpty) const AttendanceSection('Reasons'),
        IconPoints(Icons.chevron_right, reasons),
        if (item['note'] != null) AttendanceNote('${item['note']}'),
        if (actions.isNotEmpty) const AttendanceSection('Recommended actions'),
        IconPoints(Icons.lightbulb_outline, actions),
        AttendanceButton(
          title: 'Performance details',
          onPressed: () => _open(StudentPerformanceScreen(
              tutorMode: true, initialStudentId: studentId)),
        ),
        AttendanceButton(
          title: 'Recommend topics or give advice',
          outlined: true,
          onPressed: () => _open(TutorStudyPlanDetail(
              studentId: studentId, name: '${item['studentName']}')),
        ),
      ],
    );
  }
}

/// Dashboard summary. Shows nothing if it cannot be loaded, so the dashboard
/// always works.
class EarlyWarningCard extends StatelessWidget {
  const EarlyWarningCard({super.key});

  @override
  Widget build(BuildContext context) => LoadSection<Map<String, dynamic>>(
        reloadOnReturn: true,
        load: () => getObject(_path),
        builder: (context, data, error, loading, reload) {
          if (data == null) return const SizedBox.shrink();
          final high = data['highRisk'] as int? ?? 0;
          final moderate = data['moderateRisk'] as int? ?? 0;
          final count = high + moderate;
          return AttendanceCard(
            onTap: () => openAttendancePage(context, const EarlyWarnings()),
            children: [
              const AttendanceTitle('Early Warnings'),
              AttendanceNote(count > 0
                  ? '$count student${count == 1 ? ' needs' : 's need'} attention · high risk: $high, moderate risk: $moderate'
                  : 'No students need attention right now.'),
            ],
          );
        },
      );
}
