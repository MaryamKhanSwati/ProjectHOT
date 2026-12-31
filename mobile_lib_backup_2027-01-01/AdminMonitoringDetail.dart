import 'package:house_of_tutor/AdminPerformance.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AdminApprovedTutor.dart';
import 'package:house_of_tutor/AdminBlockList.dart';
import 'package:house_of_tutor/AdminTutorMonitoring.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

// ====================================================================
// ONE MONITORING CASE  (admin, /api/Admin/monitoring/{id})
// ====================================================================

const _entryTitles = {
  'Started': 'Monitoring started',
  'Note': 'Admin note',
  'Edited': 'Case edited',
  'ProfileChange': 'Tutor changed the profile',
};

const _effects = {
  'Active': 'The tutor keeps working as usual.',
  'UnderReview': 'The tutor keeps working as usual while you investigate.',
  'Suspended':
      "The tutor's account will be blocked. They can sign in only to ask for restoration.",
  'Cleared':
      'This closes the case for good. Your reason is saved as the resolution.',
};

/// Server times of monitoring records are UTC.
String _localDateTime(dynamic value) {
  final text = '${value ?? ''}';
  if (text.isEmpty) return '—';
  final zoned = RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(text);
  final date = DateTime.tryParse(zoned ? text : '${text}Z')?.toLocal();
  if (date == null) return text;
  return '${niceDate(toApiDate(date))}, ${niceTime(toApiTime(date.hour, date.minute))}';
}

/// Runs one save, loads the case again and shows the server's answer.
Future<bool> _save(
  BuildContext context,
  Future<dynamic> Function() request,
  Future<void> Function() onSaved,
) async {
  // The form may be removed by the reload.
  final navigator = Navigator.of(context);
  try {
    final result = await request();
    await onSaved();
    if (navigator.mounted) {
      await showNotice(navigator.context, 'Saved', '${result['message']}');
    }
    return true;
  } catch (error) {
    if (navigator.mounted) {
      await showNotice(navigator.context, 'Not saved', error.toString());
    }
    return false;
  }
}

Widget _body(String text) => Text(text,
    style: const TextStyle(fontSize: 14, color: attendanceText));

class AdminMonitoringDetail extends StatefulWidget {
  const AdminMonitoringDetail({super.key, required this.monitoringId});

  final int monitoringId;

  @override
  State<AdminMonitoringDetail> createState() => _AdminMonitoringDetailState();
}

class _AdminMonitoringDetailState extends State<AdminMonitoringDetail> {
  final _page = GlobalKey<AttendancePageState<Map<String, dynamic>>>();
  String _view = 'Case';
  bool _editing = false;

  int get _id => widget.monitoringId;

  Future<void> _reload() async => _page.currentState?.reload();

  Future<void> _open(Widget page) async {
    await openAttendancePage(context, page);
    await _reload();
  }

  @override
  Widget build(BuildContext context) => AttendancePage<Map<String, dynamic>>(
        key: _page,
        title: 'Monitoring case #$_id',
        load: () => getObject('/api/Admin/monitoring/$_id'),
        builder: (context, item) => [
          AttendanceTabs(
            options: const [
              'Case',
              'Performance',
              'Activity',
              'Feedback',
              'History'
            ],
            value: _view,
            onChanged: (value) => setState(() => _view = value),
          ),
          if (_view == 'Case') ..._case(item),
          if (_view == 'Performance')
            PerformanceView(tutorId: item['tutorId'] as int),
          if (_view == 'Activity')
            _ActivityView(key: const ValueKey('activity'), monitoringId: _id),
          if (_view == 'Feedback')
            _FeedbackView(key: const ValueKey('feedback'), monitoringId: _id),
          if (_view == 'History') ..._history(item),
        ],
      );

