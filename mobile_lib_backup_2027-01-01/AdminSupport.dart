import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart' show confirmAcademic;
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/TicketDetail.dart';
import 'package:house_of_tutor/services/academic_service.dart';

const List<String> _views = ['Tickets', 'Questions'];
const List<AttendanceOption<String>> _audiences = [
  AttendanceOption('All', 'Everyone'),
  AttendanceOption('Student', 'Students'),
  AttendanceOption('Tutor', 'Tutors'),
  AttendanceOption('Parent', 'Parents'),
];
const List<AttendanceOption<String>> _statuses = [
  AttendanceOption('Open', 'Open (waiting for you)'),
  AttendanceOption('Answered', 'Answered'),
  AttendanceOption('Closed', 'Closed'),
];

class AdminSupport extends StatefulWidget {
  const AdminSupport({super.key});

  @override
  State<AdminSupport> createState() => _AdminSupportState();
}

class _AdminSupportState extends State<AdminSupport> {
  String _view = _views.first;

  @override
  Widget build(BuildContext context) => RefPage(title: 'Help Center', children: [
        AttendanceTabs(
            options: _views,
            value: _view,
            onChanged: (view) => setState(() => _view = view)),
        _view == 'Tickets' ? const _Tickets() : const _Questions(),
      ]);
}

/// Error, "Loading..." or the list of one tab.
List<Widget> _states(List<Map<String, dynamic>>? data, String? error,
        String empty, List<Widget> Function(List<Map<String, dynamic>>) rows) =>
    error != null
        ? [Text(error, style: const TextStyle(color: refDanger))]
        : data == null
            ? [const AttendanceEmpty('Loading...')]
            : data.isEmpty
                ? [AttendanceEmpty(empty)]
                : rows(data);

class _Tickets extends StatefulWidget {
  const _Tickets();

  @override
  State<_Tickets> createState() => _TicketsState();
}

class _TicketsState extends State<_Tickets> {
  String _status = 'Open';

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AttendanceDropdown<String>(
            label: 'Status',
            placeholder: '',
            options: _statuses,
            selected: [_status],
            onChanged: (values) => setState(() => _status = values.first),
          ),
          RefLoad<List<Map<String, dynamic>>>(
            loadKey: _status,
            load: () async => maps(await AcademicService.get(
                '/api/Support/tickets?status=$_status')),
            builder: (context, data, error, loading, reload) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _states(
                data,
                error,
                'No tickets here.',
                (tickets) => [
                  for (final ticket in tickets)
                    AttendanceCard(
                      onTap: () => openAttendancePage(
                          context,
                          TicketDetail(
                              ticketId: (ticket['ticketId'] as num).toInt())),
                      children: [
                        AttendanceTitle('${ticket['subject']}'),
                        AttendanceNote(
                            '#${ticket['ticketId']} · ${ticket['userRole']} ${ticket['userName']}'),
                        AttendanceNote(
                            '${ticket['category']} · ${localDateTime(ticket['updatedAt'])}'),
                        RefBadge('${ticket['status']}'),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      );
}

class _Questions extends StatefulWidget {
  const _Questions();

  @override
  State<_Questions> createState() => _QuestionsState();
}

class _QuestionsState extends State<_Questions> {
  /// The question being written; an empty map for a new one.
  Map<String, dynamic>? _editing;

  Future<void> _remove(
      Map<String, dynamic> faq, Future<void> Function() reload) async {
    final confirmed = await confirmAcademic(
        context, 'Delete this question?', '${faq['question']}');
    if (!confirmed || !mounted) return;
    final done = await runFeatureAction(context,
        () => AcademicService.delete('/api/Support/faqs/${faq['faqId']}'));
    if (done) await reload();
  }

  @override
  Widget build(BuildContext context) {
    final editing = _editing;
    if (editing != null) {
      return _FaqForm(faq: editing, onDone: () => setState(() => _editing = null));
    }
    return RefLoad<List<Map<String, dynamic>>>(
      load: () async =>
          maps(await AcademicService.get('/api/Support/faqs')),
      builder: (context, data, error, loading, reload) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AttendanceButton(
              title: 'Add a question',
              onPressed: () => setState(() => _editing = {})),
          const SizedBox(height: 8),
          ..._states(
            data,
            error,
            'No questions yet.',
            (faqs) => [
              for (final faq in faqs)
                AttendanceCard(children: [
                  AttendanceTitle('${faq['question']}'),
                  RefBody('${faq['answer']}'),
                  AttendanceNote(
                      'Seen by: ${_audiences.where((a) => a.value == faq['audience']).map((a) => a.label).join()}'),
                  RefButtonRow(
                    AttendanceButton(
                        title: 'Edit',
                        outlined: true,
                        onPressed: () => setState(() => _editing = faq)),
                    AttendanceButton(
                        title: 'Delete',
                        outlined: true,
                        danger: true,
                        onPressed: () => _remove(faq, reload)),
                  ),
                ]),
            ],
          ),
        ],
      ),
    );
  }
}

class _FaqForm extends StatefulWidget {
  const _FaqForm({required this.faq, required this.onDone});

  final Map<String, dynamic> faq;

  /// Saved or cancelled: the list comes back and loads again.
  final VoidCallback onDone;

  @override
  State<_FaqForm> createState() => _FaqFormState();
}

class _FaqFormState extends State<_FaqForm> {
  late final _question =
      TextEditingController(text: '${widget.faq['question'] ?? ''}');
  late final _answer =
      TextEditingController(text: '${widget.faq['answer'] ?? ''}');
  late String _audience = '${widget.faq['audience'] ?? 'All'}';
  bool _busy = false;

  @override
  void dispose() {
    _question.dispose();
    _answer.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final id = widget.faq['faqId'];
    final body = {
      'question': _question.text,
      'answer': _answer.text,
      'audience': _audience,
    };
    final saved = await runFeatureAction(
        context,
        () => id == null
            ? AcademicService.post('/api/Support/faqs', body)
            : AcademicService.put('/api/Support/faqs/$id', body));
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    void changed(String _) => setState(() {});
    final ready =
        _question.text.trim().isNotEmpty && _answer.text.trim().isNotEmpty;
    return AttendanceCard(children: [
      AttendanceTitle(
          widget.faq['faqId'] != null ? 'Edit question' : 'New question'),
      const SizedBox(height: 10),
      RefInput(
          label: 'Question',
          controller: _question,
          maxLength: 300,
          onChanged: changed),
      RefInput(
          label: 'Answer',
          controller: _answer,
          multiline: true,
          maxLength: 2000,
          onChanged: changed),
      AttendanceDropdown<String>(
        label: 'Who can see it',
        placeholder: '',
        options: _audiences,
        selected: [_audience],
        onChanged: (values) => setState(() => _audience = values.first),
      ),
      AttendanceButton(
          title: 'Save', busy: _busy, onPressed: ready ? _save : null),
      AttendanceButton(
          title: 'Cancel',
          outlined: true,
          onPressed: _busy ? null : widget.onDone),
    ]);
  }
}
