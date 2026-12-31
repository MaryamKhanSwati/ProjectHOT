import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart' show confirmAcademic;
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/CourseRestrictionCards.dart' show untilText;
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart' show niceDate;

// The Restrictions and Rules tabs of Tutor Monitoring. A restriction covers one
// course of a tutor, never the account.

/// 0 means "until the Admin restores it".
const List<AttendanceOption<int>> _durations = [
  AttendanceOption(7, '7 days'),
  AttendanceOption(15, '15 days'),
  AttendanceOption(30, '30 days'),
  AttendanceOption(0, 'Until restored'),
];

String _day(dynamic value) {
  final date = DateTime.tryParse('${value ?? ''}')?.toLocal();
  return date == null ? '' : niceDate(date.toIso8601String().substring(0, 10));
}

List<Map<String, dynamic>> _maps(dynamic value) => value is List
    ? [for (final item in value) Map<String, dynamic>.from(item as Map)]
    : const [];

Widget _input(String label, TextEditingController controller,
        {bool multiline = false, int? maxLength, bool number = false}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        minLines: multiline ? 3 : 1,
        maxLines: multiline ? 5 : 1,
        maxLength: maxLength,
        keyboardType:
            number ? const TextInputType.numberWithOptions(decimal: true) : null,
        decoration: attendanceInput(label),
      ),
    );

/// Sends one change and shows the server's answer. True when it was saved.
Future<bool> _send(
    BuildContext context, Future<dynamic> Function() action) async {
  try {
    final result = await action();
    if (context.mounted) {
      await showNotice(
          context, 'Done', '${result is Map ? result['message'] : 'Saved.'}');
    }
    return true;
  } catch (error) {
    if (context.mounted) await showNotice(context, 'Not saved', '$error');
    return false;
  }
}

Widget _problem(String? error, bool loading, VoidCallback reload) {
  if (error != null) return LoadError(error, onRetry: reload);
  return loading ? const AttendanceEmpty('Loading...') : const SizedBox.shrink();
}

class RestrictionList extends StatefulWidget {
  const RestrictionList({super.key, this.refreshKey = 0});

  /// The list is loaded again when this changes.
  final int refreshKey;

  @override
  State<RestrictionList> createState() => _RestrictionListState();
}

class _RestrictionListState extends State<RestrictionList> {
  String _status = 'Active';
  int? _open;
  bool _adding = false;
  int _changes = 0;

  void _changed() => setState(() => _changes++);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AttendanceButton(
            title: _adding ? 'Cancel' : "Restrict a tutor's course",
            outlined: true,
            onPressed: () => setState(() => _adding = !_adding),
          ),
          const SizedBox(height: 10),
          if (_adding)
            _NewRestriction(onDone: () {
              setState(() => _adding = false);
              _changed();
            }),
          AttendanceTabs(
            options: const ['Active', 'Expired', 'Restored', 'All'],
            value: _status,
            onChanged: (value) => setState(() => _status = value),
          ),
          LoadSection<List<Map<String, dynamic>>>(
            loadKey: '$_status|$_changes|${widget.refreshKey}',
            load: () async => _maps(await AcademicService.get(
                '/api/Admin/restrictions?status=$_status')),
            builder: (context, data, error, loading, reload) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _problem(error, loading && data == null, reload),
                if (data != null && data.isEmpty)
                  const AttendanceEmpty('No course restrictions found.'),
                for (final r in data ?? const <Map<String, dynamic>>[])
                  _card(r),
              ],
            ),
          ),
        ],
      );

  Widget _card(Map<String, dynamic> r) {
    final id = r['restrictionId'] as int;
    final until =
        r['endedAt'] != null ? 'to ${_day(r['endedAt'])}' : untilText(r['endAt']);
    final average = r['averageRating'] == null
        ? 'No ratings'
        : 'Average ${r['averageRating']} of 5';
    return AttendanceCard(children: [
      AttendanceTitle('${r['tutorName']} · ${r['courseName']}'),
      AttendanceNote(
          '${r['status']} · ${r['type']} · from ${_day(r['startAt'])} $until'),
      AttendanceNote('$average · ${r['ratingCount']} rating(s) · '
          '${r['complaintCount']} upheld complaint(s)'),
      AttendanceNote('Reason: ${r['reason']}'),
      if (r['requestStatus'] == 'Pending')
        const AttendanceNote('Restoration requested.'),
      AttendanceButton(
        title: _open == id ? 'Hide details' : 'View details',
        outlined: true,
        onPressed: () => setState(() => _open = _open == id ? null : id),
      ),
      if (_open == id)
        _Details(key: ValueKey(id), id: id, onChanged: _changed),
    ]);
  }
}

class _NewRestriction extends StatefulWidget {
  const _NewRestriction({required this.onDone});

  final VoidCallback onDone;

  @override
  State<_NewRestriction> createState() => _NewRestrictionState();
}

