import 'package:flutter/material.dart';
import 'package:house_of_tutor/ReschedulePicker.dart';
import 'package:house_of_tutor/ScheduleUi.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/attendance_service.dart'
    show AttendanceService;

// ====================================================================
// TUTOR: holidays, partial-day leave, weekly days off and the classes
// they affect.
// ====================================================================

const List<String> _reasons = [
  'Personal Work', 'Family Event', 'Vacation', 'Emergency', 'Other',
];
const List<String> _weekDays = [
  'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
];
const List<String> _tabs = ['Current', 'Upcoming', 'Past', 'Weekly off'];

/// What the add/edit form holds. Dates are "yyyy-MM-dd", times "HH:mm:00".
class LeaveForm {
  int? leaveId;
  bool weekly = false;
  String startDate = '';
  String endDate = '';
  String weekDay = '';
  bool partial = false;
  String startTime = '';
  String endTime = '';
  String reason = '';
  String note = '';

  String? get problem {
    if (weekly && weekDay.isEmpty) return 'Choose the weekday.';
    if (!weekly && (startDate.isEmpty || endDate.isEmpty)) {
      return 'Choose the start and end date.';
    }
    if (!weekly && endDate.compareTo(startDate) < 0) {
      return 'The end date cannot be before the start date.';
    }
    if (partial && (startTime.isEmpty || endTime.isEmpty)) {
      return 'Choose the start and end time.';
    }
    if (partial && endTime.compareTo(startTime) <= 0) {
      return 'The end time must be after the start time.';
    }
    return reason.isEmpty ? 'Choose a reason.' : null;
  }

  Map<String, dynamic> toBody() => {
        'startDate': weekly || startDate.isEmpty ? null : startDate,
        'endDate': weekly || endDate.isEmpty ? null : endDate,
        'weekDay': weekly ? weekDay : null,
        'startTime': partial ? startTime.substring(0, 5) : null,
        'endTime': partial ? endTime.substring(0, 5) : null,
        'reason': reason,
        'note': note,
      };
}

List<Map<String, dynamic>> _rows(Object? value) => [
      for (final row in value as List? ?? const [])
        Map<String, dynamic>.from(row as Map),
    ];

String _hours(Map<String, dynamic> leave) => leave['startTime'] == null
    ? 'Whole day'
    : '${scheduleTime(leave['startTime'])} – '
        '${scheduleTime(leave['endTime'])}';

String _when(Map<String, dynamic> leave) {
  if (leave['weekDay'] != null) return 'Every ${leave['weekDay']}';
  final start = niceDate('${leave['startDate']}');
  return leave['startDate'] == leave['endDate']
      ? start
      : '$start to ${niceDate('${leave['endDate']}')}';
}

class TutorLeaveScreen extends StatefulWidget {
  const TutorLeaveScreen({super.key});

  @override
  State<TutorLeaveScreen> createState() => _TutorLeaveScreenState();
}

class _TutorLeaveScreenState extends State<TutorLeaveScreen> {
  final _page = GlobalKey<SchedulePageState<Map<dynamic, dynamic>>>();
  final _note = TextEditingController();

  String _tab = 'Upcoming';
  LeaveForm? _form;

  // Classes that fall on the leave: before saving (to confirm) and after
  // saving (to decide what happens to each).
  List<Map<String, dynamic>>? _review;
  bool _reviewSaved = false;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<Map<dynamic, dynamic>> _load() async => await AttendanceService.read(
      ApiClient.get('/api/Tutor/leaves')) as Map<dynamic, dynamic>;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(() => _busy = false);
        await scheduleAlert(context, 'Error', error.toString());
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  /// A changed form has to be checked against the classes again.
  void _set(void Function(LeaveForm form) change) => setState(() {
        change(_form!);
        _review = null;
      });

  void _open(LeaveForm form) => setState(() {
        _review = null;
        _form = form;
        _note.text = form.note;
      });

  void _add() {
    final today = toApiDate(DateTime.now());
    _open(LeaveForm()
      ..startDate = today
      ..endDate = today);
  }

