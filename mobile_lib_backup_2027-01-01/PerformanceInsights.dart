import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';

// ====================================================================
// PERFORMANCE INSIGHTS  (/api/performance/.../insights)
// ====================================================================
//
// Shown to a student, their parent and their tutor: trend, risk level with its
// reasons, strengths, topics to improve and suggestions. The levels are fixed
// rules worked out by the server.

const _risk = <String, (IconData, Color)>{
  'Low Risk': (Icons.check_circle, featureSuccess),
  'Moderate Risk': (Icons.warning, featureAmber),
  'High Risk': (Icons.error, attendanceDanger),
  'Insufficient Data': (Icons.help_outline, attendanceMuted),
};
const _trend = <String, (IconData, Color)>{
  'Improving': (Icons.trending_up, featureSuccess),
  'Declining': (Icons.trending_down, attendanceDanger),
  'Stable': (Icons.trending_flat, attendancePrimary),
  'Insufficient Data': (Icons.help_outline, attendanceMuted),
};
const _topic = <String, (IconData, Color)>{
  'Strong': (Icons.star, featureSuccess),
  'Improving': (Icons.trending_up, featureSuccess),
  'Stable': (Icons.trending_flat, attendancePrimary),
  'Declining': (Icons.trending_down, attendanceDanger),
  'Needs Attention': (Icons.priority_high, attendanceDanger),
  'Not Assessed': (Icons.help_outline, attendanceMuted),
};

/// 72.345 -> "72.3%", 80 -> "80%", null -> "N/A"
String insightPercent(dynamic value) =>
    value is num ? '${_short(value)}%' : 'N/A';

String _short(num value) => num2((value * 10).round() / 10);

String _results(dynamic count) => '$count result${count == 1 ? '' : 's'}';

Widget _label(Map<String, (IconData, Color)> map, String value) {
  final (icon, color) = map[value] ?? (Icons.help_outline, attendanceMuted);
  return OutlinedLabel(value, color: color, icon: icon);
}

class RiskLabel extends StatelessWidget {
  const RiskLabel(this.risk, {super.key});

  final String risk;

  @override
  Widget build(BuildContext context) => _label(_risk, risk);
}

class TrendLabel extends StatelessWidget {
  const TrendLabel(this.trend, {super.key});

  final Map trend;

  @override
  Widget build(BuildContext context) => _label(_trend, '${trend['status']}');
}

class PerformanceInsights extends StatelessWidget {
  const PerformanceInsights({
    super.key,
    this.viewer = 'student',
    this.studentId,
    this.refreshKey = 0,
    this.onOpenPlan,
  });

  /// "student", "parent" or "tutor"
  final String viewer;
  final int? studentId;

  /// Change it to load again.
  final int refreshKey;

  /// Pass it to give a tutor the advice button.
  final void Function(int studentId, String studentName)? onOpenPlan;

  String get _path => viewer == 'student'
      ? '/api/performance/mine/insights'
      : '/api/performance/${viewer == 'parent' ? 'children' : 'students'}'
          '/$studentId/insights';

