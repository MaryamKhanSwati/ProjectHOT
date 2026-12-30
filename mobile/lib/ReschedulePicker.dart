import 'package:flutter/material.dart';
import 'package:house_of_tutor/ScheduleUi.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/attendance_service.dart'
    show AttendanceException, AttendanceService;

// ====================================================================
// RESCHEDULE AND PRESCHEDULE
// The two ways to move a class: pick a free slot the server suggests,
// or choose a date and time by hand.
// ====================================================================

const String freeSlotTab = 'Free slot';
const String manualTab = 'Date & time';

/// Which screen opened the sheet. Each one looks and confirms as it does in
/// the React Native app.
enum ScheduleSheetStyle {
  studentAllClasses,
  studentToday,
  tutorDialog,
  tutorCancelled,
}

/// Opens the sheet and completes with true when a request was sent.
/// [side] is 'Student' or 'Tutor'; [type] is 'Reschedule' or 'Preschedule'.
Future<bool> showScheduleSheet(
  BuildContext context, {
  required String side,
  required int requestId,
  required String type,
  required ScheduleSheetStyle style,
}) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => ScheduleSheet(
      side: side,
      requestId: requestId,
      type: type,
      style: style,
    ),
  );
  return sent ?? false;
}

/// Free slots of one class, sorted by date and time.
Future<List<Map<String, dynamic>>> loadFreeSlots(
  String side,
  int requestId,
  String type,
) async {
  final body = await AttendanceService.read(
      ApiClient.get('/api/$side/available-slots/$requestId/$type'));
  bool has(Map slot, String key) => '${slot[key] ?? ''}'.isNotEmpty;
  final slots = [
    for (final slot in (body is Map ? body['availableSlots'] : null) as List? ??
        const [])
      if (slot is Map &&
          has(slot, 'day') &&
          has(slot, 'time') &&
          has(slot, 'classDate'))
        Map<String, dynamic>.from(slot),
  ];
  slots.sort((a, b) {
    final byDate = '${a['classDate']}'.compareTo('${b['classDate']}');
    return byDate != 0 ? byDate : '${a['time']}'.compareTo('${b['time']}');
  });
  return slots;
}

/// Sends a free slot and returns the server's message.
Future<String?> sendSlotRequest(
  String side,
  int requestId,
  String type,
  Map<String, dynamic> slot,
) async {
  final body = await AttendanceService.read(
      ApiClient.post('/api/$side/create-${type.toLowerCase()}', {
    'parentRequestId': requestId,
    'newClassDate': slot['classDate'],
    'day': slot['day'],
    'time': slot['time'],
  }));
  final message = body is Map ? body['message']?.toString() : null;
  return message == null || message.isEmpty ? null : message;
}

/// The first date a hand-picked move may use.
DateTime earliestManualDate(String type, DateTime now) {
  final today = DateUtils.dateOnly(now);
  return type == 'Reschedule'
      ? DateTime(today.year, today.month, today.day + 1)
      : today;
}

/// Why a hand-picked date and time cannot be sent, or null.
/// [date] is "yyyy-MM-dd".
String? manualProblem(String type, String date, String time, DateTime now) {
  if (date.isEmpty || time.isEmpty) return 'Choose both the date and the time.';
  if (date.compareTo(toApiDate(earliestManualDate(type, now))) < 0) {
    return type == 'Reschedule'
        ? 'Choose a date after today.'
        : 'Choose a date that has not passed.';
  }
  return null;
}

// ====================================================================
// MANUAL DATE AND TIME
// ====================================================================

class ManualScheduleForm extends StatefulWidget {
  const ManualScheduleForm({
    super.key,
    required this.side,
    required this.requestId,
    required this.type,
    required this.onSent,
  });

  final String side;
  final int requestId;
  final String type;
  final VoidCallback onSent;

  @override
  State<ManualScheduleForm> createState() => _ManualScheduleFormState();
}

class _ManualScheduleFormState extends State<ManualScheduleForm> {
  String _date = '';
  String _time = '';
  bool _busy = false;
  List<Map<String, dynamic>> _suggestions = const [];

