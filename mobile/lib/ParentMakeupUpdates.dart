import 'package:flutter/material.dart';
import 'package:house_of_tutor/MakeupClassDetail.dart';
import 'package:house_of_tutor/services/attendance_service.dart';
import 'package:house_of_tutor/services/in_app_notification_service.dart';

const Color _teal = Color(0xFF009688);

/// Only the make-up class notifications of the signed in parent.
Future<List<InAppNotification>> _loadMakeupNotifications() async =>
    (await InAppNotificationService.fetchMine())
        .where((n) => n.notificationType.toLowerCase().startsWith('makeup'))
        .toList();

/// Parent dashboard button that shows how many make-up notifications are new.
class MakeupUpdatesBanner extends StatefulWidget {
  const MakeupUpdatesBanner({super.key});

  @override
  State<MakeupUpdatesBanner> createState() => _MakeupUpdatesBannerState();
}

class _MakeupUpdatesBannerState extends State<MakeupUpdatesBanner> {
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await _loadMakeupNotifications();
      if (mounted) setState(() => _count = items.where((n) => !n.isRead).length);
    } catch (_) {
      // The button still opens the list, which shows the error.
    }
  }

  Future<void> _open() async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const ParentMakeupUpdates()));
    if (!mounted) return;
    await NotificationCountStore.refresh();
    await _load();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: _open,
          style: OutlinedButton.styleFrom(foregroundColor: _teal),
          icon: const Icon(Icons.event_repeat, size: 18),
          label: Text(_count > 0
              ? 'Make-up class notifications ($_count new)'
              : 'Make-up class notifications'),
        ),
      );
}

class ParentMakeupUpdates extends StatefulWidget {
  const ParentMakeupUpdates({super.key});

  @override
  State<ParentMakeupUpdates> createState() => _ParentMakeupUpdatesState();
}

class _ParentMakeupUpdatesState extends State<ParentMakeupUpdates> {
  List<InAppNotification> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await _loadMakeupNotifications();
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e'.replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error'.replaceFirst('Exception: ', ''))));
  }

  Future<void> _open(InAppNotification item) async {
    try {
      if (!item.isRead) {
        await InAppNotificationService.markRead(item.notificationId);
      }
    } catch (e) {
      if (mounted) _showError(e);
    }
    if (!mounted) return;
    final id = item.actionId;
    if (item.actionRoute?.toLowerCase() == 'makeupdetail' && id != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MakeupClassDetail(
              makeupClassId: id, role: AttendanceRole.parent),
        ),
      );
    }
    if (mounted) await _load();
  }

  Future<void> _readAll() async {
    try {
      // Only the make-up ones, so other notifications stay unread.
      await Future.wait([
        for (final item in _items)
          if (!item.isRead)
            InAppNotificationService.markRead(item.notificationId),
      ]);
    } catch (e) {
      if (mounted) _showError(e);
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Make-Up Notifications')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _teal))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (_error != null) ...[
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                    TextButton(onPressed: _load, child: const Text('Retry')),
                  ] else ...[
                    if (_items.any((n) => !n.isRead))
                      OutlinedButton(
                        onPressed: _readAll,
                        child: const Text('Mark all as read'),
                      ),
                    if (_items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: Text('No notifications.')),
                      ),
                    for (final item in _items)
                      Card(
                        child: ListTile(
                          onTap: () => _open(item),
                          leading: Icon(
                            item.isRead ? Icons.event_repeat : Icons.circle,
                            size: item.isRead ? 20 : 10,
                            color: item.isRead ? Colors.grey : Colors.red,
                          ),
                          title: Text(item.title),
                          subtitle: Text([
                            item.message,
                            if (item.createdAt != null)
                              '${item.createdAt!.day}/${item.createdAt!.month}/${item.createdAt!.year}',
                          ].join('\n')),
                        ),
                      ),
                  ],
                ],
              ),
            ),
    );
  }
}
