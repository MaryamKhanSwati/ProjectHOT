import 'package:flutter/material.dart';
import 'package:house_of_tutor/services/attendance_service.dart'
    show niceDate, toApiDate;

export 'package:house_of_tutor/services/attendance_service.dart'
    show niceDate, toApiDate;

// ====================================================================
// LOOK OF THE SCHEDULING AND LEAVE SCREENS
// Same colours and controls as the React Native app
// (screens/utils/colors.js and screens/Attendance/ui.js).
// ====================================================================

const Color schedulePrimary = Color(0xFF1E8E7E);
const Color scheduleBackground = Color(0xFFF4F4F4);
const Color scheduleText = Color(0xFF333333);
const Color scheduleSecondary = Color(0xFF6A1B9A);
const Color scheduleBorder = Color(0xFFE0E0E0);
const Color scheduleMuted = Color(0xFF777777);
const Color scheduleSuccess = Color(0xFF218838);
const Color scheduleDanger = Color(0xFFD93025);
const Color scheduleLightGray = Color(0xFFF0F0F0);
const Color schedulePlaceholder = Color(0xFF999999);
const Color scheduleCardBorder = Color(0xFFE9EFED);
const Color scheduleWarning = Color(0xFFB7791F);

const List<String> _weekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
];

/// The weekday is always worked out from the date, never typed.
String weekdayName(DateTime date) => _weekdays[date.weekday - 1];

/// "14:30" or "14:30:00" -> "2:30 pm"
String scheduleTime(String? value) {
  final parts = (value ?? '').split(':');
  if (parts.length < 2) return '';
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return '';
  final twelve = hour % 12 == 0 ? 12 : hour % 12;
  return '$twelve:${minute.toString().padLeft(2, '0')} '
      '${hour < 12 ? 'am' : 'pm'}';
}

/// "2026-12-02T00:00:00" -> "02 Dec 2026"
String slotDate(Object? value) {
  final text = niceDate(value?.toString());
  return text.indexOf(' ') == 1 ? '0$text' : text;
}

// ====================================================================
// DIALOGS
// ====================================================================

Future<void> scheduleAlert(
  BuildContext context,
  String title,
  String message,
) =>
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            style: TextButton.styleFrom(foregroundColor: schedulePrimary),
            child: const Text('OK'),
          ),
        ],
      ),
    );

Future<bool> scheduleConfirm(
  BuildContext context,
  String title,
  String message, {
  String confirm = 'Confirm',
  String cancel = 'Cancel',
  bool danger = false,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      backgroundColor: Colors.white,
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          style: TextButton.styleFrom(foregroundColor: scheduleMuted),
          child: Text(cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialog, true),
          style: TextButton.styleFrom(
              foregroundColor: danger ? scheduleDanger : schedulePrimary),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return answer ?? false;
}

// ====================================================================
// PAGE
// ====================================================================

/// White header, pull to refresh, error with "Try again", loading spinner.
/// Reload through a `GlobalKey<SchedulePageState>`.
class SchedulePage<T> extends StatefulWidget {
  const SchedulePage({
    super.key,
    required this.title,
    required this.load,
    required this.builder,
  });

  final String title;
  final Future<T> Function() load;
  final List<Widget> Function(BuildContext context, T data) builder;

  @override
  State<SchedulePage<T>> createState() => SchedulePageState<T>();
}

class SchedulePageState<T> extends State<SchedulePage<T>> {
  T? _data;
  String? _error;
  bool _loading = true;

  // Only the newest request may update the screen.
  int _latest = 0;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    final id = ++_latest;
    if (!_loading) setState(() => _loading = true);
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
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      backgroundColor: scheduleBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: scheduleText,
        elevation: 0,
        centerTitle: true,
        shape: const Border(bottom: BorderSide(color: scheduleBorder)),
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
              fontSize: 18, fontWeight: FontWeight.w700, color: scheduleText),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: schedulePrimary,
          onRefresh: reload,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 40),
            children: [
              if (_error != null)
                ScheduleCard(children: [
                  Text(_error!,
                      style: const TextStyle(color: scheduleDanger)),
                  ScheduleButton(
                      title: 'Try again', outline: true, onPressed: reload),
                ]),
              if (data != null)
                ...widget.builder(context, data)
              else if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                      child:
                          CircularProgressIndicator(color: schedulePrimary)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ====================================================================
// CARD AND TEXT
// ====================================================================

class ScheduleCard extends StatelessWidget {
  const ScheduleCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheduleCardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
}

class ScheduleTitle extends StatelessWidget {
  const ScheduleTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Text(text,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: scheduleText)),
      );
}

class ScheduleSub extends StatelessWidget {
  const ScheduleSub(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(text,
            style: const TextStyle(fontSize: 13, color: scheduleMuted)),
      );
}

class ScheduleSection extends StatelessWidget {
  const ScheduleSection(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: scheduleText)),
      );
}

class ScheduleEmpty extends StatelessWidget {
  const ScheduleEmpty(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: scheduleMuted)),
      );
}

class ScheduleBadge extends StatelessWidget {
  const ScheduleBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(
            border: Border.all(color: color),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        ),
      );
}

// ====================================================================
// BUTTON, TABS, CHECK ROW
// ====================================================================

class ScheduleButton extends StatelessWidget {
  const ScheduleButton({
    super.key,
    required this.title,
    required this.onPressed,
    this.outline = false,
    this.danger = false,
    this.busy = false,
  });