  Future<void> _send() async {
    final problem = manualProblem(widget.type, _date, _time, DateTime.now());
    if (problem != null) {
      await scheduleAlert(context,
          _date.isEmpty || _time.isEmpty ? 'Required' : 'Date', problem);
      return;
    }
    setState(() {
      _busy = true;
      _suggestions = const [];
    });
    try {
      final body = await AttendanceService.read(ApiClient.post(
          '/api/${widget.side}/create-${widget.type.toLowerCase()}', {
        'parentRequestId': widget.requestId,
        'newClassDate': _date,
        'time': _time.substring(0, 5),
        'isManual': true,
      }));
      if (!mounted) return;
      setState(() => _busy = false);
      await scheduleAlert(context, 'Request sent',
          '${body is Map ? body['message'] ?? '' : ''}');
      if (mounted) widget.onSent();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (error is AttendanceException) _suggestions = error.suggestions;
      });
      await scheduleAlert(context, 'Cannot send', error.toString());
    }
  }

  static String _suggestionLabel(Map<String, dynamic> s) {
    final day = DateTime.tryParse('${s['date']}');
    return '${day == null ? '' : '${weekdayName(day)}, '}'
        '${niceDate('${s['date']}')}, ${s['time']} · ${s['roomName']}';
  }

  @override
  Widget build(BuildContext context) {
    final date = DateTime.tryParse(_date);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScheduleDateField(
          label: 'Date',
          value: _date,
          firstDate: earliestManualDate(widget.type, DateTime.now()),
          onChanged: (value) => setState(() => _date = value),
        ),
        ScheduleTimeField(
          label: 'Start time',
          value: _time,
          onChanged: (value) => setState(() => _time = value),
        ),
        if (date != null)
          ScheduleCard(children: [
            ScheduleTitle('${weekdayName(date)}, ${niceDate(_date)}'),
            ScheduleSub(_time.isNotEmpty
                ? 'Starts ${scheduleTime(_time)}. '
                    'Same length as the original class.'
                : 'Choose a start time.'),
          ]),
        if (_suggestions.isNotEmpty)
          ScheduleCard(children: [
            const ScheduleTitle('Times with a free LT room'),
            for (final s in _suggestions)
              ScheduleButton(
                title: _suggestionLabel(s),
                outline: true,
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _date = '${s['date']}';
                          _time = '${s['startTime']}:00';
                        }),
              ),
          ]),
        ScheduleButton(
          title: 'Send ${widget.type.toLowerCase()} request',
          busy: _busy,
          onPressed: _date.isEmpty || _time.isEmpty ? null : _send,
        ),
      ],
    );
  }
}

/// The "Free slot" / "Date & time" tabs. [child] is the list of free slots.
class ScheduleOptions extends StatefulWidget {
  const ScheduleOptions({
    super.key,
    required this.side,
    required this.requestId,
    required this.type,
    required this.onSent,
    required this.child,
    this.startManual = false,
    this.expand = false,
  });

  final String side;
  final int requestId;
  final String type;
  final VoidCallback onSent;
  final Widget child;
  final bool startManual;

  /// True inside a sheet, where the content fills the remaining height.
  final bool expand;

  @override
  State<ScheduleOptions> createState() => _ScheduleOptionsState();
}

class _ScheduleOptionsState extends State<ScheduleOptions> {
  late String _mode = widget.startManual ? manualTab : freeSlotTab;

  @override
  Widget build(BuildContext context) {
    final form = ManualScheduleForm(
      side: widget.side,
      requestId: widget.requestId,
      type: widget.type,
      onSent: widget.onSent,
    );
    final content = _mode == freeSlotTab
        ? widget.child
        : widget.expand
            ? SingleChildScrollView(child: form)
            : form;
    return Column(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScheduleTabs(
          options: const [freeSlotTab, manualTab],
          value: _mode,
          onChanged: (mode) => setState(() => _mode = mode),
        ),
        if (widget.expand) Expanded(child: content) else content,
      ],
    );
  }
}

// ====================================================================
// BOTTOM SHEET WITH THE FREE SLOTS
// ====================================================================

class ScheduleSheet extends StatefulWidget {
  const ScheduleSheet({
    super.key,
    required this.side,
    required this.requestId,
    required this.type,
    required this.style,
  });

  final String side;
  final int requestId;
  final String type;
  final ScheduleSheetStyle style;

