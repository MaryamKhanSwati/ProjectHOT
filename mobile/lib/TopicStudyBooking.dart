import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart'
    show FeatureDateField, showNotice;
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/TopicStudy.dart';
import 'package:house_of_tutor/services/academic_service.dart';

// Booking one-hour sessions on one topic. The tutor search screens work as usual;
// only when they are opened for a topic do the tutor cards offer this instead of
// weekly slots.

/// What the student asked for, carried into the tutor search.
class TopicRequestInfo {
  const TopicRequestInfo({
    required this.courseId,
    required this.topicId,
    required this.topicName,
    required this.level,
    required this.sessions,
    this.problem = '',
  });

  final int courseId;
  final int topicId;
  final String topicName;
  final String level;
  final int sessions;
  final String problem;
}

/// "Rs. 12,500"
String rupees(dynamic value) {
  final number = num.tryParse('${value ?? 0}') ?? 0;
  final parts = (number == number.roundToDouble()
          ? '${number.round()}'
          : number.toStringAsFixed(2))
      .split('.');
  final whole = parts.first
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return 'Rs. $whole${parts.length > 1 ? '.${parts[1]}' : ''}';
}

/// Every session has a date and a time.
bool sessionsComplete(List<Map<String, String>> slots, int count) =>
    slots.length == count &&
    slots.every((s) => s['date'] != null && s['time'] != null);

/// One row per session: a date, then one of the hours that are really free on it.
class SessionPicker extends StatefulWidget {
  const SessionPicker({
    super.key,
    required this.count,
    required this.loadSlots,
    required this.value,
    required this.onChanged,
  });

  final int count;
  final Future<dynamic> Function(String date) loadSlots;
  final List<Map<String, String>> value;
  final ValueChanged<List<Map<String, String>>> onChanged;

  @override
  State<SessionPicker> createState() => _SessionPickerState();
}

class _SessionPickerState extends State<SessionPicker> {
  final Map<String, List<String>> _free = {};
  String? _error;

  Map<String, String> _row(int i) =>
      i < widget.value.length ? widget.value[i] : const {};

  void _set(int index, Map<String, String> row) => widget.onChanged([
        for (var i = 0; i < widget.count; i++) i == index ? row : _row(i),
      ]);

  Future<void> _chooseDate(int index, String date) async {
    _set(index, {'date': date});
    setState(() => _error = null);
    if (_free.containsKey(date)) return;
    try {
      final data = await widget.loadSlots(date);
      if (!mounted) return;
      setState(() => _free[date] = [
            for (final s in (data as Map)['slots'] as List) '${s['time']}'
          ]);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  List<Widget> _session(int i) {
    final row = _row(i);
    final date = row['date'];
    // An hour taken by another session of this request is not offered twice.
    final taken = [
      for (var j = 0; j < widget.value.length; j++)
        if (j != i && widget.value[j]['date'] == date) widget.value[j]['time']
    ];
    final free = _free[date];
    final times = (free ?? const <String>[])
        .where((t) => !taken.contains(t))
        .toList();
    return [
      FeatureDateField(
        label: 'Session ${i + 1} date',
        value: date,
        firstDate: DateTime.now(),
        onChanged: (value) => _chooseDate(i, value),
      ),
      if (date != null && free != null && times.isEmpty)
        AttendanceNote('No free hour on ${niceDate(date)}. Choose another date.')
      else if (date != null)
        AttendanceDropdown<String>(
          label: 'Session ${i + 1} time',
          placeholder: free == null ? 'Loading...' : 'Choose a free hour',
          selected: [if (row['time'] != null) row['time']!],
          onChanged: (ids) => _set(i, {'date': date, 'time': ids.first}),
          options: [for (final t in times) AttendanceOption(t, t)],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < widget.count; i++) ..._session(i),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: refDanger)),
        ],
      );
}

/// Shown on a tutor card in place of the weekly slots.
class TopicBookingButton extends StatefulWidget {
  const TopicBookingButton({
    super.key,
    required this.tutorId,
    required this.tutorName,
    required this.topic,
  });

  final int tutorId;
  final String tutorName;
  final TopicRequestInfo topic;

  @override
  State<TopicBookingButton> createState() => _TopicBookingButtonState();
}

