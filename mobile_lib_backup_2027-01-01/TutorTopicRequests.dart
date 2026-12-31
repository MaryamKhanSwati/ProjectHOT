import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/TopicStudyBooking.dart';
import 'package:house_of_tutor/services/academic_service.dart';

/// Study requests for one topic, shown apart from course requests.
class TutorTopicRequests extends StatelessWidget {
  const TutorTopicRequests({super.key, this.refreshKey});

  /// The requests are loaded again when this changes.
  final Object? refreshKey;

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: RefLoad<List<Map<String, dynamic>>>(
          loadKey: refreshKey,
          load: () async =>
              maps(await AcademicService.get('/api/Tutor/topic-study')),
          builder: (context, data, error, loading, reload) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error != null && data == null)
                AttendanceNote('Topic requests could not be loaded: $error'),
              if (data != null && data.isNotEmpty)
                const AttendanceSection('Topic requests'),
              for (final r in data ?? const <Map<String, dynamic>>[])
                _TopicRequest(
                  key: ValueKey(r['topicRequestId']),
                  request: r,
                  reload: reload,
                ),
            ],
          ),
        ),
      );
}

class _TopicRequest extends StatefulWidget {
  const _TopicRequest(
      {super.key, required this.request, required this.reload});

  final Map<String, dynamic> request;
  final Future<void> Function() reload;

  @override
  State<_TopicRequest> createState() => _TopicRequestState();
}

class _TopicRequestState extends State<_TopicRequest> {
  final _text = TextEditingController();
  String? _mode; // "reject" or "suggest"
  List<Map<String, String>> _slots = [];
  bool _busy = false;

  String get _base =>
      '/api/Tutor/topic-study/${widget.request['topicRequestId']}';

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _change(String? mode) => setState(() {
        _mode = mode;
        _text.clear();
        _slots = [];
      });

  Future<void> _answer(String path, Map<String, dynamic> body) async {
    setState(() => _busy = true);
    try {
      final result = await AcademicService.put('$_base/$path', body);
      if (!mounted) return;
      _change(null);
      await showNotice(context, 'Topic request',
          '${result is Map ? result['message'] : 'Saved.'}');
    } catch (error) {
      if (mounted) await showNotice(context, 'Not done', '$error');
    }
    if (mounted) setState(() => _busy = false);
    await widget.reload();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final sessions = maps(r['sessions']);
    final count = (r['sessionCount'] as num?)?.toInt() ?? sessions.length;
    final busyTimes = sessions.any((s) => s['problem'] != null);
    final multiplier = num.tryParse('${r['feeMultiplier']}') ?? 1;
    final contact = [r['studentPhone'], r['studentEmail']]
        .where((v) => v != null && '$v'.isNotEmpty)
        .join(' · ');

    return AttendanceCard(children: [
      AttendanceNote(
          'TOPIC STUDY REQUEST${r['status'] == 'Suggested' ? ' · waiting for the student' : ''}'),
      AttendanceTitle('${r['topicName']}'),
      AttendanceNote('${r['courseName']} · ${r['level']}'),
      if (r['problem'] != null) AttendanceNote('Problem: ${r['problem']}'),
      AttendanceNote('Student: ${r['studentName']}'),
      AttendanceNote(contact),
      AttendanceNote('${r['teachingMode']}'
          '${r['distanceKm'] != null ? ' · student ${r['distanceKm']} km away' : ''}'
          '${multiplier > 1 ? ' · outside your radius ($multiplier× fee)' : ''}'),
      AttendanceNote(
          '$count session(s) × 1 hour = ${r['totalHours']} hour(s)'),
      for (final s in sessions) ...[
        AttendanceNote('${niceDate('${s['date']}')}, ${s['time']}'
            '${s['room'] != null ? ' · ${s['room']}' : ''}'),
        if (s['problem'] != null)
          AttendanceNote('Not available: ${s['problem']}'),
      ],
      AttendanceNote('Estimated fee ${rupees(r['estimatedFee'])}'),
      if (r['status'] == 'Pending' && _mode == null) ...[
        AttendanceButton(
          title: 'Accept',
          busy: _busy,
          onPressed: busyTimes ? null : () => _answer('accept', const {}),
        ),
        AttendanceButton(
          title: 'Suggest other times',
          outlined: true,
          onPressed: () => _change('suggest'),
        ),
      ],
      if (_mode == 'suggest') ...[
        SessionPicker(
          count: count,
          loadSlots: (date) =>
              AcademicService.get('$_base/slots?date=$date'),
          value: _slots,
          onChanged: (value) => setState(() => _slots = value),
        ),
        RefInput(
          label: 'Note to the student (optional)',
          controller: _text,
          maxLength: 500,
        ),
        AttendanceButton(
          title: 'Send these times',
          busy: _busy,
          onPressed: sessionsComplete(_slots, count)
              ? () =>
                  _answer('suggest', {'slots': _slots, 'note': _text.text})
              : null,
        ),
        AttendanceButton(
            title: 'Back', outlined: true, onPressed: () => _change(null)),
      ],
      if (_mode == 'reject') ...[
        RefInput(
          label: 'Why are you rejecting it?',
          controller: _text,
          maxLength: 500,
          onChanged: (_) => setState(() {}),
        ),
        AttendanceButton(
          title: 'Confirm rejection',
          danger: true,
          busy: _busy,
          onPressed: _text.text.trim().isEmpty
              ? null
              : () => _answer('reject', {'reason': _text.text.trim()}),
        ),
        AttendanceButton(
            title: 'Back', outlined: true, onPressed: () => _change(null)),
      ],
      if (_mode == null)
        AttendanceButton(
          title: 'Reject',
          outlined: true,
          danger: true,
          onPressed: _busy ? null : () => _change('reject'),
        ),
    ]);
  }
}
