import 'dart:async';

import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

const Duration _refresh = Duration(seconds: 5);

/// Parents see their children's tutors; tutors see their students' parents.
class ParentChatList extends StatelessWidget {
  const ParentChatList({super.key});

  @override
  Widget build(BuildContext context) =>
      RefScreen<List<Map<String, dynamic>>>(
        title: 'Messages',
        load: () async =>
            maps(await AcademicService.get('/api/ParentChat/contacts')),
        builder: (context, contacts, reload, loading) => [
          if (contacts.isEmpty)
            const AttendanceEmpty('There is nobody to write to yet.'),
          for (final contact in contacts)
            AttendanceCard(
              onTap: () => openAttendancePage(
                  context,
                  ParentChatThread(
                      otherUserId: (contact['otherUserId'] as num).toInt())),
              children: [
                AttendanceTitle('${contact['otherName']}'),
                AttendanceNote(
                    'About: ${texts(contact['children']).where((c) => c.isNotEmpty && c != 'null').join(', ')}'),
                AttendanceNote(
                    '${contact['lastMessage'] ?? 'No messages yet'}'),
                if (contact['lastMessageAt'] != null)
                  AttendanceNote(localDateTime(contact['lastMessageAt'])),
                if (((contact['unreadCount'] as num?) ?? 0) > 0)
                  RefBadge('Scheduled',
                      label: '${contact['unreadCount']} new'),
              ],
            ),
        ],
      );
}

class ParentChatThread extends StatefulWidget {
  const ParentChatThread({super.key, required this.otherUserId});

  final int otherUserId;

  @override
  State<ParentChatThread> createState() => _ParentChatThreadState();
}

class _ParentChatThreadState extends State<ParentChatThread> {
  final _text = TextEditingController();
  Map<String, dynamic>? _data;
  String? _error;
  bool _sending = false;
  bool _fetching = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    // New messages are fetched only while this screen is open.
    _timer = Timer.periodic(_refresh, (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      final visible = ModalRoute.of(context)?.isCurrent ?? true;
      if (visible &&
          !_fetching &&
          (state == null || state == AppLifecycleState.resumed)) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _fetching = true;
    try {
      final data = asMap(await AcademicService.get(
          '/api/ParentChat/messages/${widget.otherUserId}'));
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      _fetching = false;
    }
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await AcademicService.post('/api/ParentChat/messages',
          {'otherUserId': widget.otherUserId, 'messageText': text});
      _text.clear();
      await _load();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not sent', error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _bubble(Map<String, dynamic> message) {
    final mine = message['isMine'] == true;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: mine ? refPrimary : Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${message['messageText']}',
                style: TextStyle(
                    fontSize: 15, color: mine ? Colors.white : refText)),
            const SizedBox(height: 4),
            Text(localDateTime(message['sentAt']),
                style: TextStyle(
                    fontSize: 11, color: mine ? Colors.white : refMuted)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final messages = maps(data?['messages']).reversed.toList();
    final canSend = _text.text.trim().isNotEmpty && !_sending;

    return RefScaffold(
      title: '${data?['otherName'] ?? 'Messages'}',
      body: Column(children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(_error!, style: const TextStyle(color: refDanger)),
          ),
        Expanded(
          child: data == null
              ? (_error == null
                  ? const Center(child: AttendanceLoader())
                  : const SizedBox.shrink())
              : messages.isEmpty
                  ? const Align(
                      alignment: Alignment.topCenter,
                      child: AttendanceEmpty('Write the first message.'))
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(14),
                      itemCount: messages.length,
                      itemBuilder: (_, index) => _bubble(messages[index]),
                    ),
        ),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: refBorder)),
          ),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _text,
                onChanged: (_) => setState(() {}),
                minLines: 1,
                maxLines: 5,
                maxLength: 1000,
                style: const TextStyle(color: refText),
                decoration: InputDecoration(
                  hintText: 'Write a message',
                  hintStyle: const TextStyle(color: refPlaceholder),
                  counterText: '',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(color: refBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(color: refPrimary),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 2),
            IconButton(
              tooltip: 'Send',
              iconSize: 26,
              color: refPrimary,
              onPressed: canSend ? _send : null,
              icon: const Icon(Icons.send),
            ),
          ]),
        ),
      ]),
    );
  }
}
