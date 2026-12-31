import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/SlotClock.dart';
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

  bool _busy = false;

  /// A new key empties the steps after an offer is sent.
  int _sent = 0;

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

  Future<bool> _run(Future<dynamic> Function() action) async {
    if (_busy) return false;
    setState(() => _busy = true);
    final ok = await academicAction(context, action);
    if (!mounted) return ok;
    setState(() => _busy = false);
    _page.currentState?.reload();
    return ok;
  }

  Future<void> _offerMakeup(int requestId, Map<String, dynamic> body) async {
    final ok = await _run(() => AcademicService.post(
        '/api/IndividualMakeup/tutor/$requestId', body));
    if (ok && mounted) setState(() => _sent++);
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
            const AttendanceSection('Offer a make-up'),
            if (data.missed.isEmpty)
              const AttendanceEmpty('Nothing to make up.')
            else
              _OfferSteps(
                key: ValueKey(_sent),
                missed: data.missed,
                busy: _busy,
                onSend: _offerMakeup,
              ),
            if (data.missed.isNotEmpty)
              const AttendanceSection('Missed classes without a make-up'),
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
      if (o['topics'] is List && (o['topics'] as List).isNotEmpty)
        AttendanceNote('Topics: ${(o['topics'] as List).join(', ')}'),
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

  Widget _missed(Map<String, dynamic> m) => AttendanceCard(children: [
        AttendanceTitle('${m['studentName']} · ${m['courseTitle']}'),
        AttendanceNote('${niceDate('${m['classDate']}')}, ${m['time']}'),
        AttendanceNote('${m['reason']}'),
      ]);
}

/// Subject, student, missed topics, then date and time slot.
/// One make-up replaces one missed class.
class _OfferSteps extends StatefulWidget {
  const _OfferSteps({
    super.key,
    required this.missed,
    required this.busy,
    required this.onSend,
  });

  final List<Map<String, dynamic>> missed;
  final bool busy;
  final Future<void> Function(int requestId, Map<String, dynamic> body) onSend;

  @override
  State<_OfferSteps> createState() => _OfferStepsState();
}

class _OfferStepsState extends State<_OfferSteps> {
  int? _courseId;
  int? _studentId;
  List<int> _topicIds = [];
  DateTime? _date;
  String _start = '';

  static List<Map<String, dynamic>> _unique(
          Iterable<Map<String, dynamic>> list, String key) =>
      {for (final row in list) row[key]: row}.values.toList();

  static List<Map<String, dynamic>> _topicsOf(Map<String, dynamic> row) =>
      rows(row['topics']);

  List<Map<String, dynamic>> _ofCourse(int? courseId) =>
      widget.missed.where((m) => m['courseId'] == courseId).toList();

  void _chooseStudent(int? id) {
    _studentId = id;
    _topicIds = [];
  }

  void _chooseCourse(int id) => setState(() {
        _courseId = id;
        final students = _unique(_ofCourse(id), 'studentId');
        _chooseStudent(
            students.length == 1 ? students.first['studentId'] as int : null);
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

  Future<void> _send(Map<String, dynamic>? target, List<int> chosen) async {
    if (target == null) {
      return showAttendanceMessage(context, 'Select at least one missed topic.',
          error: true);
    }
    final date = _date, slot = slotOf(_start);
    if (date == null || slot == null) {
      return showAttendanceMessage(context, 'Select the date and time slot.',
          error: true);
    }
    await widget.onSend(target['requestId'] as int, {
      'classDate': toApiDate(date),
      'startTime': slot.start,
      'endTime': slot.end,
      'topicIds': chosen,
    });
  }

  @override
  Widget build(BuildContext context) {
    final ofCourse = _ofCourse(_courseId);
    // Absent classes before leave classes, the oldest first.
    final classes = ofCourse.where((m) => m['studentId'] == _studentId).toList()
      ..sort((a, b) {
        final leave =
            (a['onLeave'] == true ? 1 : 0) - (b['onLeave'] == true ? 1 : 0);
        return leave != 0
            ? leave
            : '${a['classDate']}'.compareTo('${b['classDate']}');
      });
    final topics = _unique(classes.expand(_topicsOf), 'topicId');
    // Only what is still listed counts, so a reload cannot leave an old choice.
    final chosen = _topicIds
        .where((id) => topics.any((t) => t['topicId'] == id))
        .toList();
    Map<String, dynamic>? target;
    for (final c in classes) {
      if (topics.isEmpty ||
          _topicsOf(c).any((t) => chosen.contains(t['topicId']))) {
        target = c;
        break;
      }
    }

    return AttendanceCard(children: [
      AttendanceDropdown<int>(
        label: '1. Subject',
        placeholder: 'Select subject',
        selected: [if (_courseId != null) _courseId!],
        onChanged: (ids) => _chooseCourse(ids.first),
        options: [
          for (final m in _unique(widget.missed, 'courseId'))
            AttendanceOption(m['courseId'] as int, '${m['courseTitle']}'),
        ],
      ),
      if (_courseId != null)
        AttendanceDropdown<int>(
          label: '2. Student',
          placeholder: 'Select student',
          selected: [if (_studentId != null) _studentId!],
          onChanged: (ids) => setState(() => _chooseStudent(ids.first)),
          options: [
            for (final m in _unique(ofCourse, 'studentId'))
              AttendanceOption(m['studentId'] as int, '${m['studentName']}'),
          ],
        ),
      if (topics.isNotEmpty)
        AttendanceDropdown<int>(
          label: '3. Missed topics',
          placeholder: 'Select one or more',
          multiple: true,
          selected: chosen,
          onChanged: (ids) => setState(() => _topicIds = ids),
          options: [
            for (final t in topics)
              AttendanceOption(t['topicId'] as int, '${t['topicName']}'),
          ],
        ),
      if (classes.isNotEmpty && topics.isEmpty)
        const AttendanceNote(
            'No topics to choose. The make-up is for the missed class.'),
      if (target != null) ...[
        AttendanceNote(
            'Replaces the class of ${niceDate('${target['classDate']}')}, '
            '${target['time']} (${target['reason']}).'),
        AttendanceField(
          label: 'Date',
          value: _date == null ? null : niceDate(toApiDate(_date!)),
          placeholder: 'Select',
          icon: Icons.calendar_today_outlined,
          onTap: _pickDate,
        ),
        SlotClock(
            value: _start, onChanged: (v) => setState(() => _start = v)),
        AttendanceButton(
          title: 'Send to student',
          busy: widget.busy,
          onPressed: () => _send(target, chosen),
        ),
      ],
    ]);
  }
}