class _TopicBookingButtonState extends State<TopicBookingButton> {
  bool _busy = false;

  Future<void> _start() async {
    final topic = widget.topic;
    setState(() => _busy = true);
    try {
      final fee = await AcademicService.get('/api/Student/topic-study/slots'
          '?tutorId=${widget.tutorId}&courseId=${topic.courseId}&level=${topic.level}');
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => _BookingPage(
          tutorId: widget.tutorId,
          tutorName: widget.tutorName,
          topic: topic,
          fee: Map<String, dynamic>.from(fee as Map),
        ),
      ));
    } catch (error) {
      if (mounted) await showNotice(context, 'Topic request', '$error');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: AttendanceButton(
          title: 'Request ${widget.topic.sessions} session(s) on this topic',
          busy: _busy,
          onPressed: _start,
        ),
      );
}

class _BookingPage extends StatefulWidget {
  const _BookingPage({
    required this.tutorId,
    required this.tutorName,
    required this.topic,
    required this.fee,
  });

  final int tutorId;
  final String tutorName;
  final TopicRequestInfo topic;
  final Map<String, dynamic> fee;

  @override
  State<_BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<_BookingPage> {
  List<Map<String, String>> _slots = [];
  bool _busy = false;

  Future<void> _send() async {
    final topic = widget.topic;
    setState(() => _busy = true);
    try {
      final result =
          await AcademicService.post('/api/Student/topic-study', {
        'tutorId': widget.tutorId,
        'courseId': topic.courseId,
        'topicId': topic.topicId,
        'level': topic.level,
        'problem': topic.problem.isEmpty ? null : topic.problem,
        'slots': _slots,
      });
      if (!mounted) return;
      final navigator = Navigator.of(context);
      await showNotice(context, 'Request sent',
          '${result is Map ? result['message'] : 'Request sent.'}');
      openTopicStudy(navigator);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showNotice(context, 'Not sent', '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final topic = widget.topic;
    final fee = widget.fee;
    final normal = num.tryParse('${fee['normalHourlyFee']}') ?? 0;
    final multiplier = num.tryParse('${fee['multiplier']}') ?? 1;
    final total =
        (num.tryParse('${fee['hourlyFee']}') ?? 0) * topic.sessions;

    return RefPage(title: 'Topic request', children: [
      AttendanceCard(children: [
        AttendanceTitle(topic.topicName),
        AttendanceNote(
            '${widget.tutorName} · ${fee['teachingMode']} · ${topic.level}'),
        if (topic.problem.isNotEmpty) AttendanceNote(topic.problem),
      ]),
      SessionPicker(
        count: topic.sessions,
        loadSlots: (date) => AcademicService.get(
            '/api/Student/topic-study/slots?tutorId=${widget.tutorId}'
            '&courseId=${topic.courseId}&level=${topic.level}&date=$date'),
        value: _slots,
        onChanged: (value) => setState(() => _slots = value),
      ),
      AttendanceCard(children: [
        AttendanceTitle('Estimated fee: ${rupees(total)}'),
        AttendanceNote('Tutor fee ${rupees(normal)} per hour'),
        AttendanceNote(
            '${topic.sessions} session(s) × 1 hour = ${topic.sessions} hour(s)'),
        AttendanceNote(multiplier > 1
            ? "Extra charge: outside the tutor's radius, $multiplier× "
                '(${rupees(total - normal * topic.sessions)})'
            : 'No extra charges'),
        const AttendanceNote(
            'Nothing is charged now. You pay for attended classes under My Fee.'),
      ]),
      AttendanceButton(
        title: 'Send request',
        busy: _busy,
        onPressed: sessionsComplete(_slots, topic.sessions) ? _send : null,
      ),
      AttendanceButton(
        title: 'Close',
        outlined: true,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ]);
  }
}

/// The entry on the student's home.
class TopicHelpCard extends StatelessWidget {
  const TopicHelpCard({super.key});

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: AttendanceCard(
          onTap: () => Navigator.of(context).push(topicStudyRoute()),
          children: const [
            AttendanceTitle('Stuck on one topic?'),
            AttendanceNote('Ask a tutor to teach only that topic.'),
          ],
        ),
      );
}
