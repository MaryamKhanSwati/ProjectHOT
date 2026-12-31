import 'dart:math';

import 'package:flutter/material.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';

/// One of the 14 class slots, 8 am to 9 pm. [start] and [end] are what the API reads.
class ClassSlot {
  const ClassSlot(this.hour);

  final int hour;

  String get start => _time(hour);
  String get end => _time(hour + 1);
  String get label =>
      '${_clock(hour)}:00-${_clock(hour + 1)}:00 ${hour + 1 < 12 ? 'am' : 'pm'}';

  static String _time(int h) => '${h.toString().padLeft(2, '0')}:00:00';
  static int _clock(int h) => h % 12 == 0 ? 12 : h % 12;
}

final List<ClassSlot> classSlots =
    List.unmodifiable([for (var h = 8; h < 22; h++) ClassSlot(h)]);

/// The slot starting at [start] ("HH:00:00"), or null.
ClassSlot? slotOf(String? start) {
  for (final slot in classSlots) {
    if (slot.start == start) return slot;
  }
  return null;
}

/// A clock face that offers only the class slots. No time can be typed.
class SlotClock extends StatefulWidget {
  const SlotClock({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Time slot',
  });

  /// "HH:00:00", or empty when nothing is chosen.
  final String value;
  final ValueChanged<String> onChanged;
  final String label;

  @override
  State<SlotClock> createState() => _SlotClockState();
}

class _SlotClockState extends State<SlotClock> {
  static const double _size = 250;
  static const double _dot = 44;
  static const double _radius = (_size - _dot) / 2 - 4;

  late bool _pm = (slotOf(widget.value)?.hour ?? 0) >= 12;

  @override
  void didUpdateWidget(SlotClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A time set from outside, such as a suggested one, turns the dial to it.
    final slot = slotOf(widget.value);
    if (slot != null && widget.value != oldWidget.value) _pm = slot.hour >= 12;
  }

  Widget _period(String title, bool pm) => Expanded(
        child: InkWell(
          onTap: () => setState(() => _pm = pm),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _pm == pm ? refPrimary : Colors.white,
              border: Border.all(color: refPrimary),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(title,
                style: TextStyle(
                    color: _pm == pm ? Colors.white : refPrimary,
                    fontWeight: FontWeight.w700)),
          ),
        ),
      );

  Widget _hour(ClassSlot slot) {
    final angle = (slot.hour % 12) * pi / 6;
    final selected = slot.start == widget.value;
    return Positioned(
      left: _size / 2 + _radius * sin(angle) - _dot / 2,
      top: _size / 2 - _radius * cos(angle) - _dot / 2,
      child: Semantics(
        button: true,
        selected: selected,
        label: slot.label,
        child: InkWell(
          key: ValueKey('slot-${slot.hour}'),
          customBorder: const CircleBorder(),
          onTap: () => widget.onChanged(slot.start),
          child: Container(
            width: _dot,
            height: _dot,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? refPrimary : Colors.white,
              border: Border.all(color: refPrimary),
            ),
            child: ExcludeSemantics(
              child: Text('${ClassSlot._clock(slot.hour)}',
                  style: TextStyle(
                      color: selected ? Colors.white : refText,
                      fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chosen = slotOf(widget.value);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.label,
              style: const TextStyle(fontSize: 13, color: refMuted)),
          const SizedBox(height: 6),
          Row(children: [
            _period('AM', false),
            const SizedBox(width: 8),
            _period('PM', true),
          ]),
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: _size,
              height: _size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: refBorder),
              ),
              child: Stack(clipBehavior: Clip.none, children: [
                Center(
                  child: Text(chosen?.label ?? 'Tap a start hour',
                      style: TextStyle(
                          color: chosen == null ? refPlaceholder : refText,
                          fontWeight: FontWeight.w700)),
                ),
                for (final slot in classSlots)
                  if ((slot.hour >= 12) == _pm) _hour(slot),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
