import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/TutorAllClasses.dart';
import 'package:house_of_tutor/TutorHome.dart';
import 'package:house_of_tutor/TutorLeaveScreen.dart';
import 'package:house_of_tutor/TutorMyStudents.dart';
import 'package:house_of_tutor/TutorTodayClasses.dart';
import 'package:house_of_tutor/services/academic_service.dart';

const List<String> _weekdays = [
  'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat' //
];
const Map<String, String> _classStatus = {
  'Completed': 'Completed',
  'Upcoming': 'Scheduled',
  'Not recorded': 'Pending',
};

/// The tutor comes from the login token. Without a date it is today.
Future<Map<String, dynamic>> getWorkload([String? date]) async =>
    asMap(await AcademicService.get(
        '/api/Tutor/workload${date == null ? '' : '?date=$date'}'));

int _int(dynamic value) => value is num ? value.toInt() : 0;

String workHours(dynamic value) {
  final minutes = _int(value);
  return minutes % 60 == 0
      ? '${minutes ~/ 60}h'
      : '${minutes ~/ 60}h ${minutes % 60}m';
}

String workPercent(dynamic value) => value == null ? 'N/A' : '$value%';

String _dayName(String date) =>
    _weekdays[DateTime.parse(date).weekday % 7];

String _addDays(String date, int count) {
  final d = DateTime.parse(date);
  return toApiDate(DateTime(d.year, d.month, d.day + count));
}

class TutorWorkload extends StatefulWidget {
  const TutorWorkload({super.key});

  @override
  State<TutorWorkload> createState() => _TutorWorkloadState();
}

class _TutorWorkloadState extends State<TutorWorkload> {
  String _view = 'Day';

  /// Null is today in the server's time zone.
  String? _date;

  void _openClasses(Map<String, dynamic> item, dynamic today) =>
      openAttendancePage(
          context,
          item['date'] == today
              ? const TutorTodayClasses()
              : const TutorAllClasses());