  void _edit(Map<String, dynamic> leave) {
    final weekly = leave['weekDay'] != null;
    String time(Object? value) => value == null ? '' : '$value:00';
    _open(LeaveForm()
      ..leaveId = (leave['leaveId'] as num).toInt()
      ..weekly = weekly
      ..startDate = weekly ? '' : '${leave['startDate']}'
      ..endDate = '${leave['endDate'] ?? ''}'
      ..weekDay = '${leave['weekDay'] ?? ''}'
      ..partial = leave['startTime'] != null
      ..startTime = time(leave['startTime'])
      ..endTime = time(leave['endTime'])
      ..reason = '${leave['reason'] ?? ''}'
      ..note = '${leave['note'] ?? ''}');
  }

  Future<void> _save() async {
    final problem = _form!.problem;
    if (problem != null) return scheduleAlert(context, 'Leave', problem);
    await _submit();
  }

  Future<void> _submit() => _run(() async {
        final form = _form!;
        final confirmed = _review != null && !_reviewSaved;
        final id = form.leaveId;
        if (!confirmed) {
          final query = id == null ? '' : '?editing=$id';
          final check = await AttendanceService.read(ApiClient.post(
              '/api/Tutor/leaves/check$query', form.toBody()));
          final affected = _rows(check['affected']);
          if (affected.isNotEmpty) {
            if (mounted) {
              setState(() {
                _review = affected;
                _reviewSaved = false;
              });
            }
            return;
          }
        }
        final result = await AttendanceService.read(id == null
            ? ApiClient.post('/api/Tutor/leaves', form.toBody())
            : ApiClient.put('/api/Tutor/leaves/$id', form.toBody()));
        if (!mounted) return;
        final affected = _rows(result['affected']);
        setState(() {
          _form = null;
          _review = affected.isEmpty ? null : affected;
          _reviewSaved = true;
        });
        setState(() => _busy = false);
        await scheduleAlert(context, 'Leave', '${result['message']}');
        await _page.currentState?.reload();
      });

  Future<void> _remove(Map<String, dynamic> leave) async {
    final confirmed = await scheduleConfirm(
      context,
      'Remove leave',
      '${_when(leave)}: remove this leave?',
      confirm: 'Remove',
      cancel: 'No',
      danger: true,
    );
    if (!confirmed || !mounted) return;
    await _run(() async {
      await AttendanceService.read(
          ApiClient.delete('/api/Tutor/leaves/${leave['leaveId']}'));
      if (!mounted) return;
      setState(() => _review = null);
      await _page.currentState?.reload();
    });
  }

  Future<void> _showClasses(Map<String, dynamic> leave) => _run(() async {
        final result = await AttendanceService.read(ApiClient.get(
            '/api/Tutor/leaves/${leave['leaveId']}/affected'));
        final affected = _rows(result['affected']);
        if (!mounted) return;
        if (affected.isEmpty) {
          setState(() => _busy = false);
          await scheduleAlert(
              context, 'Leave', 'No booked classes fall on this leave.');
          return;
        }
        setState(() {
          _review = affected;
          _reviewSaved = true;
        });
      });

  // ------------------------------------------------------------------

