import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

/// Which kinds of notification the logged-in user wants.
class NotificationSettings extends StatefulWidget {
  const NotificationSettings({super.key});

  @override
  State<NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<NotificationSettings> {
  String? _saving;

  Future<void> _change(
      String category, bool value, Future<void> Function() reload) async {
    setState(() => _saving = category);
    try {
      await AcademicService.put('/api/NotificationPreference',
          {'category': category, 'isEnabled': value});
      await reload();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not saved', error.toString());
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) =>
      RefScreen<List<Map<String, dynamic>>>(
        title: 'Notification Settings',
        load: () async => maps(
            await AcademicService.get('/api/NotificationPreference')),
        builder: (context, groups, reload, loading) => [
          AttendanceCard(children: [
            for (final group in groups)
              MergeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    Expanded(child: RefBody('${group['label']}')),
                    Switch(
                      value: group['isEnabled'] == true,
                      thumbColor:
                          const WidgetStatePropertyAll<Color>(Colors.white),
                      trackColor: WidgetStateProperty.resolveWith((states) =>
                          states.contains(WidgetState.selected)
                              ? refPrimary
                              : refBorder),
                      trackOutlineColor: const WidgetStatePropertyAll<Color>(
                          Colors.transparent),
                      onChanged: _saving != null
                          ? null
                          : (value) => _change(
                              '${group['category']}', value, reload),
                    ),
                  ]),
                ),
              ),
          ]),
          const AttendanceNote(
              'Messages about your account, payments, requests, cancelled or moved classes and attendance to check are always sent.'),
        ],
      );
}