  Widget _numbers(List<(String, Object?)> items) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          for (final (label, value) in items)
            Expanded(
              child: Column(children: [
                Text('$value',
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: refPrimary)),
                Text(label,
                    style: const TextStyle(fontSize: 11, color: refMuted)),
              ]),
            ),
        ]),
      );

  Widget _summary(Map<String, dynamic> totals) => AttendanceCard(children: [
        _numbers([
          ('Classes', totals['classes']),
          ('Completed', totals['completed']),
          ('Upcoming', totals['upcoming']),
        ]),
        _numbers([
          ('Teaching', workHours(totals['scheduledMinutes'])),
          ('Available', workHours(totals['availableMinutes'])),
          ('Remaining', workHours(totals['remainingMinutes'])),
          ('Utilisation', workPercent(totals['utilization'])),
        ]),
        if (_int(totals['notRecorded']) > 0)
          AttendanceNote(
              '${totals['notRecorded']} ended but not yet marked complete.'),
        if (_int(totals['cancelled']) > 0)
          AttendanceNote('${totals['cancelled']} cancelled (not counted).'),
        if (_int(totals['availableMinutes']) == 0)
          const AttendanceNote(
              'No available hours, so utilisation cannot be calculated.'),
      ]);

  Widget _warnings(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return AttendanceCard(borderColor: refDanger, children: [
      AttendanceTitle('Warnings (${items.length})'),
      for (final warning in items)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.warning_amber, size: 16, color: refDanger),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${warning['date'] != null ? '${_dayName('${warning['date']}')} ${niceDate('${warning['date']}')}: ' : ''}${warning['message']}',
                style: const TextStyle(fontSize: 13, color: refText),
              ),
            ),
          ]),
        ),
      const AttendanceNote(
          'Warnings are for information only. No class has been changed.'),
    ]);
  }

  Widget _class(Map<String, dynamic> item, dynamic today,
      {bool withDate = false}) {
    final name = '${item['name'] ?? ''}';
    final mode = '${item['mode'] ?? ''}';
    final date = '${item['date']}';
    final status = '${item['status']}';
    return AttendanceCard(
      onTap: () => _openClasses(item, today),
      children: [
        AttendanceTitle(name.isEmpty ? 'Class' : name),
        AttendanceNote(
            '${item['course']} · ${item['kind']} · ${mode.isEmpty ? 'Mode not set' : mode}'),
        AttendanceNote(
            '${withDate ? '${_dayName(date)} ${niceDate(date)} · ' : ''}'
            '${niceTime('${item['start']}')} – ${niceTime('${item['end']}')} (${workHours(item['minutes'])})'),
        if ('${item['room'] ?? ''}'.isNotEmpty)
          AttendanceNote('Room: ${item['room']}'),
        RefBadge(_classStatus[status] ?? status, label: status),
      ],
    );
  }

  Widget _dayCard(Map<String, dynamic> day) {
    final totals = asMap(day['totals']);
    final busy = _int(totals['scheduledMinutes']);
    final free = _int(totals['availableMinutes']);
    final share = free > 0
        ? (busy / free).clamp(0.0, 1.0).toDouble()
        : (busy > 0 ? 1.0 : 0.0);
    final date = '${day['date']}';
    return AttendanceCard(
      onTap: () => setState(() {
        _date = date;
        _view = 'Day';
      }),
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Expanded(
              child: AttendanceTitle('${_dayName(date)} ${niceDate(date)}')),
          if (_int(day['warnings']) > 0)
            const Icon(Icons.warning_amber, size: 18, color: refDanger),
        ]),
        AttendanceNote(
            '${totals['classes']} class${totals['classes'] == 1 ? '' : 'es'} · ${workHours(busy)} of ${workHours(free)} · ${workPercent(totals['utilization'])}'),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: share,
            minHeight: 8,
            backgroundColor: refLightGray,
            color: busy > free ? refDanger : refPrimary,
          ),
        ),
      ],
    );
  }

  Widget _arrow(IconData icon, String label, VoidCallback onPressed) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: IconButton(
          icon: Icon(icon, size: 26, color: refPrimary),
          tooltip: label,
          visualDensity: VisualDensity.compact,
          onPressed: onPressed,
        ),
      );

  List<Widget> _content(Map<String, dynamic> data, bool loading) {
    final today = data['today'];
    final selected = _date ?? '${data['date']}';
    final changing = loading && selected != data['date'];
    final step = _view == 'Day' ? 1 : 7;
    final students = asMap(data['activeStudents']);
    final day = asMap(data['day']);
    final week = asMap(data['week']);

    return [
      AttendanceTabs(
          options: const ['Day', 'Week', 'Students'],
          value: _view,
          onChanged: (view) => setState(() => _view = view)),
      if (_view != 'Students') ...[
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          _arrow(Icons.chevron_left, 'Previous ${_view.toLowerCase()}',
              () => setState(() => _date = _addDays(selected, -step))),
          Expanded(
            child: FeatureDateField(
              label: _view == 'Day'
                  ? '${_dayName(selected)}${selected == today ? ' (today)' : ''}'
                  : '${niceDate('${data['weekStart']}')} – ${niceDate('${data['weekEnd']}')}',
              value: selected,
              onChanged: (value) => setState(() => _date = value),
            ),
          ),
          _arrow(Icons.chevron_right, 'Next ${_view.toLowerCase()}',
              () => setState(() => _date = _addDays(selected, step))),
        ]),
        if (_date != null)
          AttendanceButton(
              title: 'Back to today',
              outlined: true,
              onPressed: () => setState(() => _date = null)),
        if (changing) const AttendanceLoader(),
        if (data['hasAvailability'] != true)
          AttendanceCard(children: [
            const AttendanceNote(
                'You have not set your weekly availability, so capacity cannot be calculated.'),
            AttendanceButton(
                title: 'Set availability',
                outlined: true,
                onPressed: () =>
                    openAttendancePage(context, const TutorHome())),
          ]),
      ],
      if (_view == 'Day' && !changing) ...[
        _summary(asMap(day['totals'])),
        _warnings(maps(day['warnings'])),
        AttendanceSection('Classes on ${niceDate('${data['date']}')}'),
        if (maps(day['sessions']).isEmpty)
          const AttendanceEmpty('No classes on this day.'),
        for (final item in maps(day['sessions'])) _class(item, today),
        const AttendanceSection('Upcoming classes'),
        if (maps(data['upcoming']).isEmpty)
          const AttendanceEmpty('No upcoming classes.'),
        for (final item in maps(data['upcoming']))
          _class(item, today, withDate: true),
      ],
      if (_view == 'Week' && !changing) ...[
        _summary(asMap(week['totals'])),
        _warnings(maps(week['warnings'])),
        const AttendanceSection('Daily breakdown'),
        for (final item in maps(week['days'])) _dayCard(item),
      ],
      if (_view == 'Students') ...[
        AttendanceCard(children: [
          _numbers([('Active students', students['count'])]),
        ]),
        if (_int(students['count']) == 0)
          const AttendanceEmpty('No active students.'),
        for (final student in maps(students['students']))
          AttendanceCard(children: [
            AttendanceTitle('${student['name']}'),
            AttendanceNote(texts(student['courses']).join(', ')),
          ]),
        AttendanceButton(
            title: 'Open My Students',
            outlined: true,
            onPressed: () =>
                openAttendancePage(context, const TutorMyStudents())),
      ],
      AttendanceButton(
          title: 'Weekly availability',
          outlined: true,
          onPressed: () => openAttendancePage(context, const TutorHome())),
      AttendanceButton(
          title: 'Leave and holidays',
          outlined: true,
          onPressed: () =>
              openAttendancePage(context, const TutorLeaveScreen())),
    ];
  }

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: 'My Workload',
        load: () => getWorkload(_date),
        loadKey: _date,
        builder: (context, data, reload, loading) => _content(data, loading),
      );
}

/// Dashboard summary for tutors. Shows nothing if it cannot be loaded, so the
/// dashboard always works.
class WorkloadCard extends StatelessWidget {
  const WorkloadCard({super.key});

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: RefLoad<Map<String, dynamic>>(
          load: getWorkload,
          builder: (context, data, error, loading, reload) {
            if (data == null) return const SizedBox.shrink();
            final day = asMap(asMap(data['day'])['totals']);
            final week = asMap(data['week']);
            final totals = asMap(week['totals']);
            final warnings = maps(week['warnings']).length;
            return AttendanceCard(
              onTap: () =>
                  openAttendancePage(context, const TutorWorkload()),
              children: [
                const AttendanceTitle('My Workload'),
                AttendanceNote(
                    'Today: ${day['classes']} class${day['classes'] == 1 ? '' : 'es'}, ${workHours(day['scheduledMinutes'])}'),
                AttendanceNote(
                    'This week: ${workHours(totals['scheduledMinutes'])} of ${workHours(totals['availableMinutes'])} available (${workPercent(totals['utilization'])})'),
                AttendanceNote(
                    'Active students: ${asMap(data['activeStudents'])['count']}'),
                if (warnings > 0)
                  AttendanceNote(
                      '⚠ $warnings schedule warning${warnings == 1 ? '' : 's'}'),
              ],
            );
          },
        ),
      );
}
