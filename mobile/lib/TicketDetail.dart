import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart' show confirmAcademic;
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/auth_store.dart';

/// One ticket, used by students, tutors and parents, and by the Admin.
class TicketDetail extends StatefulWidget {
  const TicketDetail({super.key, required this.ticketId});

  final int ticketId;

  @override
  State<TicketDetail> createState() => _TicketDetailState();
}

class _TicketDetailState extends State<TicketDetail> {
  final _message = TextEditingController();
  bool _isAdmin = false;
  bool _busy = false;

  String get _path => '/api/Support/tickets/${widget.ticketId}';

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _load() async {
    await AuthStore.instance.hydrate();
    _isAdmin = AuthStore.instance.role?.toLowerCase() == 'admin';
    return asMap(await AcademicService.get(_path));
  }

  Future<void> _send(Future<void> Function() reload) async {
    setState(() => _busy = true);
    try {
      await AcademicService.post('$_path/replies', {'message': _message.text});
      _message.clear();
      await reload();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not sent', error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close(Future<void> Function() reload) async {
    final confirmed = await confirmAcademic(
        context, 'Close this ticket?', 'Nobody can reply after it is closed.');
    if (!confirmed || !mounted) return;
    final done = await runFeatureAction(
        context, () => AcademicService.put('$_path/close', null));
    if (done) await reload();
  }

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: 'Ticket #${widget.ticketId}',
        load: _load,
        builder: (context, ticket, reload, loading) => [
          AttendanceCard(children: [
            AttendanceTitle('${ticket['subject']}'),
            AttendanceNote(
                '${ticket['category']} · ${localDateTime(ticket['createdAt'])}'),
            if (_isAdmin)
              AttendanceNote('${ticket['userRole']} ${ticket['userName']}'),
            RefBadge('${ticket['status']}'),
          ]),
          for (final reply in maps(ticket['replies']))
            AttendanceCard(
              color: reply['isAdmin'] == true ? refLightGreen : Colors.white,
              children: [
                AttendanceNote(
                    '${reply['isAdmin'] == true ? 'Admin' : _isAdmin ? ticket['userName'] : 'You'} · ${localDateTime(reply['createdAt'])}'),
                RefBody('${reply['message']}'),
              ],
            ),
          if (ticket['status'] != 'Closed')
            AttendanceCard(children: [
              RefInput(
                  label: 'Reply',
                  controller: _message,
                  multiline: true,
                  maxLength: 2000,
                  onChanged: (_) => setState(() {})),
              AttendanceButton(
                  title: 'Send reply',
                  busy: _busy,
                  onPressed: _message.text.trim().isEmpty
                      ? null
                      : () => _send(reload)),
              AttendanceButton(
                  title: 'Close ticket',
                  outlined: true,
                  danger: true,
                  onPressed: _busy ? null : () => _close(reload)),
            ]),
        ],
      );
}