  List<Widget> _case(Map<String, dynamic> item) {
    final closed = item['status'] == 'Cleared';
    final tutor = item['tutor'] as Map;
    final flags = texts(item['flags']);
    final others = rows(item['otherCases']);

    return [
      AttendanceCard(children: [
        AttendanceTitle('${tutor['fullName']}'),
        AttendanceNote(
            'Tutor ID ${item['tutorId']} · ${tutor['email']} · ${tutor['phone']}'),
        AttendanceNote([
          tutor['qualification'],
          tutor['teachingMode'],
          tutor['location'],
        ].where((v) => v != null && '$v'.isNotEmpty).join(' · ')),
        monitoringChips([
          MonitoringChip('${item['status']}'),
          MonitoringChip('${item['priority']}',
              label: '${item['priority']} priority'),
          MonitoringChip('${tutor['accountStatus']}',
              label: 'Account ${tutor['accountStatus']}'),
          if (item['endDatePassed'] == true)
            const MonitoringChip('High', label: 'End date passed'),
        ]),
        AttendanceButton(
          title: 'View tutor profile',
          outlined: true,
          onPressed: () =>
              showTutorDetails(context, item['tutorId'] as int),
        ),
        if (tutor['accountStatus'] == 'Blocked')
          AttendanceButton(
            title: 'Open Blocked Tutor to restore',
            outlined: true,
            onPressed: () => _open(const AdminBlockList()),
          ),
      ]),
      if (flags.isNotEmpty)
        AttendanceCard(borderColor: attendanceDanger, children: [
          const AttendanceTitle('Repeated issues'),
          for (final flag in flags) AttendanceNote('• $flag'),
          const AttendanceNote(
              'For your information only. Nothing happens automatically.'),
        ]),
      AttendanceCard(children: [
        AttendanceTitle('${item['reason']}'),
        AttendanceNote(
            'From ${niceDate('${item['startDate']}')}${item['endDate'] != null ? ' to ${niceDate('${item['endDate']}')}' : ', no end date'}'),
        AttendanceNote(
            'Started by ${item['startedBy']} (ID ${item['startedByUserId']})'),
        if (!_editing) ...[
          const SizedBox(height: 8),
          _body('${item['description']}'),
        ],
        if (closed) ...[
          const AttendanceSection('Resolution'),
          _body('${item['resolution'] ?? ''}'),
          AttendanceNote(_localDateTime(item['resolvedAt'])),
        ] else ...[
          if (_editing) ...[
            const SizedBox(height: 10),
            _EditForm(
              key: const ValueKey('edit'),
              item: item,
              onSaved: () async {
                setState(() => _editing = false);
                await _reload();
              },
            ),
          ],
          AttendanceButton(
            title: _editing ? 'Close' : 'Edit case',
            outlined: true,
            onPressed: () => setState(() => _editing = !_editing),
          ),
        ],
      ]),
      if (!closed)
        _StatusForm(
            key: const ValueKey('status'), item: item, onSaved: _reload),
      const AttendanceSection('Other monitoring cases'),
      if (others.isEmpty)
        const AttendanceEmpty('No other cases for this tutor.'),
      for (final c in others)
        AttendanceCard(
          onTap: () => _open(AdminMonitoringDetail(
              monitoringId: c['monitoringId'] as int)),
          children: [
            AttendanceTitle('${c['reason']}'),
            AttendanceNote(
                'Case #${c['monitoringId']} · from ${niceDate('${c['startDate']}')}'),
            monitoringChips([MonitoringChip('${c['status']}')]),
            if (c['resolution'] != null)
              AttendanceNote('Resolution: ${c['resolution']}'),
          ],
        ),
    ];
  }

  List<Widget> _history(Map<String, dynamic> item) => [
        _NoteForm(
            key: const ValueKey('note'), monitoringId: _id, onSaved: _reload),
        for (final h in rows(item['history']))
          AttendanceCard(children: [
            AttendanceTitle(h['entryType'] == 'StatusChange'
                ? '${monitoringStatusLabel(h['previousStatus'])} → ${monitoringStatusLabel(h['newStatus'])}'
                : _entryTitles[h['entryType']] ?? '${h['entryType']}'),
            _body('${h['details']}'),
            AttendanceNote(
                '${h['changedByRole']} ${h['changedBy']} · ${_localDateTime(h['createdAt'])}'),
          ]),
      ];
}

class _StatusForm extends StatefulWidget {
  const _StatusForm({super.key, required this.item, required this.onSaved});

  final Map<String, dynamic> item;
  final Future<void> Function() onSaved;

  @override
  State<_StatusForm> createState() => _StatusFormState();
}