  @override
  Widget build(BuildContext context) => LoadSection<Map<String, dynamic>>(
        loadKey: '$viewer-$studentId-$refreshKey',
        load: () => getObject(_path),
        builder: (context, data, error, loading, reload) {
          // While another student loads, the previous one must not stay.
          final current = data != null &&
                  (viewer == 'student' || data['studentId'] == studentId)
              ? data
              : null;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AttendanceSection('Performance insights'),
              if (current == null)
                if (error != null && !loading)
                  LoadError(error, onRetry: reload, retryTitle: 'Retry')
                else
                  const AttendanceCard(children: [AttendanceLoader()])
              else ...[
                if (error != null)
                  Text(error,
                      style: const TextStyle(color: attendanceDanger)),
                ..._sections(current),
              ],
            ],
          );
        },
      );

  List<Widget> _sections(Map<String, dynamic> data) {
    final trend = data['trend'] as Map;
    final risk = '${data['risk']}';
    final strengths = rows(data['strengths']);
    final toImprove = rows(data['toImprove']);
    final suggestions = texts(data['suggestions']);
    final subjects = rows(data['subjects']);
    final limits = data['limits'] as Map;
    final hasResults = (data['results'] as num? ?? 0) > 0;
    final mine = viewer == 'student';
    const noAnalysis =
        'Topic-wise analysis will appear when assessments are available.';
    final openPlan = onOpenPlan;

    return [
      AttendanceCard(children: [
        const AttendanceTitle('Performance trend'),
        const SizedBox(height: 6),
        Align(alignment: Alignment.centerLeft, child: TrendLabel(trend)),
        AttendanceNote(_trendMessage(trend, mine)),
        _TrendDetail(trend),
        AttendanceNote(
            'Current average: ${insightPercent(data['average'])} (${_results(data['results'])})'),
        AttendanceNote(data['attendancePercentage'] == null
            ? 'Attendance data is not available.'
            : 'Attendance: ${insightPercent(data['attendancePercentage'])} (${data['attendanceRecords']} classes)'),
      ]),
      AttendanceCard(children: [
        const AttendanceTitle('Academic risk'),
        const SizedBox(height: 6),
        Align(alignment: Alignment.centerLeft, child: RiskLabel(risk)),
        AttendanceNote(risk == 'Insufficient Data'
            ? 'Not enough information for a reliable performance assessment. At least 3 results in one subject are needed.'
            : 'The highest level among the subjects below. It is a guide for support, not a mark or a penalty.'),
      ]),
      AttendanceCard(children: [
        const AttendanceTitle('Academic strengths'),
        if (strengths.isNotEmpty)
          IconPoints(Icons.star, [
            for (final t in strengths)
              '${t['topicName']}: ${insightPercent(t['average'])} (${_results(t['assessments'])})'
          ])
        else
          AttendanceNote(hasResults
              ? 'No topic has reached the strong level yet.'
              : noAnalysis),
      ]),
      AttendanceCard(children: [
        const AttendanceTitle('Areas requiring improvement'),
        if (toImprove.isNotEmpty)
          IconPoints(Icons.priority_high, [
            for (final t in toImprove)
              '${t['topicName']}: latest ${insightPercent(t['latest'])}. ${t['recommendation']}.'
          ])
        else
          AttendanceNote(hasResults
              ? 'No weak or declining topics in published results.'
              : noAnalysis),
      ]),
      if (suggestions.isNotEmpty)
        AttendanceCard(children: [
          AttendanceTitle(
              mine ? 'Suggestions for you' : 'Suggestions for the student'),
          IconPoints(Icons.lightbulb_outline, suggestions),
        ]),
      if (openPlan != null && subjects.isNotEmpty) ...[
        AttendanceButton(
          title: 'Recommend topics or give advice',
          outlined: true,
          onPressed: () => openPlan(
              data['studentId'] as int, '${data['studentName']}'),
        ),
        const SizedBox(height: 10),
      ],
      const AttendanceSection('By subject'),
      if (subjects.isEmpty)
        const AttendanceCard(
            children: [AttendanceNote('No current subjects.')]),
      for (final subject in subjects)
        _SubjectCard(
          key: ValueKey('${data['studentId']}-${subject['courseId']}'),
          subject: subject,
          showActions: viewer == 'tutor',
        ),
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(
          'How this works: fixed rules compare published results, topic results, attendance, overdue assignments and '
          'tutor ratings. A result below ${insightPercent(limits['weak'])} is low, and a change of more than ${num2(limits['trendMargin'])} points '
          'is a trend. Missing marks are never counted as zero, and no future mark is predicted.',
          style: const TextStyle(fontSize: 12, color: attendanceMuted),
        ),
      ),
    ];
  }

  static String _trendMessage(Map trend, bool mine) {
    final who = mine ? 'Your' : "The student's";
    return switch (trend['status']) {
      'Improving' => '$who academic performance is improving.',
      'Declining' =>
        '$who recent assessment performance has declined. Additional revision may help.',
      'Stable' => '$who academic performance is stable.',
      _ =>
        'Not enough assessment history is available to identify a reliable performance trend.',
    };
  }
}

