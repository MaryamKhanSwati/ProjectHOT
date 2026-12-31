import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/TicketDetail.dart';
import 'package:house_of_tutor/services/academic_service.dart';

const List<String> _views = ['Questions', 'My tickets', 'New ticket'];

class _Help {
  const _Help(this.faqs, this.tickets, this.categories);

  final List<Map<String, dynamic>> faqs;
  final List<Map<String, dynamic>> tickets;
  final List<String> categories;
}

/// Common questions and support tickets of a student, tutor or parent.
class HelpCenter extends StatefulWidget {
  const HelpCenter({super.key});

  @override
  State<HelpCenter> createState() => _HelpCenterState();
}

class _HelpCenterState extends State<HelpCenter> {
  String _view = _views.first;
  dynamic _openFaq;

  Future<_Help> _load() async {
    final results = await Future.wait([
      AcademicService.get('/api/Support/faqs'),
      AcademicService.get('/api/Support/tickets'),
      AcademicService.get('/api/Support/categories'),
    ]);
    return _Help(maps(results[0]), maps(results[1]), texts(results[2]));
  }

  void _openTicket(dynamic ticketId) => openAttendancePage(
      context, TicketDetail(ticketId: (ticketId as num).toInt()));

  @override
  Widget build(BuildContext context) => RefScreen<_Help>(
        title: 'Help Center',
        load: _load,
        builder: (context, data, reload, loading) => [
          AttendanceTabs(
              options: _views,
              value: _view,
              onChanged: (view) => setState(() => _view = view)),
          if (_view == 'Questions') ...[
            if (data.faqs.isEmpty)
              const AttendanceEmpty('No questions have been added yet.'),
            for (final faq in data.faqs)
              AttendanceCard(
                onTap: () => setState(() => _openFaq =
                    _openFaq == faq['faqId'] ? null : faq['faqId']),
                children: [
                  AttendanceTitle('${faq['question']}'),
                  _openFaq == faq['faqId']
                      ? RefBody('${faq['answer']}')
                      : const AttendanceNote('Tap to read the answer'),
                ],
              ),
          ] else if (_view == 'My tickets') ...[
            if (data.tickets.isEmpty)
              const AttendanceEmpty('You have no tickets.'),
            for (final ticket in data.tickets)
              AttendanceCard(
                onTap: () => _openTicket(ticket['ticketId']),
                children: [
                  AttendanceTitle('${ticket['subject']}'),
                  AttendanceNote(
                      '#${ticket['ticketId']} · ${ticket['category']} · ${localDateTime(ticket['updatedAt'])}'),
                  RefBadge('${ticket['status']}'),
                ],
              ),
          ] else
            _NewTicket(
              categories: data.categories,
              onSent: (ticketId) {
                setState(() => _view = 'My tickets');
                reload();
                _openTicket(ticketId);
              },
            ),
        ],
      );
}

class _NewTicket extends StatefulWidget {
  const _NewTicket({required this.categories, required this.onSent});

  final List<String> categories;
  final ValueChanged<dynamic> onSent;

  @override
  State<_NewTicket> createState() => _NewTicketState();
}

class _NewTicketState extends State<_NewTicket> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  String? _category;
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      final result = asMap(await AcademicService.post('/api/Support/tickets', {
        'category': _category,
        'subject': _subject.text,
        'message': _message.text,
      }));
      if (!mounted) return;
      await showNotice(context, 'Sent', '${result['message']}');
      if (mounted) widget.onSent(result['ticketId']);
    } catch (error) {
      if (mounted) await showNotice(context, 'Not sent', error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    void changed(String _) => setState(() {});
    final ready = _category != null &&
        _subject.text.trim().isNotEmpty &&
        _message.text.trim().isNotEmpty;
    return AttendanceCard(children: [
      const AttendanceTitle('Ask the Admin'),
      const AttendanceNote('For a problem with a person, use Complaints instead.'),
      const SizedBox(height: 10),
      AttendanceDropdown<String>(
        label: 'Category',
        placeholder: 'Select a category',
        options: [
          for (final value in widget.categories) AttendanceOption(value, value),
        ],
        selected: [?_category],
        onChanged: (values) => setState(() => _category = values.first),
      ),
      RefInput(
          label: 'Subject',
          controller: _subject,
          maxLength: 150,
          onChanged: changed),
      RefInput(
          label: 'Message',
          controller: _message,
          multiline: true,
          maxLength: 2000,
          onChanged: changed),
      AttendanceButton(
          title: 'Send ticket', busy: _busy, onPressed: ready ? _send : null),
    ]);
  }
}
