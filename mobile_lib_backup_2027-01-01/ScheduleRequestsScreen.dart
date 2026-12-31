import 'package:flutter/material.dart';
import 'package:house_of_tutor/ScheduleUi.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/attendance_service.dart'
    show AttendanceService;

/// Reschedule and preschedule requests, for students and tutors.
class ScheduleRequestsScreen extends StatefulWidget {
  const ScheduleRequestsScreen({super.key, required this.role});

  /// 'Student' or 'Tutor' (also the backend controller name).
  final String role;

  @override
  State<ScheduleRequestsScreen> createState() => _ScheduleRequestsScreenState();
}

class _ScheduleRequestsScreenState extends State<ScheduleRequestsScreen> {
  static const _tabs = ['Pending', 'Accepted', 'Rejected', 'Expired'];
  static const _colors = {
    'Accepted': scheduleSuccess,
    'Rejected': scheduleDanger,
    'Pending': scheduleWarning,
    'Expired': scheduleSecondary,
  };

  final _page = GlobalKey<SchedulePageState<List<Map<String, dynamic>>>>();
  String _tab = 'Pending';
  int? _busyId;

  Future<List<Map<String, dynamic>>> _load() async {
    final body = await AttendanceService.read(
        ApiClient.get('/api/${widget.role}/schedule-requests'));
    return [
      for (final row in (body is Map ? body['requests'] : null) as List? ??
          const [])
        Map<String, dynamic>.from(row as Map),
    ];
  }

  static String _slot(Object? date, Object? time) => date == null
      ? 'Not available'
      : '${niceDate(date.toString())}, ${time ?? ''}';

  Future<void> _answer(Map<String, dynamic> request, bool accept) async {
    if (_busyId != null) return;
    final word = accept ? 'Accept' : 'Reject';
    final confirmed = await scheduleConfirm(
      context,
      '$word request',
      '${request['course']}: '
          '${_slot(request['proposedDate'], request['proposedTime'])}',
      confirm: word,
    );
    if (!confirmed || !mounted) return;

    final id = (request['requestId'] as num).toInt();
    setState(() => _busyId = id);
    try {
      final body = await AttendanceService.read(widget.role == 'Tutor'
          ? ApiClient.put(
              '/api/Tutor/${accept ? 'accept' : 'reject'}'
              '-re-and-pre-schedule-request/$id',
              null)
          : ApiClient.post(
              accept
                  ? '/api/Student/accept-'
                      '${'${request['type']}'.toLowerCase()}/$id'
                  : '/api/Student/reject-request/$id',
              null));
      if (!mounted) return;
      setState(() => _busyId = null);
      await scheduleAlert(
          context, word, '${body is Map ? body['message'] ?? '' : ''}');
    } catch (error) {
      if (mounted) {
        setState(() => _busyId = null);
        await scheduleAlert(context, 'Error', error.toString());
      }
    }
    if (!mounted) return;
    setState(() => _busyId = null);
    await _page.currentState?.reload();
  }

  Widget _card(Map<String, dynamic> r) {
    final role = widget.role;
    final status = '${r['status']}';
    final by = r['initiatedBy'];
    final id = (r['requestId'] as num?)?.toInt();
    final who = role == 'Student'
        ? 'Tutor'
        : r['isGroup'] == true
            ? 'Group'
            : 'Student';

    return ScheduleCard(children: [
      ScheduleTitle('${r['course'] ?? 'Class'} · ${r['type']}'),
      ScheduleBadge(label: status, color: _colors[status] ?? scheduleMuted),
      ScheduleSub('$who: ${r['otherName'] ?? ''}'),
      if (by != null)
        ScheduleSub('Requested by: ${by == role ? 'You ($role)' : by}'),
      ScheduleSub(
          'Original: ${_slot(r['originalDate'], r['originalTime'])}'),
      ScheduleSub(
          'Proposed: ${_slot(r['proposedDate'], r['proposedTime'])}'),
      if ('${r['roomName'] ?? ''}'.isNotEmpty)
        ScheduleSub('LT Room: ${r['roomName']}'),
      if (r['canRespond'] == true) ...[
        ScheduleButton(
          title: 'Accept',
          busy: _busyId == id,
          onPressed: _busyId != null ? null : () => _answer(r, true),
        ),
        ScheduleButton(
          title: 'Reject',
          outline: true,
          danger: true,
          onPressed: _busyId != null ? null : () => _answer(r, false),
        ),
      ] else if (status == 'Pending')
        ScheduleSub(r['waitingForOthers'] == true
            ? 'Waiting for the others to accept.'
            : 'Waiting for the other side.'),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return SchedulePage<List<Map<String, dynamic>>>(
      key: _page,
      title: 'Schedule Requests',
      load: _load,
      builder: (context, requests) {
        final shown = requests.where((r) => r['status'] == _tab).toList();
        return [
          ScheduleTabs(
            options: _tabs,
            value: _tab,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
          if (shown.isEmpty)
            ScheduleEmpty('No ${_tab.toLowerCase()} requests.')
          else
            for (final request in shown) _card(request),
        ];
      },
    );
  }
}
