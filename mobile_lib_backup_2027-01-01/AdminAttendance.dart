import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

typedef _Data = ({String view, Map<String, dynamic> data, Map<String, dynamic> options});

/// Every attendance record, the rejected ones Admin has to settle, and totals.
class AdminAttendance extends StatefulWidget {
  const AdminAttendance({super.key});

  @override
  State<AdminAttendance> createState() => _AdminAttendanceState();
}

class _AdminAttendanceState extends State<AdminAttendance> {
  static const _views = ['Records', 'To settle', 'Summary'];
  static const _periods = ['Day', 'Week', 'Month'];
  static const _statuses = {
    '': 'All',
    'present': 'Both present',
    'studentAbsent': 'Student absent',
    'tutorAbsent': 'Tutor absent',
    'pending': 'Waiting for student',
    'rejected': 'Rejected',
    'accepted': 'Accepted',
  };

  final _page = GlobalKey<AttendancePageState<_Data>>();
  String _view = _views.first;
  String _period = _periods.first;
  bool _showFilters = false;
  DateTime? _from;
  DateTime? _to;
  int? _tutorId;
  int? _studentId;
  int? _courseId;
  String _status = '';

  String get _query => Uri(queryParameters: {
        if (_from != null) 'from': toApiDate(_from!),
        if (_to != null) 'to': toApiDate(_to!),
        if (_tutorId != null) 'tutorId': '$_tutorId',
        if (_studentId != null) 'studentId': '$_studentId',
        if (_courseId != null) 'courseId': '$_courseId',
        if (_status.isNotEmpty) 'status': _status,
      }).query;

  Future<_Data> _load() async {
    final view = _view;
    // "To settle" lists every rejected record, whatever the filters are.
    final path = switch (view) {
      'Summary' => '/api/AdminAttendance/summary?$_query',
      'To settle' => '/api/AdminAttendance/records?status=rejected',
      _ => '/api/AdminAttendance/records?groupBy=${_period.toLowerCase()}&$_query',
    };
    final results = await Future.wait([
      AcademicService.get(path),
      AcademicService.get('/api/AdminAttendance/options'),
    ]);
    return (
      view: view,
      data: Map<String, dynamic>.from(results[0] as Map),
      options: Map<String, dynamic>.from(results[1] as Map),
    );
  }

  void _change(VoidCallback change) {
    setState(change);
    _page.currentState?.reload();
  }

