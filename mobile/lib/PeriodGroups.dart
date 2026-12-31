import 'package:flutter/material.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';

// All / Weekly / Monthly views of a dated feedback list. A week starts on Monday.

const List<String> periods = ['All', 'Weekly', 'Monthly'];

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

String _short(DateTime d) => '${d.day} ${_months[d.month - 1]}';
String _two(int n) => '$n'.padLeft(2, '0');

/// The week or month of a date; only the day matters.
({String key, String label}) periodOf(dynamic value, String mode) {
  final day = value is DateTime ? value : DateTime.tryParse('${value ?? ''}');
  if (day == null) return (key: '0', label: 'No date');
  if (mode == 'Monthly') {
    return (
      key: '${day.year}-${_two(day.month)}',
      label: '${_months[day.month - 1]} ${day.year}'
    );
  }
  final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
  final sunday = DateTime(monday.year, monday.month, monday.day + 6);
  return (
    key: '${monday.year}-${_two(monday.month)}-${_two(monday.day)}',
    label: '${_short(monday)} - ${_short(sunday)} ${sunday.year}'
  );
}

class PeriodGroup<T> {
  PeriodGroup(this.key, this.label);

  final String key;
  final String label;
  final List<T> items = [];
  double? average; // null when no item has a rating
}

/// Newest period first.
List<PeriodGroup<T>> groupByPeriod<T>(List<T> items, String mode,
    dynamic Function(T) dateOf, dynamic Function(T) ratingOf) {
  final groups = <String, PeriodGroup<T>>{};
  for (final item in items) {
    final period = periodOf(dateOf(item), mode);
    groups
        .putIfAbsent(period.key, () => PeriodGroup(period.key, period.label))
        .items
        .add(item);
  }
  for (final group in groups.values) {
    final ratings = [
      for (final item in group.items) num.tryParse('${ratingOf(item)}') ?? 0
    ].where((r) => r > 0).toList();
    if (ratings.isNotEmpty) {
      group.average = ratings.reduce((a, b) => a + b) / ratings.length;
    }
  }
  return groups.values.toList()..sort((a, b) => b.key.compareTo(a.key));
}

String periodSummary(PeriodGroup group,
        {String noun = 'feedback', String averageLabel = 'average'}) =>
    '${group.label} · ${group.items.length} $noun'
    '${group.average == null ? '' : ' · $averageLabel ${group.average!.toStringAsFixed(1)}/5'}';

class PeriodGroups<T> extends StatefulWidget {
  const PeriodGroups({
    super.key,
    required this.items,
    required this.dateOf,
    required this.ratingOf,
    required this.render,
    this.noun = 'feedback',
    this.averageLabel = 'average',
  });

  final List<T> items;
  final dynamic Function(T) dateOf;
  final dynamic Function(T) ratingOf;
  final Widget Function(T) render;
  final String noun;
  final String averageLabel;

  @override
  State<PeriodGroups<T>> createState() => _PeriodGroupsState<T>();
}

class _PeriodGroupsState<T> extends State<PeriodGroups<T>> {
  String _mode = 'All';

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AttendanceTabs(
            options: periods,
            value: _mode,
            onChanged: (mode) => setState(() => _mode = mode),
          ),
          if (_mode == 'All')
            for (final item in widget.items) widget.render(item)
          else
            for (final group in groupByPeriod(
                widget.items, _mode, widget.dateOf, widget.ratingOf)) ...[
              AttendanceSection(periodSummary(group,
                  noun: widget.noun, averageLabel: widget.averageLabel)),
              for (final item in group.items) widget.render(item),
            ],
        ],
      );
}
