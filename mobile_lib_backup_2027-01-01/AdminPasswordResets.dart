import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart' show confirmAcademic;
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:url_launcher/url_launcher.dart';

const List<String> _views = ['Waiting', 'Closed'];

class AdminPasswordResets extends StatefulWidget {
  const AdminPasswordResets({super.key});

  @override
  State<AdminPasswordResets> createState() => _AdminPasswordResetsState();
}

class _AdminPasswordResetsState extends State<AdminPasswordResets> {
  String _view = _views.first;

  Future<void> _decide(Map<String, dynamic> item, bool approve,
      Future<void> Function() reload) async {
    final confirmed = await confirmAcademic(
      context,
      approve ? 'Approve this reset?' : 'Reject this reset?',
      approve
          ? 'Approve only if ${item['fullName']} read the code ${item['callCode']} on the phone.'
          : 'The user will have to send a new request.',
    );
    if (!confirmed || !mounted) return;
    final done = await runFeatureAction(
        context,
        () => AcademicService.put(
            '/api/PasswordReset/admin/${item['resetId']}/decision',
            {'approve': approve}));
    if (done) await reload();
  }

  @override
  Widget build(BuildContext context) =>
      RefScreen<List<Map<String, dynamic>>>(
        title: 'Password Resets',
        load: () async => maps(
            await AcademicService.get('/api/PasswordReset/admin')),
        builder: (context, items, reload, loading) {
          final shown = items
              .where((i) => (i['status'] == 'Pending') == (_view == 'Waiting'))
              .toList();
          return [
            AttendanceTabs(
                options: _views,
                value: _view,
                onChanged: (view) => setState(() => _view = view)),
            if (shown.isEmpty) const AttendanceEmpty('No requests here.'),
            for (final item in shown)
              AttendanceCard(children: [
                AttendanceTitle('${item['fullName']}'),
                AttendanceNote('${item['role']} · ${item['email']}'),
                AttendanceNote(
                    'Asked on ${localDateTime(item['createdAt'])}'),
                if (item['status'] == 'Pending') ...[
                  AttendanceSection('Code: ${item['callCode']}'),
                  const AttendanceNote(
                      'Call the number below. The user must read this code to you.'),
                  AttendanceButton(
                      title: 'Call ${item['phone']}',
                      outlined: true,
                      onPressed: () => launchUrl(
                          Uri(scheme: 'tel', path: '${item['phone']}'))),
                  RefButtonRow(
                    AttendanceButton(
                        title: 'Reject',
                        danger: true,
                        outlined: true,
                        onPressed: () => _decide(item, false, reload)),
                    AttendanceButton(
                        title: 'Approve',
                        onPressed: () => _decide(item, true, reload)),
                  ),
                ] else
                  RefBadge('${item['status']}'),
              ]),
          ];
        },
      );
}