  @override
  State<ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends State<ScheduleSheet> {
  List<Map<String, dynamic>>? _slots;

  /// The tapped slot; only the cancelled-classes sheet confirms separately.
  int? _chosen;
  bool _sending = false;

  bool get _isReschedule => widget.type == 'Reschedule';

  /// "Re-Schedule" / "Pre-Schedule"
  String get _spoken => _isReschedule ? 'Re-Schedule' : 'Pre-Schedule';

  bool get _isTutorDialog => widget.style == ScheduleSheetStyle.tutorDialog;
  bool get _isCancelled => widget.style == ScheduleSheetStyle.tutorCancelled;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final slots =
          await loadFreeSlots(widget.side, widget.requestId, widget.type);
      if (mounted) setState(() => _slots = slots);
    } catch (error) {
      if (!mounted) return;
      setState(() => _slots = []);
      await scheduleAlert(
          context,
          _isTutorDialog
              ? 'Unable to Load Slots'
              : _isCancelled
                  ? 'Reschedule Error'
                  : 'Error',
          error.toString());
    }
  }

  Future<bool> _confirm(Map<String, dynamic> slot) {
    final date = slotDate(slot['classDate']);
    final details = 'Date: $date\nDay: ${slot['day']}\nTime: ${slot['time']}';
    switch (widget.style) {
      case ScheduleSheetStyle.studentAllClasses:
        return Future.value(true);
      case ScheduleSheetStyle.studentToday:
        return scheduleConfirm(context, 'Confirm $_spoken',
            'Do you want to request this new class schedule?\n\n$details');
      case ScheduleSheetStyle.tutorDialog:
        return scheduleConfirm(
            context,
            'Confirm ${widget.type}',
            'Are you sure you want to select this slot?\n\n'
                'Day: ${slot['day']}\nDate: $date\nTime: ${slot['time']}');
      case ScheduleSheetStyle.tutorCancelled:
        return scheduleConfirm(
            context,
            'Confirm Reschedule',
            'Are you sure you want to request this new class schedule?'
                '\n\n$details');
    }
  }

  Future<void> _send(int index) async {
    if (_sending) return;
    final slot = _slots![index];
    if (!await _confirm(slot) || !mounted) return;
    setState(() {
      _chosen = index;
      _sending = true;
    });
    try {
      final message = await sendSlotRequest(
          widget.side, widget.requestId, widget.type, slot);
      if (!mounted) return;
      setState(() => _sending = false);
      await scheduleAlert(
          context,
          'Success',
          widget.style == ScheduleSheetStyle.studentAllClasses
              ? '$_spoken request sent successfully.'
              : message ??
                  '${_isTutorDialog || _isCancelled ? widget.type : _spoken} '
                      'request sent successfully.');
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      await scheduleAlert(
          context,
          _isTutorDialog
              ? 'Request Failed'
              : _isCancelled
                  ? 'Reschedule Failed'
                  : widget.style == ScheduleSheetStyle.studentToday
                      ? '$_spoken Failed'
                      : 'Error',
          error.toString());
    }
  }

  // ------------------------------------------------------------------

  String get _title => switch (widget.style) {
        ScheduleSheetStyle.tutorDialog => 'Select Available Slot',
        ScheduleSheetStyle.tutorCancelled => 'Available Slots',
        _ => '$_spoken Class',
      };

  String get _subtitle => switch (widget.style) {
        ScheduleSheetStyle.studentAllClasses => _isReschedule
            ? 'Select a future available date and time.'
            : 'Select an earlier available date and time.',
        ScheduleSheetStyle.studentToday =>
          'Select an available date and time provided by your tutor.',
        ScheduleSheetStyle.tutorDialog => _isReschedule
            ? 'Choose a new date and time after your original class date.'
            : 'Choose an earlier date and time before your original class date.',
        ScheduleSheetStyle.tutorCancelled => 'Select a new date and time',
      };

  String get _emptyText => switch (widget.style) {
        ScheduleSheetStyle.studentAllClasses =>
          'No available dates were found for this '
              '${_isReschedule ? 're-schedule' : 'pre-schedule'}.',
        // A class held today has no earlier date left.
        ScheduleSheetStyle.studentToday => _isReschedule
            ? 'No available dates found for Re-Schedule.'
            : 'A class that is today cannot be moved earlier. Pre-schedule an '
                'upcoming class from All Classes.',
        _ => 'No alternative slots available.',
      };

  Widget _header() => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_title,
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A))),
                const SizedBox(height: 4),
                Text(_subtitle,
                    style: const TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: Color(0xFF64748B))),
                const SizedBox(height: 12),
              ],
            ),
          ),
          if (_isTutorDialog) _typeBadge(),
          if (widget.style == ScheduleSheetStyle.studentAllClasses ||
              _isCancelled)
            IconButton(
              tooltip: 'Close',
              onPressed: _sending ? null : () => Navigator.pop(context),
              icon: const Icon(Icons.close,
                  size: 20, color: Color(0xFF64748B)),
            ),
        ],
      );

  Widget _typeBadge() => Container(
        margin: const EdgeInsets.only(left: 5),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: _isReschedule
              ? const Color(0xFFFFF7ED)
              : const Color(0xFFF0FDF4),
          border: Border.all(
              color: _isReschedule
                  ? const Color(0xFFFFEDD5)
                  : const Color(0xFFDCFCE7)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(widget.type,
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: _isReschedule
                    ? const Color(0xFFC2410C)
                    : const Color(0xFF15803D))),
      );

  Widget _infoBox(IconData icon, String text, Color fill, Color border) =>
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: fill,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(children: [
          Icon(icon, size: 18, color: schedulePrimary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 12, height: 1.4, color: Color(0xFF475569))),
          ),
        ]),
      );

  Widget _slotCard(int index) {
    final slot = _slots![index];
    final selected = _chosen == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected && _isCancelled
            ? const Color(0xFFE6F4F1)
            : const Color(0xFFF8FAFC),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
              color: selected ? schedulePrimary : const Color(0xFFE2E8F0)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _sending
              ? null
              : _isCancelled
                  ? () => setState(() => _chosen = index)
                  : () => _send(index),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              const Icon(Icons.event_available, color: schedulePrimary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(slotDate(slot['classDate']),
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A))),
                    const SizedBox(height: 3),
                    Text('${slot['day']}',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: schedulePrimary)),
                    const SizedBox(height: 3),
                    Text('${slot['time']}',
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF64748B))),
                  ],
                ),
              ),
              if (_isCancelled)
                Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color:
                        selected ? schedulePrimary : const Color(0xFF94A3B8))
              else if (_sending && selected)
                const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: schedulePrimary))
              else
                const Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('Select',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: schedulePrimary)),
                  Icon(Icons.chevron_right, size: 18, color: schedulePrimary),
                ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _freeSlots() {
    final slots = _slots;
    if (slots == null) {
      return const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircularProgressIndicator(color: schedulePrimary),
          SizedBox(height: 10),
          Text('Loading available slots...',
              style: TextStyle(color: scheduleMuted)),
        ]),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: [
              if (_isCancelled) ...[
                ScheduleSub('${slots.length} available slots'),
                const SizedBox(height: 8),
              ],
              if (slots.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 30),
                  child: Column(children: [
                    const Icon(Icons.event_busy,
                        size: 36, color: Color(0xFF94A3B8)),
                    const SizedBox(height: 8),
                    if (widget.style == ScheduleSheetStyle.studentAllClasses)
                      const Text('No Available Slots',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    Text(_emptyText,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 13, color: Color(0xFF64748B))),
                  ]),
                ),
              for (var i = 0; i < slots.length; i++) _slotCard(i),
            ],
          ),
        ),
        if (_isCancelled)
          ScheduleButton(
            title: 'Confirm Reschedule',
            busy: _sending,
            onPressed: _chosen == null ? null : () => _send(_chosen!),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = _slots?.length ?? 0;
    return PopScope(
      canPop: !_sending,
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.8,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                _header(),
                if (widget.style == ScheduleSheetStyle.studentAllClasses)
                  _infoBox(
                      Icons.info_outline,
                      'Choose one of the dates generated by your tutor\'s and '
                      'your available schedules. Each option includes its '
                      'exact date, weekday and time.',
                      const Color(0xFFF0F9FF),
                      const Color(0xFFBAE6FD)),
                if (_isTutorDialog)
                  _infoBox(
                      Icons.event_available,
                      '$count available slot${count != 1 ? 's' : ''}',
                      const Color(0xFFF0FDFA),
                      const Color(0xFFF0FDFA)),
                Expanded(
                  child: ScheduleOptions(
                    side: widget.side,
                    requestId: widget.requestId,
                    type: widget.type,
                    expand: true,
                    onSent: () => Navigator.pop(context, true),
                    child: _freeSlots(),
                  ),
                ),
                if (_sending && !_isCancelled)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text('Submitting your request...',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 12, color: Color(0xFF64748B))),
                  ),
                if (_isTutorDialog)
                  TextButton(
                    onPressed: _sending ? null : () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFFF1F5F9),
                      foregroundColor: const Color(0xFF334155),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Close Modal',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