/// Previous and recent average as two bars.
class _TrendDetail extends StatelessWidget {
  const _TrendDetail(this.trend);

  final Map trend;

  @override
  Widget build(BuildContext context) {
    final change = trend['change'];
    if (change is! num) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _bar('Previous', trend['previous']),
        _bar('Recent', trend['recent']),
        AttendanceNote(
            'Change: ${change > 0 ? '+' : ''}${_short(change)} points, from ${_results(trend['resultsUsed'])}.'),
      ],
    );
  }

  Widget _bar(String label, dynamic value) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            SizedBox(
              width: 60,
              child: Text(label,
                  style:
                      const TextStyle(fontSize: 12, color: attendanceMuted)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: LinearProgressIndicator(
                value: ((value as num? ?? 0) / 100).clamp(0.0, 1.0).toDouble(),
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
                color: attendancePrimary,
                backgroundColor: attendanceBorder,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 52,
              child: Text(
                insightPercent(value),
                textAlign: TextAlign.right,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: attendanceText),
              ),
            ),
          ],
        ),
      );
}

class _SubjectCard extends StatefulWidget {
  const _SubjectCard(
      {super.key, required this.subject, required this.showActions});

  final Map<String, dynamic> subject;
  final bool showActions;

  @override
  State<_SubjectCard> createState() => _SubjectCardState();
}

class _SubjectCardState extends State<_SubjectCard>
    with AutomaticKeepAliveClientMixin {
  bool _open = false;

  @override
  bool get wantKeepAlive => _open;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final subject = widget.subject;
    final reasons = texts(subject['reasons']);
    final actions = texts(subject['actions']);
    final topics = rows(subject['topics']);
    final trend = subject['trend'] as Map;
    const heading = TextStyle(
        fontSize: 13, fontWeight: FontWeight.w700, color: attendanceText);

    return AttendanceCard(children: [
      AttendanceTitle('${subject['courseTitle']}'),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        RiskLabel('${subject['risk']}'),
        TrendLabel(trend),
      ]),
      AttendanceNote(
          'Average ${insightPercent(subject['average'])} (${_results(subject['results'])}) · attendance ${insightPercent(subject['attendancePercentage'])}'),
      _TrendDetail(trend),
      if (reasons.isNotEmpty) ...[
        const SizedBox(height: 10),
        const Text('Reasons', style: heading),
        IconPoints(Icons.chevron_right, reasons),
      ],
      if (subject['outlook'] != null)
        AttendanceNote('Estimate: ${subject['outlook']}'),
      if (subject['note'] != null) AttendanceNote('${subject['note']}'),
      if (widget.showActions && actions.isNotEmpty) ...[
        const SizedBox(height: 10),
        const Text('Recommended actions', style: heading),
        IconPoints(Icons.lightbulb_outline, actions),
      ],
      if (topics.isEmpty)
        const AttendanceNote('This subject has no topics yet.')
      else
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(
                foregroundColor: attendancePrimary, padding: EdgeInsets.zero),
            iconAlignment: IconAlignment.end,
            icon: Icon(_open ? Icons.expand_less : Icons.expand_more),
            label: Text(
                _open ? 'Hide topics' : 'Show topics (${topics.length})'),
            onPressed: () {
              setState(() => _open = !_open);
              updateKeepAlive();
            },
          ),
        ),
      if (_open) ...topics.map(_topicRow),
    ]);
  }

  Widget _topicRow(Map<String, dynamic> t) {
    final assessed = (t['assessments'] as num? ?? 0) > 0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: attendanceBorder))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${t['topicName']}',
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: attendanceText)),
                AttendanceNote(assessed
                    ? 'Average ${insightPercent(t['average'])} · latest ${insightPercent(t['latest'])} · ${_results(t['assessments'])}'
                    : 'No results yet'),
                AttendanceNote('${t['recommendation'] ?? ''}'),
                if (t['feedback'] != null)
                  AttendanceNote('Tutor feedback: ${t['feedback']}'),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _label(_topic, '${t['status']}'),
        ],
      ),
    );
  }
}