  Future<void> _pickDate({required bool from}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (from ? _from : _to) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 1, 12, 31),
    );
    if (picked != null && mounted) _change(() => from ? _from = picked : _to = picked);
  }

  Future<void> _export(String format) async {
    final query = _query.isEmpty ? '' : '&$_query';
    await academicAction(
      context,
      () => AcademicService.download(
          '/api/AdminAttendance/report?format=$format$query', 'attendance.$format'),
      success: 'Report ready.',
    );
  }

  String _counts(Map t) =>
      '${t['total']} record(s) · ${t['present']} both present · '
      '${t['studentAbsent']} student absent · ${t['tutorAbsent']} tutor absent';

  Widget _picker(String label, dynamic list, int? value, ValueChanged<int?> onPicked) =>
      AttendanceDropdown<int?>(
        label: label,
        placeholder: 'All',
        selected: [value],
        onChanged: (ids) => _change(() => onPicked(ids.first)),
        options: [
          const AttendanceOption(null, 'All'),
          for (final item in rows(list))
            AttendanceOption(item['id'] as int, '${item['name']}'),
        ],
      );

  List<Widget> _filters(Map<String, dynamic> options) => [
        AttendanceButton(
          title: _showFilters ? 'Hide filters' : 'Filters and dates',
          outlined: true,
          onPressed: () => setState(() => _showFilters = !_showFilters),
        ),
        if (_showFilters) ...[
          AttendanceButton(
            title: _from == null ? 'From: any date' : 'From: ${niceDate(toApiDate(_from!))}',
            outlined: true,
            onPressed: () => _pickDate(from: true),
          ),
          AttendanceButton(
            title: _to == null ? 'To: any date' : 'To: ${niceDate(toApiDate(_to!))}',
            outlined: true,
            onPressed: () => _pickDate(from: false),
          ),
          _picker('Tutor', options['tutors'], _tutorId, (id) => _tutorId = id),
          _picker('Student', options['students'], _studentId, (id) => _studentId = id),
          _picker('Course', options['courses'], _courseId, (id) => _courseId = id),
          AttendanceDropdown<String>(
            label: 'Status',
            placeholder: 'All',
            selected: [_status],
            onChanged: (values) => _change(() => _status = values.first),
            options: [
              for (final e in _statuses.entries) AttendanceOption(e.key, e.value),
            ],
          ),
          AttendanceButton(
            title: 'Clear filters',
            outlined: true,
            onPressed: () => _change(() {
              _from = _to = null;
              _tutorId = _studentId = _courseId = null;
              _status = '';
            }),
          ),
        ],
        AttendanceButton(
            title: 'Export PDF', outlined: true, onPressed: () => _export('pdf')),
        AttendanceButton(
            title: 'Export Excel', outlined: true, onPressed: () => _export('xlsx')),
      ];

  List<Widget> _people(String title, dynamic list) => [
        AttendanceSection(title),
        if (rows(list).isEmpty) const AttendanceEmpty('No attendance.'),
        for (final p in rows(list))
          AttendanceCard(children: [
            AttendanceTitle('${p['name']}'),
            AttendanceNote(
                '${p['classes']} class(es) · ${p['absent']} absent · ${p['attendancePercentage']}% attendance'),
            AttendanceNote('${p['makeupsOwed']} make-up(s) owed'),
          ]),
      ];

  List<Widget> _records(_Data data) {
    final settling = data.view == 'To settle';
    final groups = [
      for (final group in rows(data.data['groups']))
        (
          group: group,
          records: [
            for (final r in rows(group['records']))
              if (!settling || r['needsDecision'] == true) r
          ],
        )
    ].where((g) => g.records.isNotEmpty).toList();

    return [
      if (!settling) ...[
        AttendanceTabs(
          options: _periods,
          value: _period,
          onChanged: (period) => _change(() => _period = period),
        ),
        AttendanceNote(_counts(data.data['totals'] as Map)),
      ],
      if (groups.isEmpty)
        AttendanceEmpty(settling ? 'Nothing to settle.' : 'No records.'),
      for (final g in groups) ...[
        AttendanceSection('${g.group['label']}'),
        if (!settling) AttendanceNote(_counts(g.group['totals'] as Map)),
        for (final r in g.records)
          _Record(
            key: ValueKey('${r['kind']}-${r['attendanceId']}'),
            record: r,
            onSaved: () => _page.currentState?.reload(),
          ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => AttendancePage<_Data>(
        key: _page,
        title: 'Attendance',
        load: _load,
        builder: (context, data) => [
          AttendanceTabs(
            options: _views,
            value: _view,
            onChanged: (view) => _change(() => _view = view),
          ),
          if (_view != 'To settle') ..._filters(data.options),
          // The data of the previous tab has another shape while the new one loads.
          if (data.view == _view)
            if (_view == 'Summary') ...[
              ..._people('Tutors', data.data['tutors']),
              ..._people('Students', data.data['students']),
            ] else
              ..._records(data),
        ],
      );
}

/// One attendance record, which Admin can settle or correct.
class _Record extends StatefulWidget {
  const _Record({super.key, required this.record, required this.onSaved});

  final Map<String, dynamic> record;
  final VoidCallback onSaved;

  @override
  State<_Record> createState() => _RecordState();
}

class _RecordState extends State<_Record> {
  final _note = TextEditingController();
  late String _tutor = '${widget.record['tutorStatus']}';
  late String _student = '${widget.record['studentStatus']}';
  bool _open = false;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send(String action, Map<String, Object> body) async {
    final note = _note.text.trim();
    if (note.length < 5) {
      return showAttendanceMessage(context, 'Write at least 5 characters saying why.',
          error: true);
    }
    setState(() => _busy = true);
    final r = widget.record;
    final ok = await academicAction(
      context,
      () => AcademicService.put(
          '/api/AdminAttendance/$action/${r['kind']}/${r['attendanceId']}',
          {...body, 'note': note}),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _open = false;
    });
    if (ok) widget.onSaved();
  }

  Widget _choice(String label, List<String> options, String value,
          ValueChanged<String> onPicked) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AttendanceNote(label),
        Wrap(spacing: 8, children: [
          for (final option in options)
            ChoiceChip(
              label: Text(option),
              selected: option == value,
              onSelected: (_) => setState(() => onPicked(option)),
            ),
        ]),
      ]);

  @override
  Widget build(BuildContext context) {
    final r = widget.record;
    return AttendanceCard(children: [
      AttendanceTitle('${r['courseTitle']}'),
      AttendanceNote('Tutor: ${r['tutorName']} · Student: ${r['studentName']}'),
      AttendanceNote(
          '${niceDate('${r['classDate']}')}, ${niceTimeRange('${r['startTime']}', '${r['endTime']}')} · ${r['kind']}'),
      AttendanceNote(
          'Tutor: ${r['tutorStatus']} · Student: ${r['studentStatus']} · ${r['verificationStatus']}'),
      if (r['rejectionReason'] != null)
        AttendanceNote('Student\'s reason: ${r['rejectionReason']}'),
      if (r['adminNote'] != null) AttendanceNote('Admin note: ${r['adminNote']}'),
      AttendanceButton(
        title: _open ? 'Close' : 'Settle or correct',
        outlined: true,
        onPressed: () => setState(() => _open = !_open),
      ),
      if (_open) ...[
        TextField(
          controller: _note,
          maxLength: 500,
          decoration: attendanceInput('Note (why)'),
        ),
        if (r['verificationStatus'] != 'Accepted') ...[
          AttendanceButton(
            title: 'Keep record',
            busy: _busy,
            onPressed: () => _send('decide', {'accept': true}),
          ),
          AttendanceButton(
            title: 'Uphold rejection',
            outlined: true,
            danger: true,
            onPressed: _busy ? null : () => _send('decide', {'accept': false}),
          ),
        ],
        const AttendanceSection('Or correct it'),
        _choice('Tutor', const ['Present', 'Absent'], _tutor, (v) => _tutor = v),
        _choice('Student', attendanceStatuses, _student, (v) => _student = v),
        if (r['kind'] != 'individual')
          const AttendanceNote('The tutor\'s attendance applies to the whole class.'),
        AttendanceButton(
          title: 'Save correction',
          busy: _busy,
          onPressed: () =>
              _send('correct', {'tutorStatus': _tutor, 'studentStatus': _student}),
        ),
      ],
    ]);
  }
}
