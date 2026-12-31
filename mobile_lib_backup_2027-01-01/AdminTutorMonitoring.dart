import 'package:house_of_tutor/AdminPerformance.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:house_of_tutor/CourseRestrictions.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AdminMonitoringDetail.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

// ====================================================================
// TUTOR MONITORING AND SUPERVISION  (admin, /api/Admin/monitoring)
// ====================================================================

const monitoringPriorities = [
  AttendanceOption('Low', 'Low'),
  AttendanceOption('Medium', 'Medium'),
  AttendanceOption('High', 'High'),
];

const monitoringStatuses = [
  AttendanceOption('Active', 'Active'),
  AttendanceOption('UnderReview', 'Under Review'),
  AttendanceOption('Suspended', 'Suspended'),
  AttendanceOption('Cleared', 'Cleared'),
];

const _filters = [
  AttendanceOption('', 'Open cases'),
  ...monitoringStatuses,
  AttendanceOption('All', 'All cases'),
];

const _tints = {
  'Active': attendancePrimary,
  'UnderReview': featureAmber,
  'Suspended': attendanceDanger,
  'Cleared': featureSuccess,
  'High': attendanceDanger,
  'Medium': featureAmber,
  'Low': attendanceMuted,
  'Blocked': attendanceDanger,
};

String monitoringStatusLabel(dynamic status) {
  for (final s in monitoringStatuses) {
    if (s.value == status) return s.label;
  }
  return '${status ?? ''}';
}

class MonitoringChip extends StatelessWidget {
  const MonitoringChip(this.value, {super.key, this.label});

  final String value;
  final String? label;

  @override
  Widget build(BuildContext context) => OutlinedLabel(
        label ?? monitoringStatusLabel(value),
        color: _tints[value] ?? attendanceMuted,
      );
}

/// A row of chips with the usual spacing.
Widget monitoringChips(List<Widget> chips) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 6, runSpacing: 6, children: chips),
    );

class NotifySwitch extends StatelessWidget {
  const NotifySwitch(
      {super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: Colors.white,
        activeTrackColor: attendancePrimary,
        title: const Text('Notify tutor',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: attendanceText)),
        subtitle: const AttendanceNote(
            'The tutor never sees the reason, description or notes.'),
        value: value,
        onChanged: onChanged,
      );
}

class AdminTutorMonitoring extends StatefulWidget {
  const AdminTutorMonitoring({super.key, this.initialView});

  /// "Restrictions" opens that tab, as a notification does.
  final String? initialView;

  @override
  State<AdminTutorMonitoring> createState() => _AdminTutorMonitoringState();
}

class _AdminTutorMonitoringState extends State<AdminTutorMonitoring> {
  static const _views = [
    'Monitored',
    'All tutors',
    'Reports',
    'Restrictions',
    'Rules'
  ];

  final _text = TextEditingController();
  Timer? _timer;
  late String _view = widget.initialView ?? 'Monitored';

