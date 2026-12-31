import 'package:flutter/material.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

// ====================================================================
// SMALL HELPERS OF THE STUDY PLAN, EARLY WARNING AND MONITORING SCREENS
// (everything else comes from AttendanceWidgets / AcademicWidgets)
// ====================================================================

const Color featureAmber = Color(0xffb7791f);
const Color featureSuccess = Color(0xff218838);

/// One block that loads its own data, e.g. a dashboard card or a tab.
///
/// Loads again when [loadKey] changes. The previous data stays available
/// while loading or after an error.
class LoadSection<T> extends StatefulWidget {
  const LoadSection({
    super.key,
    required this.load,
    required this.builder,
    this.loadKey,
    this.reloadOnReturn = false,
  });

  final Future<T> Function() load;
  final Object? loadKey;

  /// Load again when a page that covered this one is closed.
  final bool reloadOnReturn;

  final Widget Function(BuildContext context, T? data, String? error,
      bool loading, Future<void> Function() reload) builder;

  @override
  State<LoadSection<T>> createState() => _LoadSectionState<T>();
}

class _LoadSectionState<T> extends State<LoadSection<T>> {
  T? _data;
  String? _error;
  bool _loading = true;
  bool _wasCurrent = true;
  int _latest = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.reloadOnReturn) return;
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (current && !_wasCurrent) _reload();
    _wasCurrent = current;
  }

  @override
  void didUpdateWidget(LoadSection<T> old) {
    super.didUpdateWidget(old);
    if (widget.loadKey != old.loadKey) _reload();
  }

  Future<void> _reload() async {
    final id = ++_latest;
    if (!_loading && mounted) setState(() => _loading = true);
    try {
      final data = await widget.load();
      if (!mounted || id != _latest) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || id != _latest) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _data, _error, _loading, _reload);
}

/// Error text with a retry button.
class LoadError extends StatelessWidget {
  const LoadError(this.message,
      {super.key, required this.onRetry, this.retryTitle = 'Try again'});

  final String message;
  final VoidCallback onRetry;
  final String retryTitle;

  @override
  Widget build(BuildContext context) => AttendanceCard(children: [
        Text(message, style: const TextStyle(color: attendanceDanger)),
        AttendanceButton(
            title: retryTitle, outlined: true, onPressed: onRetry),
      ]);
}

/// An outlined pill, with an optional icon so colour is never alone.
class OutlinedLabel extends StatelessWidget {
  const OutlinedLabel(this.text, {super.key, required this.color, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          border: Border.all(color: color),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                text,
                style: TextStyle(
                    color: color, fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
}

/// A list of short points, each behind the same small icon.
class IconPoints extends StatelessWidget {
  const IconPoints(this.icon, this.items, {super.key});

  final IconData icon;
  final List<String> items;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final text in items)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 16, color: attendanceMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(text,
                        style: const TextStyle(
                            fontSize: 13, color: attendanceText)),
                  ),
                ],
              ),
            ),
        ],
      );
}

/// A popup with a title, a message and OK.
Future<void> showNotice(BuildContext context, String title, String message) =>
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('OK'),
          ),
        ],
      ),
    );

/// Runs a request and shows "Success" or "Error" with the server's message.
Future<bool> runFeatureAction(
    BuildContext context, Future<dynamic> Function() action) async {
  // The widget that started the action may be gone when the answer arrives.
  final navigator = Navigator.of(context);
  try {
    final result = await action();
    final message = result is Map ? result['message'] : null;
    if (navigator.mounted) {
      await showNotice(navigator.context, 'Success', '${message ?? 'Done.'}');
    }
    return true;
  } catch (error) {
    if (navigator.mounted) {
      await showNotice(navigator.context, 'Error', error.toString());
    }
    return false;
  }
}

/// A box that opens the date picker. [value] is "yyyy-MM-dd".
class FeatureDateField extends StatelessWidget {
  const FeatureDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
  });

  final String label;
  final String? value;
  final ValueChanged<String> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;

  Future<void> _pick(BuildContext context) async {
    final first = DateUtils.dateOnly(firstDate ?? DateTime(2020));
    final last = DateUtils.dateOnly(lastDate ?? DateTime(2100));
    var initial =
        DateUtils.dateOnly(DateTime.tryParse(value ?? '') ?? DateTime.now());
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) onChanged(toApiDate(picked));
  }

  @override
  Widget build(BuildContext context) => AttendanceField(
        label: label,
        value: value == null ? null : niceDate(value),
        placeholder: 'Select',
        icon: Icons.calendar_today_outlined,
        onTap: () => _pick(context),
      );
}

/// GET that must answer with a JSON object.
Future<Map<String, dynamic>> getObject(String path) async {
  final data = await AcademicService.get(path);
  if (data is Map) return Map<String, dynamic>.from(data);
  throw const AttendanceException('The server returned an invalid response.');
}

List<String> texts(dynamic value) =>
    value is List ? value.map((item) => '$item').toList() : <String>[];