class _NewRestrictionState extends State<_NewRestriction> {
  final _reason = TextEditingController();
  int? _tutorId;
  int? _courseId;
  int _days = 30;
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit(Map<String, dynamic>? tutor) async {
    final course = _maps(tutor?['courses'])
        .where((c) => c['id'] == _courseId)
        .firstOrNull;
    final reason = _reason.text.trim();
    if (tutor == null || course == null || reason.isEmpty) {
      return showNotice(
          context, 'Incomplete', 'Choose a tutor and course and write a reason.');
    }
    if (!await confirmAcademic(context, 'Restrict this course?',
            '${tutor['name']} will get no new ${course['name']} bookings.') ||
        !mounted) {
      return;
    }
    setState(() => _busy = true);
    final saved = await _send(
        context,
        () => AcademicService.post('/api/Admin/restrictions', {
              'tutorId': _tutorId,
              'courseId': _courseId,
              'reason': reason,
              'days': _days == 0 ? null : _days,
            }));
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) widget.onDone();
  }

  @override
  Widget build(BuildContext context) =>
      LoadSection<List<Map<String, dynamic>>>(
        load: () async => _maps(
            await AcademicService.get('/api/Admin/restrictions/options')),
        builder: (context, data, error, loading, reload) {
          final tutors = data ?? const <Map<String, dynamic>>[];
          final tutor = tutors.where((t) => t['id'] == _tutorId).firstOrNull;
          return AttendanceCard(children: [
            _problem(error, loading && data == null, reload),
            AttendanceDropdown<int>(
              label: 'Tutor',
              placeholder: 'Select a tutor',
              searchable: true,
              selected: [if (_tutorId != null) _tutorId!],
              onChanged: (ids) => setState(() {
                _tutorId = ids.first;
                _courseId = null;
              }),
              options: [
                for (final t in tutors)
                  AttendanceOption(t['id'] as int, '${t['name']}'),
              ],
            ),
            AttendanceDropdown<int>(
              label: 'Course',
              placeholder: 'Select a course',
              selected: [if (_courseId != null) _courseId!],
              onChanged: (ids) => setState(() => _courseId = ids.first),
              options: [
                for (final c in _maps(tutor?['courses']))
                  AttendanceOption(c['id'] as int, '${c['name']}'),
              ],
            ),
            _input('Reason', _reason, multiline: true, maxLength: 1000),
            AttendanceDropdown<int>(
              label: 'Duration',
              placeholder: '',
              selected: [_days],
              onChanged: (v) => setState(() => _days = v.first),
              options: _durations,
            ),
            AttendanceButton(
              title: 'Restrict course',
              busy: _busy,
              onPressed: () => _submit(tutor),
            ),
          ]);
        },
      );
}

class _Details extends StatefulWidget {
  const _Details({super.key, required this.id, required this.onChanged});

  final int id;
  final VoidCallback onChanged;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  final _note = TextEditingController();
  int _days = 7;
  bool _busy = false;

  String get _base => '/api/Admin/restrictions/${widget.id}';

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _change(String title, String message, String path,
      Map<String, dynamic> body) async {
    if (!await confirmAcademic(context, title, message) || !mounted) return;
    setState(() => _busy = true);
    final saved =
        await _send(context, () => AcademicService.put(path, body));
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) {
      _note.clear();
      widget.onChanged();
    }
  }

  /// Every change that needs words takes them from the one note box.
  Future<void> _withNote(String title, String message, String path,
      Map<String, dynamic> Function(String note) body) async {
    final note = _note.text.trim();
    if (note.isEmpty) {
      return showNotice(context, 'Note needed', 'Write in the note box first.');
    }
    await _change(title, message, path, body(note));
  }

  @override
  Widget build(BuildContext context) => LoadSection<Map<String, dynamic>>(
        load: () async =>
            Map<String, dynamic>.from(await AcademicService.get(_base) as Map),
        builder: (context, data, error, loading, reload) {
          if (data == null) return _problem(error, loading, reload);
          final r = Map<String, dynamic>.from(data['restriction'] as Map);
          final feedback = _maps(data['feedback']);
          final complaints = _maps(data['complaints']);
          final history = _maps(data['history']);
          final openSerious = complaints.any((c) =>
              c['isSerious'] == true &&
              (c['status'] == 'Pending' || c['status'] == 'UnderReview'));

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (r['status'] == 'Active') ..._actions(r, openSerious),
              AttendanceSection('Ratings (${feedback.length})'),
              for (final f in feedback)
                AttendanceNote(
                    '${f['rating']}/5 · ${f['student']} · ${_day(f['date'])}: ${f['comment']}'),
              AttendanceSection('Complaints (${complaints.length})'),
              for (final c in complaints)
                AttendanceNote(
                    '#${c['complaintId']} ${c['complaintReason']} · ${c['complainant']} · ${c['status']}'
                    '${c['isUpheld'] == true ? ' · upheld' : ''}'
                    '${c['isSerious'] == true ? ' · serious' : ''}: ${c['complaintDescription']}'),
              const AttendanceSection('History'),
              for (final h in history)
                AttendanceNote(
                    '${_day(h['date'])} · ${h['action']} by ${h['changedBy']}: ${h['details']}'),
            ],
          );
        },
      );

  List<Widget> _actions(Map<String, dynamic> r, bool openSerious) => [
        if (r['requestStatus'] != null)
          AttendanceNote(
              'Restoration request (${r['requestStatus']}): ${r['requestMessage']}'),
        const SizedBox(height: 8),
        _input('Note, new reason or reply', _note,
            multiline: true, maxLength: 1000),
        if (r['requestStatus'] == 'Pending')
          for (final (decision, title) in const [
            ('Approve', 'Approve request'),
            ('Reject', 'Reject request'),
            ('MoreInfo', 'Ask for information'),
          ])
            AttendanceButton(
              title: title,
              outlined: decision != 'Approve',
              onPressed: _busy
                  ? null
                  : () => _withNote(
                      '$title?',
                      'The tutor will see your reply.',
                      '$_base/restoration-request',
                      (reply) => {'decision': decision, 'reply': reply}),
            ),
        AttendanceButton(
          title: 'Restore course',
          onPressed: _busy
              ? null
              : () => _withNote(
                  'Restore this course?',
                  openSerious
                      ? 'A serious complaint is still open. Restore anyway?'
                      : 'New bookings open again.',
                  '$_base/restore',
                  (note) => {'note': note}),
        ),
        AttendanceButton(
          title: 'Change reason',
          outlined: true,
          onPressed: _busy
              ? null
              : () => _withNote(
                  'Change the reason?',
                  'The old reason stays in the history.',
                  '$_base/reason',
                  (note) => {'note': note}),
        ),
        if (r['endAt'] != null) ...[
          AttendanceDropdown<int>(
            label: 'Extend by',
            placeholder: '',
            selected: [_days],
            onChanged: (v) => setState(() => _days = v.first),
            options: _durations,
          ),
          AttendanceButton(
            title: 'Extend restriction',
            outlined: true,
            onPressed: _busy
                ? null
                : () => _change(
                    'Extend the restriction?',
                    _days > 0
                        ? '$_days more days.'
                        : 'It will last until you restore it.',
                    '$_base/extend',
                    {'days': _days == 0 ? null : _days}),
          ),
        ],
      ];
}