  final String title;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final bool outline;
  final bool danger;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final tint = danger ? scheduleDanger : schedulePrimary;
    final enabled = onPressed != null && !busy;
    final textColor = outline ? tint : Colors.white;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Semantics(
          button: true,
          enabled: enabled,
          child: Material(
            color: outline ? Colors.white : tint,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: tint),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: enabled ? onPressed : null,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                child: Center(
                  child: busy
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: textColor),
                        )
                      : Text(title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: textColor)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ScheduleTabs extends StatelessWidget {
  const ScheduleTabs({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: scheduleLightGray,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            for (final option in options)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(option),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color:
                          option == value ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(option,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: option == value
                                ? schedulePrimary
                                : scheduleMuted)),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// A checkbox row, or a radio row when [multi] is false.
class ScheduleCheckRow extends StatelessWidget {
  const ScheduleCheckRow({
    super.key,
    required this.label,
    required this.checked,
    required this.onTap,
    this.note,
    this.multi = true,
  });

  final String label;
  final String? note;
  final bool checked;
  final bool multi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(
                multi
                    ? (checked
                        ? Icons.check_box
                        : Icons.check_box_outline_blank)
                    : (checked
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked),
                size: 22,
                color: checked ? schedulePrimary : scheduleMuted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: const TextStyle(
                            fontSize: 14, color: scheduleText)),
                    if (note != null) ScheduleSub(note!),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

// ====================================================================
// FORM FIELDS
// ====================================================================

const TextStyle _labelStyle = TextStyle(
    fontSize: 13, fontWeight: FontWeight.w600, color: scheduleText);

BoxDecoration _boxDecoration() => BoxDecoration(
      color: Colors.white,
      border: Border.all(color: scheduleBorder),
      borderRadius: BorderRadius.circular(10),
    );

Widget _fieldBox({required Widget child, required VoidCallback onTap}) =>
    InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        alignment: Alignment.centerLeft,
        decoration: _boxDecoration(),
        child: child,
      ),
    );

/// Single choice from a list that opens under the field.
class ScheduleDropdown extends StatefulWidget {
  const ScheduleDropdown({
    super.key,
    required this.label,
    required this.placeholder,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String placeholder;
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<ScheduleDropdown> createState() => _ScheduleDropdownState();
}

class _ScheduleDropdownState extends State<ScheduleDropdown> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.label, style: _labelStyle),
            const SizedBox(height: 4),
            _fieldBox(
              onTap: () => setState(() => _open = !_open),
              child: Row(children: [
                Expanded(
                  child: Text(
                    widget.value.isEmpty ? widget.placeholder : widget.value,
                    style: TextStyle(
                        color: widget.value.isEmpty
                            ? schedulePlaceholder
                            : scheduleText),
                  ),
                ),
                Icon(_open ? Icons.expand_less : Icons.expand_more,
                    size: 22, color: scheduleMuted),
              ]),
            ),
            if (_open)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.all(10),
                decoration: _boxDecoration(),
                child: Column(children: [
                  for (final option in widget.options)
                    ScheduleCheckRow(
                      label: option,
                      multi: false,
                      checked: option == widget.value,
                      onTap: () {
                        setState(() => _open = false);
                        widget.onChanged(option);
                      },
                    ),
                ]),
              ),
          ],
        ),
      );
}

Widget _pickerTheme(BuildContext context, Widget? child) => Theme(
      data: Theme.of(context).copyWith(
        colorScheme: ColorScheme.fromSeed(seedColor: schedulePrimary)
            .copyWith(primary: schedulePrimary),
      ),
      child: child!,
    );

/// Opens the calendar. The value is "yyyy-MM-dd".
class ScheduleDateField extends StatelessWidget {
  const ScheduleDateField({
    super.key,
    required this.label,
    required this.value,
    required this.firstDate,
    required this.onChanged,
  });

  final String label;
  final String value;
  final DateTime firstDate;
  final ValueChanged<String> onChanged;

  Future<void> _pick(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final first = DateUtils.dateOnly(firstDate);
    final chosen = DateTime.tryParse(value);
    final picked = await showDatePicker(
      context: context,
      initialDate: chosen != null && !chosen.isBefore(first) ? chosen : first,
      firstDate: first,
      lastDate: DateTime(first.year + 3, 12, 31),
      builder: _pickerTheme,
    );
    if (picked != null) onChanged(toApiDate(picked));
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, style: _labelStyle),
            const SizedBox(height: 4),
            _fieldBox(
              onTap: () => _pick(context),
              child: Text(
                value.isEmpty ? 'Select' : niceDate(value),
                style: TextStyle(
                    color:
                        value.isEmpty ? schedulePlaceholder : scheduleText),
              ),
            ),
          ],
        ),
      );
}

/// Opens the clock. The value is "HH:mm:00".
class ScheduleTimeField extends StatelessWidget {
  const ScheduleTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  Future<void> _pick(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final parts = value.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: parts.length < 2
          ? TimeOfDay.now()
          : TimeOfDay(
              hour: int.parse(parts[0]), minute: int.parse(parts[1])),
      builder: _pickerTheme,
    );
    if (picked == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    onChanged('${two(picked.hour)}:${two(picked.minute)}:00');
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, style: _labelStyle),
            const SizedBox(height: 4),
            _fieldBox(
              onTap: () => _pick(context),
              child: Text(
                value.isEmpty ? 'Select' : scheduleTime(value),
                style: TextStyle(
                    color:
                        value.isEmpty ? schedulePlaceholder : scheduleText),
              ),
            ),
          ],
        ),
      );
}