class _StatusFormState extends State<_StatusForm>
    with AutomaticKeepAliveClientMixin {
  final _reason = TextEditingController();
  String? _status;
  bool _notify = false;
  bool _busy = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final status = _status;
    if (status == null) {
      await showNotice(context, 'Status needed', 'Select the new status.');
      return;
    }
    if (_reason.text.trim().isEmpty) {
      await showNotice(
          context, 'Reason needed', 'Write why the status is changing.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Change to ${monitoringStatusLabel(status)}?'),
        content: Text(_effects[status]!),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(
                foregroundColor:
                    status == 'Suspended' ? attendanceDanger : null),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Change status'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    final saved = await _save(
      context,
      () => AcademicService.put(
          '/api/Admin/monitoring/${widget.item['monitoringId']}/status', {
        'status': status,
        'reason': _reason.text.trim(),
        'notifyTutor': _notify,
      }),
      widget.onSaved,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (saved) {
        _status = null;
        _reason.clear();
        _notify = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AttendanceCard(children: [
      const AttendanceTitle('Update status'),
      const SizedBox(height: 10),
      AttendanceDropdown<String>(
        label: 'New status',
        placeholder: 'Select a status',
        selected: [?_status],
        onChanged: (v) => setState(() => _status = v.first),
        options: [
          for (final s in monitoringStatuses)
            if (s.value != widget.item['status']) s,
        ],
      ),
      if (_status != null) ...[
        AttendanceNote(_effects[_status]!),
        const SizedBox(height: 10),
      ],
      TextField(
        controller: _reason,
        minLines: 2,
        maxLines: 6,
        maxLength: 2000,
        decoration:
            attendanceInput(_status == 'Cleared' ? 'Resolution' : 'Reason'),
      ),
      NotifySwitch(
          value: _notify, onChanged: (v) => setState(() => _notify = v)),
      AttendanceButton(
        title: 'Change status',
        busy: _busy,
        danger: _status == 'Suspended',
        onPressed: _confirm,
      ),
    ]);
  }
}

class _EditForm extends StatefulWidget {
  const _EditForm({super.key, required this.item, required this.onSaved});

  final Map<String, dynamic> item;
  final Future<void> Function() onSaved;

  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm>
    with AutomaticKeepAliveClientMixin {
  late final _description =
      TextEditingController(text: '${widget.item['description']}');
  late String _priority = '${widget.item['priority']}';
  late String? _endDate = widget.item['endDate'] as String?;
  bool _busy = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    await _save(
      context,
      () => AcademicService.put(
          '/api/Admin/monitoring/${widget.item['monitoringId']}', {
        'description': _description.text.trim(),
        'priority': _priority,
        'endDate': _endDate,
      }),
      widget.onSaved,
    );
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _description,
          minLines: 3,
          maxLines: 8,
          maxLength: 2000,
          decoration: attendanceInput('Description'),
        ),
        const SizedBox(height: 12),
        AttendanceDropdown<String>(
          label: 'Priority',
          placeholder: '',
          selected: [_priority],
          onChanged: (v) => setState(() => _priority = v.first),
          options: monitoringPriorities,
        ),
        FeatureDateField(
          label: 'End date (optional)',
          value: _endDate,
          onChanged: (v) => setState(() => _endDate = v),
        ),
        if (_endDate != null)
          AttendanceButton(
            title: 'Remove end date',
            outlined: true,
            onPressed: () => setState(() => _endDate = null),
          ),
        AttendanceButton(
            title: 'Save changes', busy: _busy, onPressed: _submit),
      ],
    );
  }
}

class _NoteForm extends StatefulWidget {
  const _NoteForm(
      {super.key, required this.monitoringId, required this.onSaved});

  final int monitoringId;
  final Future<void> Function() onSaved;

  @override
  State<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends State<_NoteForm>
    with AutomaticKeepAliveClientMixin {
  final _note = TextEditingController();
  bool _busy = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_note.text.trim().isEmpty) {
      await showNotice(context, 'Note needed', 'Write the note first.');
      return;
    }
    setState(() => _busy = true);
    final saved = await _save(
      context,
      () => AcademicService.post(
          '/api/Admin/monitoring/${widget.monitoringId}/notes',
          {'note': _note.text.trim()}),
      widget.onSaved,
    );
    if (!mounted) return;
    if (saved) _note.clear();
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AttendanceCard(children: [
      TextField(
        controller: _note,
        minLines: 2,
        maxLines: 6,
        maxLength: 2000,
        decoration: attendanceInput('Internal note').copyWith(
            hintText: 'Only Admins can read this',
            floatingLabelBehavior: FloatingLabelBehavior.always),
      ),
      AttendanceButton(title: 'Add note', busy: _busy, onPressed: _add),
    ]);
  }
}