const List<(String, String)> _numbers = [
  ('minFeedback', 'Minimum ratings'),
  ('minRating', 'Minimum average rating (1 to 5)'),
  ('feedbackDays', 'Ratings from the last (days)'),
  ('minComplaints', 'Upheld complaints that fail'),
  ('complaintDays', 'Complaints from the last (days)'),
  ('failuresNeeded', 'Failed evaluations before restriction'),
  ('daysBetween', 'Days between failed evaluations'),
];

class RestrictionRules extends StatelessWidget {
  const RestrictionRules({super.key});

  @override
  Widget build(BuildContext context) => LoadSection<Map<String, dynamic>>(
        load: () async => Map<String, dynamic>.from(
            await AcademicService.get('/api/Admin/restriction-settings')
                as Map),
        builder: (context, data, error, loading, reload) => data == null
            ? _problem(error, loading, reload)
            : _RulesForm(saved: data),
      );
}

class _RulesForm extends StatefulWidget {
  const _RulesForm({required this.saved});

  final Map<String, dynamic> saved;

  @override
  State<_RulesForm> createState() => _RulesFormState();
}

class _RulesFormState extends State<_RulesForm> {
  late bool _auto = widget.saved['autoEnabled'] == true;
  late int _days = (widget.saved['restrictionDays'] as int?) ?? 0;
  late final Map<String, TextEditingController> _fields = {
    for (final (key, _) in _numbers)
      key: TextEditingController(text: '${widget.saved[key]}'),
  };
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final values = <String, num>{};
    for (final (key, label) in _numbers) {
      final text = _fields[key]!.text.trim();
      final number =
          key == 'minRating' ? num.tryParse(text) : int.tryParse(text);
      if (number == null) {
        return showNotice(context, 'Check the value', label);
      }
      values[key] = number;
    }
    if (!await confirmAcademic(
            context,
            'Save these rules?',
            _auto
                ? 'Courses that fail them can be restricted automatically.'
                : 'No new automatic restrictions. Existing ones stay.') ||
        !mounted) {
      return;
    }
    setState(() => _busy = true);
    await _send(
        context,
        () => AcademicService.put('/api/Admin/restriction-settings', {
              ...values,
              'autoEnabled': _auto,
              'restrictionDays': _days == 0 ? null : _days,
            }));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => AttendanceCard(children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Automatic course restriction'),
          subtitle:
              Text(_auto ? 'On' : 'Off: you can still restrict by hand.'),
          value: _auto,
          activeThumbColor: attendancePrimary,
          onChanged: (value) => setState(() => _auto = value),
        ),
        for (final (key, label) in _numbers)
          _input(label, _fields[key]!, number: true),
        AttendanceDropdown<int>(
          label: 'Restriction lasts',
          placeholder: '',
          selected: [_days],
          onChanged: (v) => setState(() => _days = v.first),
          options: _durations,
        ),
        AttendanceButton(title: 'Save rules', busy: _busy, onPressed: _save),
      ]);
}
