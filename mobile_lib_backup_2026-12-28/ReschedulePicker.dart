import 'package:flutter/material.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/format_slot.dart';

const _teal = Color(0xFF168F7B);
const _text = Color(0xFF253238);
const _muted = Color(0xFF78868B);
const _border = Color(0xFFE7EDEF);

/// Lets a student move a class to one of the slots that are free for both the
/// student and the tutor. Returns the server's message when a request was sent.
Future<String?> showReschedulePicker(
  BuildContext context, {
  required int requestId,
  required bool isReschedule,
  required String courseName,
  required String tutorName,
}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ReschedulePicker(
        requestId: requestId,
        isReschedule: isReschedule,
        courseName: courseName,
        tutorName: tutorName,
      ),
    );

class ReschedulePicker extends StatefulWidget {
  const ReschedulePicker({
    super.key,
    required this.requestId,
    required this.isReschedule,
    required this.courseName,
    required this.tutorName,
  });

  final int requestId;
  final bool isReschedule;
  final String courseName;
  final String tutorName;

  @override
  State<ReschedulePicker> createState() => _ReschedulePickerState();
}

class _ReschedulePickerState extends State<ReschedulePicker> {
  List<Map<String, dynamic>>? _slots;
  String? _error;
  int? _chosen;
  bool _sending = false;

  String get _type => widget.isReschedule ? 'Reschedule' : 'Preschedule';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final response = await ApiClient.get(
        '/api/Student/available-slots/${widget.requestId}/$_type');
    if (!mounted) return;
    final body = response.statusCode == 200
        ? await ApiClient.decodeJson(response)
        : null;
    if (!mounted) return;
    setState(() {
      if (body is Map) {
        _slots = [
          for (final slot in body['availableSlots'] as List? ?? const [])
            Map<String, dynamic>.from(slot as Map)
        ];
      } else {
        _error = ApiClient.messageFromBody(response.body) ??
            'Could not load the free slots.';
      }
    });
  }

  Future<void> _send() async {
    final slot = _slots![_chosen!];
    setState(() {
      _sending = true;
      _error = null;
    });
    final response = await ApiClient.post(
      '/api/Student/create-${_type.toLowerCase()}',
      {
        'parentRequestId': widget.requestId,
        'newClassDate': slot['classDate'],
        'day': slot['day'],
        'time': slot['time'],
      },
    );
    if (!mounted) return;
    final message = ApiClient.messageFromBody(response.body);
    if (response.statusCode == 200) {
      Navigator.pop(context, message ?? 'Request sent.');
      return;
    }
    setState(() {
      _sending = false;
      _error = message ?? 'The request could not be sent.';
    });
  }

  String _date(Object? value) {
    final date = DateTime.tryParse('$value');
    if (date == null) return '$value';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final slots = _slots;
    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.isReschedule
                    ? 'Re-Schedule Class'
                    : 'Pre-Schedule Class',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800, color: _text),
              ),
              const SizedBox(height: 4),
              Text('${widget.courseName} with ${widget.tutorName}',
                  style: const TextStyle(fontSize: 13, color: _muted)),
              const SizedBox(height: 14),
              if (slots == null && _error == null)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(
                      child: CircularProgressIndicator(color: _teal)),
                )
              else if (slots != null && slots.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    widget.isReschedule
                        ? 'No free slot on this weekday for both you and your tutor.'
                        : 'There is no earlier free date for this class. '
                            'A class that is today cannot be moved earlier; '
                            'pre-schedule an upcoming class from All Classes.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _muted, height: 1.4),
                  ),
                )
              else if (slots != null)
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: slots.length,
                    itemBuilder: (context, i) {
                      final selected = _chosen == i;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: selected ? const Color(0xFFE8F5F2) : null,
                          borderRadius: BorderRadius.circular(12),
                          border:
                              Border.all(color: selected ? _teal : _border),
                        ),
                        child: ListTile(
                          dense: true,
                          onTap: _sending
                              ? null
                              : () => setState(() => _chosen = i),
                          leading: Icon(
                              selected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              color: selected ? _teal : _muted),
                          title: Text(_date(slots[i]['classDate']),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, color: _text)),
                          subtitle: Text(
                              formatSlot(slots[i]['day'], slots[i]['time'])),
                        ),
                      );
                    },
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!,
                      style: const TextStyle(color: Color(0xFFD64545))),
                ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _teal,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _chosen == null || _sending ? null : _send,
                child: Text(_sending ? 'Sending...' : 'Send Request'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