  Widget _formCard() {
    final form = _form!;
    final today = DateTime.now();
    final warning = _review != null && !_reviewSaved;
    return ScheduleCard(children: [
      ScheduleTitle(form.leaveId == null ? 'Add leave' : 'Edit leave'),
      ScheduleCheckRow(
        label: 'Holiday (dates)',
        multi: false,
        checked: !form.weekly,
        onTap: () => _set((f) => f.weekly = false),
      ),
      ScheduleCheckRow(
        label: 'Weekly day off',
        multi: false,
        checked: form.weekly,
        onTap: () => _set((f) => f.weekly = true),
      ),
      if (form.weekly)
        ScheduleDropdown(
          label: 'Day',
          placeholder: 'Choose day',
          options: _weekDays,
          value: form.weekDay,
          onChanged: (day) => _set((f) => f.weekDay = day),
        )
      else ...[
        ScheduleDateField(
          label: 'Start date',
          value: form.startDate,
          firstDate: today,
          onChanged: (date) => _set((f) {
            f.startDate = date;
            if (f.endDate.isEmpty || f.endDate.compareTo(date) < 0) {
              f.endDate = date;
            }
          }),
        ),
        ScheduleDateField(
          label: 'End date',
          value: form.endDate,
          firstDate: DateTime.tryParse(form.startDate) ?? today,
          onChanged: (date) => _set((f) => f.endDate = date),
        ),
      ],
      ScheduleCheckRow(
        label: 'Partial day',
        note: form.weekly ? null : 'The hours apply to every day of the leave.',
        checked: form.partial,
        onTap: () => _set((f) => f.partial = !f.partial),
      ),
      if (form.partial) ...[
        ScheduleTimeField(
          label: 'From',
          value: form.startTime,
          onChanged: (time) => _set((f) => f.startTime = time),
        ),
        ScheduleTimeField(
          label: 'To',
          value: form.endTime,
          onChanged: (time) => _set((f) => f.endTime = time),
        ),
      ],
      ScheduleDropdown(
        label: 'Reason',
        placeholder: 'Choose reason',
        options: _reasons,
        value: form.reason,
        onChanged: (reason) => _set((f) => f.reason = reason),
      ),
      const Text('Note (optional, only you see it)',
          style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: scheduleText)),
      const SizedBox(height: 4),
      TextField(
        controller: _note,
        maxLength: 300,
        onChanged: (note) => _set((f) => f.note = note),
        decoration: InputDecoration(
          counterText: '',
          isDense: true,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: scheduleBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: schedulePrimary),
          ),
        ),
      ),
      if (warning)
        ScheduleSub(
            'Warning: ${_review!.length} booked class(es) fall on this leave. '
            'They will NOT be cancelled. After saving you can keep them or '
            'ask to move them.'),
      ScheduleButton(
        title: warning ? 'Save leave anyway' : 'Save leave',
        busy: _busy,
        onPressed: _save,
      ),
      ScheduleButton(
        title: 'Close',
        outline: true,
        onPressed: _busy
            ? null
            : () => setState(() {
                  _form = null;
                  _review = null;
                }),
      ),
    ]);
  }

  Widget _leaveCard(Map<String, dynamic> leave) {
    final status = leave['status'];
    final note = '${leave['note'] ?? ''}';
    final past = status == 'Past';
    return ScheduleCard(
      key: ValueKey('leave-${leave['leaveId']}'),
      children: [
        ScheduleTitle(_when(leave)),
        ScheduleSub('${leave['type']} · ${_hours(leave)}'),
        ScheduleSub(
            'Reason: ${leave['reason']}${note.isEmpty ? '' : ' ($note)'}'),
        ScheduleSub(
            'Status: ${status == 'Weekly' ? 'Repeats every week' : status}'),
        if (!past)
          ScheduleButton(
            title: 'Affected classes',
            outline: true,
            onPressed: () => _showClasses(leave),
          ),
        if (leave['canEdit'] == true && !past)
          ScheduleButton(
            title: 'Edit',
            outline: true,
            onPressed: () => _edit(leave),
          ),
        if (leave['canDelete'] == true && !past)
          ScheduleButton(
            title: 'Delete',
            outline: true,
            danger: true,
            onPressed: () => _remove(leave),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SchedulePage<Map<dynamic, dynamic>>(
      key: _page,
      title: 'Holidays & Leave',
      load: _load,
      builder: (context, data) {
        final review = _review;
        final leaves = _rows(data[switch (_tab) {
          'Current' => 'current',
          'Upcoming' => 'upcoming',
          'Past' => 'past',
          _ => 'weekly',
        }]);
        return [
          if (_form != null)
            _formCard()
          else
            ScheduleButton(title: 'Add leave', onPressed: _add),
          if (review != null) ...[
            const ScheduleSection('Affected classes'),
            for (var i = 0; i < review.length; i++)
              if (_reviewSaved)
                _AffectedCard(
                  key: ValueKey('${review[i]['requestId']}-'
                      '${review[i]['date']}-${review[i]['time']}-$i'),
                  item: review[i],
                )
              else
                ScheduleCard(children: _AffectedCard.details(review[i])),
            if (_reviewSaved)
              ScheduleButton(
                title: 'Done',
                outline: true,
                onPressed: () => setState(() => _review = null),
              ),
          ],
          const SizedBox(height: 10),
          ScheduleTabs(
            options: _tabs,
            value: _tab,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
          if (leaves.isEmpty)
            const ScheduleEmpty('No leave here.')
          else
            for (final leave in leaves) _leaveCard(leave),
        ];
      },
    );
  }
}

/// One class that falls on a leave, with the choice to keep it or ask to
/// move it.
class _AffectedCard extends StatefulWidget {
  const _AffectedCard({super.key, required this.item});

  final Map<String, dynamic> item;

  static List<Widget> details(Map<String, dynamic> item) => [
        ScheduleTitle('${item['course']} · ${item['kind']}'),
        ScheduleSub('${niceDate('${item['date']}')}, ${item['time']}'),
        ScheduleSub((item['students'] as List? ?? const []).join(', ')),
      ];

  @override
  State<_AffectedCard> createState() => _AffectedCardState();
}

class _AffectedCardState extends State<_AffectedCard> {
  bool _kept = false;
  late bool _sent = widget.item['moveRequested'] == true;

  /// 'Reschedule' or 'Preschedule' once one of them is chosen.
  String? _type;
  List<Map<String, dynamic>> _slots = [];
  bool _busy = false;

  int get _requestId => (widget.item['requestId'] as num).toInt();

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(() => _busy = false);
        await scheduleAlert(context, 'Error', error.toString());
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _find(String type) => _run(() async {
        final slots = await loadFreeSlots('Tutor', _requestId, type);
        if (!mounted) return;
        setState(() {
          _type = type;
          _slots = slots;
        });
      });

  void _done() => setState(() {
        _sent = true;
        _type = null;
      });

  Future<void> _send(Map<String, dynamic> slot) => _run(() async {
        final message =
            await sendSlotRequest('Tutor', _requestId, _type!, slot);
        if (!mounted) return;
        setState(() => _busy = false);
        await scheduleAlert(context, 'Request sent', message ?? '');
        if (mounted) _done();
      });

  List<Widget> _choices() {
    if (_sent) {
      return const [
        ScheduleSub(
            'Move requested. The class stays booked until it is accepted.'),
      ];
    }
    if (_kept) return const [ScheduleSub('Kept as scheduled.')];
    if (widget.item['canMove'] != true) {
      return const [
        ScheduleSub('This class stays as scheduled. Cancel it from its own '
            'screen if needed.'),
      ];
    }
    final type = _type;
    if (type != null) {
      return [
        ScheduleSub(_slots.isNotEmpty
            ? '$type to:'
            : 'No free slot was found. Enter a date and time to '
                '${type.toLowerCase()}.'),
        const SizedBox(height: 8),
        ScheduleOptions(
          key: ValueKey(type),
          side: 'Tutor',
          requestId: _requestId,
          type: type,
          startManual: _slots.isEmpty,
          onSent: _done,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_slots.isEmpty)
                const ScheduleSub('No free slot is available.'),
              for (final slot in _slots)
                ScheduleButton(
                  title: '${niceDate('${slot['classDate']}')}, ${slot['time']}',
                  outline: true,
                  onPressed: _busy ? null : () => _send(slot),
                ),
            ],
          ),
        ),
        ScheduleButton(
          title: 'Back',
          outline: true,
          onPressed: _busy ? null : () => setState(() => _type = null),
        ),
      ];
    }
    return [
      ScheduleButton(
        title: 'Keep as scheduled',
        onPressed: () => setState(() => _kept = true),
      ),
      ScheduleButton(
        title: 'Reschedule (later date)',
        outline: true,
        busy: _busy,
        onPressed: () => _find('Reschedule'),
      ),
      ScheduleButton(
        title: 'Preschedule (earlier date)',
        outline: true,
        onPressed: _busy ? null : () => _find('Preschedule'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => ScheduleCard(
        children: [..._AffectedCard.details(widget.item), ..._choices()],
      );
}
