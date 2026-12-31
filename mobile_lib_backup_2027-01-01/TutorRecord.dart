import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart' show confirmAcademic;
import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:house_of_tutor/Punctuality.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

// The tutor's own warnings, and the late or missed classes they can accept or
// dispute.

class TutorRecord extends StatelessWidget {
  const TutorRecord({super.key});

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: 'Punctuality & Warnings',
        load: () async => Map<String, dynamic>.from(await AcademicService.get(
            '/api/TutorPerformance/tutor/my-record') as Map),
        builder: (context, data, reload, loading) {
          final warnings = maps(data['warnings']);
          final incidents = maps(data['incidents']);
          return [
            const AttendanceSection('Warnings'),
            if (warnings.isEmpty) const AttendanceEmpty('No warnings.'),
            for (final w in warnings)
              AttendanceCard(children: [
                AttendanceTitle('${w['category']}'),
                AttendanceNote('${w['reason']}'),
                AttendanceNote(
                    '${niceDate('${w['createdAt']}')} · ${w['status']}'
                    '${w['status'] == 'Open' && w['monitoringUntil'] != null ? ' · improve by ${niceDate('${w['monitoringUntil']}')}' : ''}'),
              ]),
            const AttendanceSection('Late and missed classes'),
            if (incidents.isEmpty) const AttendanceEmpty('Nothing recorded.'),
            for (final i in incidents)
              _Incident(
                key: ValueKey(i['incidentId']),
                item: i,
                onSaved: reload,
              ),
          ];
        },
      );
}

class _Incident extends StatefulWidget {
  const _Incident({super.key, required this.item, required this.onSaved});

  final Map<String, dynamic> item;
  final Future<void> Function() onSaved;

  @override
  State<_Incident> createState() => _IncidentState();
}

class _IncidentState extends State<_Incident> {
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _reply(bool accept) async {
    if (accept) {
      final yes = await confirmAcademic(
          context, 'Accept this?', 'It is then recorded as confirmed.');
      if (!yes || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final result = await AcademicService.put(
          '/api/TutorPerformance/tutor/incidents/${widget.item['incidentId']}/reply',
          {'accept': accept, 'note': _note.text.trim()});
      if (!mounted) return;
      await showNotice(context, 'Saved',
          '${result is Map ? result['message'] : 'Saved.'}');
      await widget.onSaved();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not saved', '$error');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return AttendanceCard(children: [
      AttendanceTitle(
          '${incidentTypes[item['incidentType']] ?? item['incidentType']}'
          '${item['incidentType'] == 'Absent' ? '' : ' · ${item['minutes']} min'}'),
      AttendanceNote(classMoment(
          item['classDate'], item['startTime'], item['endTime'])),
      AttendanceNote('${incidentStatuses[item['status']] ?? item['status']}'),
      if (item['reportNote'] != null)
        AttendanceNote('Student: ${item['reportNote']}'),
      if (item['tutorReply'] != null)
        AttendanceNote('Your reply: ${item['tutorReply']}'),
      if (item['canReply'] == true) ...[
        RefInput(
          label: 'Reply (needed to dispute)',
          controller: _note,
          multiline: true,
          maxLength: 500,
        ),
        AttendanceButton(
          title: 'Accept',
          busy: _busy,
          onPressed: () => _reply(true),
        ),
        AttendanceButton(
          title: 'Dispute',
          outlined: true,
          danger: true,
          onPressed: _busy ? null : () => _reply(false),
        ),
      ],
    ]);
  }
}
