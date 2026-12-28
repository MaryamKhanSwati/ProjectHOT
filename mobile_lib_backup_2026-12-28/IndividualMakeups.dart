import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

typedef _Data = ({List<Map<String, dynamic>> offers, List<Map<String, dynamic>> missed});

/// Make-ups of one-to-one classes: the tutor offers a time, the student answers.
class IndividualMakeups extends StatefulWidget {
  const IndividualMakeups({super.key, required this.tutor});

  final bool tutor;

  @override
  State<IndividualMakeups> createState() => _IndividualMakeupsState();
}

class _IndividualMakeupsState extends State<IndividualMakeups> {
  final _page = GlobalKey<AttendancePageState<_Data>>();

  /// The missed class a time is being chosen for.
  int? _open;
  DateTime? _date;
  TimeOfDay? _start;
  TimeOfDay? _end;
  bool _busy = false;

  Future<_Data> _load() async {
    final results = await Future.wait([
      AcademicService.get('/api/IndividualMakeup/offers'),
      if (widget.tutor) AcademicService.get('/api/IndividualMakeup/tutor/missed'),
    ]);
    return (
      offers: rows(results[0]),
      missed: widget.tutor ? rows(results[1]) : <Map<String, dynamic>>[],
    );
  }

  Future<void> _run(Future<dynamic> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await academicAction(context, action);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _open = null;
    });
    _page.currentState?.reload();
  }

  void _choose(int requestId) => setState(() {
        _open = _open == requestId ? null : requestId;
        _date = null;
        _start = null;
        _end = null;
      });

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickTime({required bool start}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: (start ? _start : _end ?? _start) ?? TimeOfDay.now(),
    );
    if (picked == null || !mounted) return;
    setState(() => start ? _start = picked : _end = picked);
  }

  Future<void> _send(int requestId) async {
    final date = _date, start = _start, end = _end;
    if (date == null || start == null || end == null) {
      return showAttendanceMessage(context, 'Select the date and time.', error: true);
    }
    await _run(() => AcademicService.post('/api/IndividualMakeup/tutor/$requestId', {
          'classDate': toApiDate(date),
          'startTime': toApiTime(start.hour, start.minute),
          'endTime': toApiTime(end.hour, end.minute),
        }));
  }

  @override
  Widget build(BuildContext context) => AttendancePage<_Data>(
        key: _page,
        title: 'One-to-One Make-Ups',
        load: _load,
        builder: (context, data) => [
          AttendanceSection(widget.tutor ? 'Waiting for the student' : 'Offered to you'),
          if (data.offers.isEmpty) const AttendanceEmpty('No make-up offers.'),
          for (final o in data.offers) _offer(o),
          if (widget.tutor) ...[
            const AttendanceSection('Missed classes without a make-up'),
            if (data.missed.isEmpty) const AttendanceEmpty('Nothing to make up.'),
            for (final m in data.missed) _missed(m),
            const AttendanceNote(
                'A make-up is charged only when you and the student both attend it.'),
          ],
        ],
      );

  Widget _offer(Map<String, dynamic> o) {
    final id = o['requestId'] as int;
    return AttendanceCard(children: [
      AttendanceTitle('${o['courseTitle']}'),
      AttendanceNote(
          widget.tutor ? 'Student: ${o['studentName']}' : 'Tutor: ${o['tutorName']}'),
      AttendanceNote('${niceDate('${o['classDate']}')}, ${o['time']}'),
      if (o['missedDate'] != null)
        AttendanceNote('For the class of ${niceDate('${o['missedDate']}')}'),
      if (widget.tutor)
        AttendanceButton(
          title: 'Withdraw',
          outlined: true,
          danger: true,
          onPressed: _busy
              ? null
              : () => _run(() => AcademicService.put(
                  '/api/IndividualMakeup/tutor/$id/cancel', const {})),
        )
      else ...[
        AttendanceButton(
          title: 'Accept',
          busy: _busy,
          onPressed: () => _run(() => AcademicService.put(
              '/api/IndividualMakeup/student/$id/accept', const {})),
        ),
        AttendanceButton(
          title: 'Reject',
          outlined: true,
          danger: true,
          onPressed: _busy
              ? null
              : () => _run(() => AcademicService.put(
                  '/api/IndividualMakeup/student/$id/reject', const {})),
        ),
      ],
    ]);
  }

  Widget _missed(Map<String, dynamic> m) {
    final id = m['requestId'] as int;
    return AttendanceCard(children: [
      AttendanceTitle('${m['studentName']} · ${m['courseTitle']}'),
      AttendanceNote('${niceDate('${m['classDate']}')}, ${m['time']}'),
      AttendanceNote('${m['reason']}'),
      AttendanceButton(
        title: _open == id ? 'Close' : 'Offer make-up',
        outlined: true,
        onPressed: () => _choose(id),
      ),
      if (_open == id) ...[
        AttendanceButton(
          title: _date == null ? 'Choose date' : niceDate(toApiDate(_date!)),
          outlined: true,
          onPressed: _pickDate,
        ),
        AttendanceButton(
          title: _start == null ? 'Choose start time' : 'Starts ${_start!.format(context)}',
          outlined: true,
          onPressed: () => _pickTime(start: true),
        ),
        AttendanceButton(
          title: _end == null ? 'Choose end time' : 'Ends ${_end!.format(context)}',
          outlined: true,
          onPressed: () => _pickTime(start: false),
        ),
        AttendanceButton(title: 'Send to student', busy: _busy, onPressed: () => _send(id)),
      ],
    ]);
  }
}