  /// The first two tabs share the search box and one list.
  bool get _showsCases => _view == 'Monitored' || _view == 'All tutors';
  String _status = '';
  String _search = '';
  int? _startFor;
  int _refresh = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  // Search when typing stops, not on every letter.
  void _typed(String value) {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _search = value.trim());
    });
  }

  Future<void> _open(int monitoringId) async {
    await openAttendancePage(
        context, AdminMonitoringDetail(monitoringId: monitoringId));
    if (mounted) setState(() => _refresh++);
  }

  Future<(String, dynamic)> _load() async {
    final view = _view;
    final q = Uri.encodeQueryComponent(_search);
    final data = await AcademicService.get(view == 'Monitored'
        ? '/api/Admin/monitoring?status=$_status&search=$q'
        : '/api/Admin/monitoring/tutors?search=$q');
    return (view, data);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: attendanceBackground,
        appBar: attendanceAppBar('Tutor Monitoring'),
        body: SafeArea(
          child: RefreshIndicator(
            color: attendancePrimary,
            onRefresh: () async => setState(() => _refresh++),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 40),
              children: [
                AttendanceTabs(
                  options: _views,
                  value: _view,
                  onChanged: (value) => setState(() => _view = value),
                ),
                if (_view == 'Restrictions')
                  RestrictionList(refreshKey: _refresh),
                if (_view == 'Reports')
                  AdminReports(key: ValueKey('reports-$_refresh')),
                if (_view == 'Rules') ...const [
                  RestrictionRules(),
                  PerformanceRules(),
                ],
                if (_showsCases)
                  Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: _text,
                    autocorrect: false,
                    onChanged: _typed,
                    decoration: attendanceInput('').copyWith(
                        labelText: null,
                        hintText: 'Search by tutor name or ID',
                        prefixIcon: const Icon(Icons.search)),
                  ),
                ),
                if (_view == 'Monitored')
                  AttendanceDropdown<String>(
                    label: 'Status',
                    placeholder: '',
                    selected: [_status],
                    onChanged: (v) => setState(() => _status = v.first),
                    options: _filters,
                  ),
                if (_showsCases)
                  LoadSection<(String, dynamic)>(
                  key: const ValueKey('monitoring-results'),
                  loadKey: '$_view|$_status|$_search|$_refresh',
                  load: _load,
                  builder: (context, data, error, loading, reload) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (error != null) LoadError(error, onRetry: reload),
                      // Data of the other tab has another shape.
                      if (data == null || data.$1 != _view)
                        if (loading)
                          const AttendanceEmpty('Loading...')
                        else
                          const SizedBox.shrink()
                      else if (_view == 'Monitored')
                        ..._cases(rows(data.$2))
                      else
                        ..._tutors(data.$2 as Map),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  List<Widget> _cases(List<Map<String, dynamic>> cases) => [
        if (cases.isEmpty)
          const AttendanceEmpty('No monitoring cases found.'),
        for (final m in cases)
          AttendanceCard(
            onTap: () => _open(m['monitoringId'] as int),
            children: [
              AttendanceTitle('${m['tutorName']}'),
              AttendanceNote(
                  'Tutor ID ${m['tutorId']} · Case #${m['monitoringId']} · since ${niceDate('${m['startDate']}')}'),
              monitoringChips([
                MonitoringChip('${m['status']}'),
                MonitoringChip('${m['priority']}',
                    label: '${m['priority']} priority'),
                if (m['accountStatus'] != 'Active')
                  MonitoringChip('${m['accountStatus']}',
                      label: 'Account ${m['accountStatus']}'),
                if (m['endDatePassed'] == true)
                  const MonitoringChip('High', label: 'End date passed'),
              ]),
              AttendanceSection('${m['reason']}'),
              Text('${m['description']}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13, color: attendanceMuted)),
              AttendanceNote(
                  '${m['complaintCount']} complaint(s) · ${m['averageRating'] == null ? 'no ratings' : 'rated ${num2(m['averageRating'])} of 5'}'),
            ],
          ),
      ];

  List<Widget> _tutors(Map data) {
    final tutors = rows(data['tutors']);
    return [
      if (tutors.isEmpty) const AttendanceEmpty('No tutors found.'),
      for (final t in tutors)
        AttendanceCard(
          key: ValueKey('tutor-${t['tutorId']}'),
          children: [
            AttendanceTitle('${t['fullName']}'),
            AttendanceNote('Tutor ID ${t['tutorId']} · ${t['email']}'),
            AttendanceNote(
                '${t['teachingMode'] ?? 'Teaching mode not set'} · ${t['totalCases']} monitoring case(s) so far'),
            monitoringChips([
              MonitoringChip('${t['accountStatus']}',
                  label: 'Account ${t['accountStatus']}'),
              if (t['openCase'] != null)
                MonitoringChip('${t['openCase']['status']}',
                    label:
                        'Monitoring: ${monitoringStatusLabel(t['openCase']['status'])}'),
            ]),
            AttendanceButton(
              title: 'Performance',
              outlined: true,
              onPressed: () => openAttendancePage(context,
                  AdminTutorPerformance(tutorId: t['tutorId'] as int)),
            ),
            if (t['openCase'] != null)
              AttendanceButton(
                title: 'Open case',
                outlined: true,
                onPressed: () =>
                    _open(t['openCase']['monitoringId'] as int),
              )
            else if (_startFor == t['tutorId'])
              _StartForm(
                tutorId: t['tutorId'] as int,
                reasons: texts(data['reasons']),
                onCancel: () => setState(() => _startFor = null),
                onDone: (id) {
                  setState(() => _startFor = null);
                  _open(id);
                },
              )
            else
              AttendanceButton(
                title: 'Place under monitoring',
                outlined: true,
                onPressed: () =>
                    setState(() => _startFor = t['tutorId'] as int),
              ),
          ],
        ),
    ];
  }
}

class _StartForm extends StatefulWidget {
  const _StartForm({
    required this.tutorId,
    required this.reasons,
    required this.onDone,
    required this.onCancel,
  });

  final int tutorId;
  final List<String> reasons;
  final ValueChanged<int> onDone;
  final VoidCallback onCancel;

  @override
  State<_StartForm> createState() => _StartFormState();
}

class _StartFormState extends State<_StartForm>
    with AutomaticKeepAliveClientMixin {
  final _description = TextEditingController();
  String? _reason;
  String _priority = 'Medium';
  String _startDate = toApiDate(DateTime.now());
  String? _endDate;
  bool _notify = false;
  bool _busy = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_reason == null) {
      await showNotice(
          context, 'Reason needed', 'Select why this tutor is being monitored.');
      return;
    }
    final description = _description.text.trim();
    if (description.isEmpty) {
      await showNotice(context, 'Description needed', 'Describe the issue.');
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await AcademicService.post('/api/Admin/monitoring', {
        'reason': _reason,
        'description': description,
        'priority': _priority,
        'startDate': _startDate,
        'endDate': _endDate,
        'notifyTutor': _notify,
        'tutorId': widget.tutorId,
      });
      if (mounted) widget.onDone(result['monitoringId'] as int);
    } catch (error) {
      if (mounted) {
        await showNotice(context, 'Not started', error.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AttendanceSection('Start monitoring'),
        AttendanceDropdown<String>(
          label: 'Reason',
          placeholder: 'Select a reason',
          selected: [?_reason],
          onChanged: (v) => setState(() => _reason = v.first),
          options: [
            for (final reason in widget.reasons)
              AttendanceOption(reason, reason),
          ],
        ),
        TextField(
          controller: _description,
          minLines: 3,
          maxLines: 6,
          maxLength: 2000,
          decoration: attendanceInput('Description').copyWith(
              hintText: 'What happened?',
              floatingLabelBehavior: FloatingLabelBehavior.always),
        ),
        const SizedBox(height: 12),
        AttendanceDropdown<String>(
          label: 'Priority',
          placeholder: '',
          selected: [_priority],
          onChanged: (v) => setState(() => _priority = v.first),
          options: monitoringPriorities,
        ),
        Row(children: [
          Expanded(
            child: FeatureDateField(
              label: 'Start date',
              value: _startDate,
              lastDate: DateTime.now(),
              onChanged: (v) => setState(() => _startDate = v),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FeatureDateField(
              label: 'End date (optional)',
              value: _endDate,
              onChanged: (v) => setState(() => _endDate = v),
            ),
          ),
        ]),
        if (_endDate != null)
          AttendanceButton(
            title: 'Remove end date',
            outlined: true,
            onPressed: () => setState(() => _endDate = null),
          ),
        NotifySwitch(
            value: _notify, onChanged: (v) => setState(() => _notify = v)),
        const AttendanceNote('Monitoring does not block or limit the tutor.'),
        AttendanceButton(
            title: 'Start monitoring', busy: _busy, onPressed: _start),
        AttendanceButton(
          title: 'Cancel',
          outlined: true,
          onPressed: _busy ? null : widget.onCancel,
        ),
      ],
    );
  }
}