class _ActivityView extends StatefulWidget {
  const _ActivityView({super.key, required this.monitoringId});

  final int monitoringId;

  @override
  State<_ActivityView> createState() => _ActivityViewState();
}

class _ActivityViewState extends State<_ActivityView> {
  static const _periods = ['During this case', 'All time'];

  String _category = '';
  String _period = _periods.first;

  @override
  Widget build(BuildContext context) => LoadSection<Map<String, dynamic>>(
        loadKey: '$_category|$_period',
        load: () => getObject(
            '/api/Admin/monitoring/${widget.monitoringId}/activity'
            '?category=${Uri.encodeQueryComponent(_category)}'
            '&all=${_period == 'All time'}'),
        builder: (context, data, error, loading, reload) {
          final items = rows(data?['items']);
          final total = data?['total'] as int? ?? 0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AttendanceTabs(
                options: _periods,
                value: _period,
                onChanged: (value) => setState(() => _period = value),
              ),
              AttendanceDropdown<String>(
                label: 'Activity',
                placeholder: '',
                selected: [_category],
                onChanged: (v) => setState(() => _category = v.first),
                options: [
                  const AttendanceOption('', 'All'),
                  for (final c in texts(data?['categories']))
                    AttendanceOption(c, c),
                ],
              ),
              if (error != null)
                LoadError(error, onRetry: reload)
              else if (data == null)
                const AttendanceEmpty('Loading...')
              else ...[
                AttendanceNote(
                    '$total record(s)${total > items.length ? ', newest ${items.length} shown' : ''}'),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  const AttendanceEmpty('No activity recorded.'),
                for (final a in items) _activityCard(a),
              ],
            ],
          );
        },
      );

  Widget _activityCard(Map<String, dynamic> a) {
    final when = _localDateTime(a['at']);
    return AttendanceCard(
      borderColor:
          a['attention'] == true ? attendanceDanger : attendanceBorder,
      children: [
        AttendanceTitle('${a['title']}'),
        AttendanceNote('${a['details']}'),
        AttendanceNote(
            '${a['category']} · ${a['dateOnly'] == true ? 'Class of ${when.split(',').first}' : when}'),
      ],
    );
  }
}

class _FeedbackView extends StatelessWidget {
  const _FeedbackView({super.key, required this.monitoringId});

  final int monitoringId;

  @override
  Widget build(BuildContext context) => LoadSection<Map<String, dynamic>>(
        load: () => getObject(
            '/api/Admin/monitoring/$monitoringId/feedback-complaints'),
        builder: (context, data, error, loading, reload) {
          if (error != null) return LoadError(error, onRetry: reload);
          if (data == null) return const AttendanceEmpty('Loading...');
          final complaints = rows(data['complaints']);
          final feedback = rows(data['feedback']);
          final average = data['averageRating'];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AttendanceSection('Complaints (${complaints.length})'),
              if (complaints.isEmpty)
                const AttendanceEmpty('No complaints about this tutor.'),
              for (final c in complaints)
                AttendanceCard(children: [
                  AttendanceTitle('${c['reason']}'),
                  AttendanceNote(
                      '#${c['complaintId']} · ${c['complainantRole']} ${c['complainantName']} · ${_localDateTime(c['createdAt'])}'),
                  AttendanceNote(c['withdrawn'] == true
                      ? 'Withdrawn by user'
                      : monitoringStatusLabel(c['status'])),
                  const SizedBox(height: 6),
                  _body('${c['description']}'),
                  if ((c['adminResponse'] ?? '') != '')
                    AttendanceNote('Admin response: ${c['adminResponse']}'),
                ]),
              AttendanceSection(
                  'Student feedback (${feedback.length})${average == null ? '' : ' · average ${num2(average)} of 5'}'),
              if (feedback.isEmpty)
                const AttendanceEmpty('No feedback for this tutor.'),
              for (final f in feedback)
                AttendanceCard(children: [
                  AttendanceTitle('${f['rating']} of 5 · ${f['studentName']}'),
                  AttendanceNote(
                      '${f['courseName']} · ${_localDateTime(f['feedbackDate'])}'),
                  const SizedBox(height: 6),
                  _body('${f['comment'] ?? ''}'),
                ]),
            ],
          );
        },
      );
}
