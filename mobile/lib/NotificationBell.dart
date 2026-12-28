import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_of_tutor/NotificationScreen.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/in_app_notification_service.dart';

class NotificationBell extends StatelessWidget {
  const NotificationBell({
    super.key,
    this.color = const Color(0xFF1F2937),
    this.size = 26,
    this.onBeforeOpen,
  });

  final Color color;
  final double size;
  final Future<bool> Function()? onBeforeOpen;

  Future<void> _open(BuildContext context) async {
    final guard = onBeforeOpen;
    if (guard != null) {
      final allowed = await guard();
      if (!allowed) return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const NotificationScreen()),
    );
    await NotificationCountStore.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: NotificationCountStore.unreadCount,
      builder: (context, count, _) => IconButton(
        tooltip: count > 0 ? 'Notifications, $count unread' : 'Notifications',
        onPressed: () => _open(context),
        icon: SizedBox(
          width: size + 8,
          height: size + 8,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Center(
                child: Icon(Icons.notifications_none_rounded,
                    size: size, color: color),
              ),
              if (count > 0)
                Positioned(
                  right: -4,
                  top: -3,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1.2),
                    ),
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Home header shortcut to pre/re-schedule requests, with its own count
/// from GET /api/{role}/notification-badge-count.
class ScheduleRequestsButton extends StatefulWidget {
  const ScheduleRequestsButton({
    super.key,
    required this.role,
    required this.onOpen,
    this.color = const Color(0xFF1F2937),
  });

  /// Backend controller name: 'Student' or 'Tutor'.
  final String role;

  /// Opens the requests screen; completes when the user comes back.
  final Future<void> Function() onOpen;
  final Color color;

  @override
  State<ScheduleRequestsButton> createState() => _ScheduleRequestsButtonState();
}

class _ScheduleRequestsButtonState extends State<ScheduleRequestsButton> {
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await ApiClient.get(
        '/api/${widget.role}/notification-badge-count',
      );
      if (!mounted || response.statusCode != 200) return;
      final body = jsonDecode(response.body);
      final count = body is Map ? body['count'] : null;
      setState(() => _count = count is num ? count.toInt() : 0);
    } catch (e) {
      debugPrint('SCHEDULE REQUEST COUNT ERROR: $e');
    }
  }

  Future<void> _open() async {
    await widget.onOpen();
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Schedule requests',
      onPressed: _open,
      icon: Badge(
        isLabelVisible: _count > 0,
        label: Text(_count > 99 ? '99+' : '$_count'),
        backgroundColor: const Color(0xFFEF4444),
        child: Icon(Icons.event_note_rounded, color: widget.color),
      ),
    );
  }
}
