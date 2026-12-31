import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

/// The classes charged in one fee, loaded when the line is opened.
class FeeClasses extends StatefulWidget {
  const FeeClasses({super.key, required this.feeId});

  final int feeId;

  @override
  State<FeeClasses> createState() => _FeeClassesState();
}

class _FeeClassesState extends State<FeeClasses> {
  Future<dynamic>? _classes;
  bool _open = false;

  void _toggle() => setState(() {
        _open = !_open;
        if (_open) {
          _classes = AcademicService.get('/api/Attendance/fee-classes/${widget.feeId}');
        }
      });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton(
            onPressed: _toggle,
            child: Text(_open ? 'Hide classes' : 'Show charged classes'),
          ),
          if (_open)
            FutureBuilder<dynamic>(
              future: _classes,
              builder: (context, snapshot) {
                if (snapshot.hasError) return AttendanceNote('${snapshot.error}');
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(8),
                    child: CircularProgressIndicator(),
                  );
                }
                final classes = rows(snapshot.data);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (classes.isEmpty) const AttendanceNote('No classes charged yet.'),
                    for (final c in classes)
                      AttendanceNote('${niceDate('${c['classDate']}')} · ${c['time']}'
                          '${c['makeup'] == true ? ' · Make-up' : ''}'),
                  ],
                );
              },
            ),
        ],
      );
}

/// Group classes that become payable once their attendance is accepted.
class GroupFeesSoFar extends StatefulWidget {
  const GroupFeesSoFar({super.key, this.parent = false});

  final bool parent;

  @override
  State<GroupFeesSoFar> createState() => _GroupFeesSoFarState();
}

class _GroupFeesSoFarState extends State<GroupFeesSoFar> {
  late final Future<dynamic> _fees = AcademicService.get('/api/GroupFee/so-far');

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
        future: _fees,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return AttendanceNote('Group fees could not be loaded: ${snapshot.error}');
          }
          final fees = rows(snapshot.data);
          if (fees.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AttendanceSection('Group classes waiting for acceptance'),
              for (final fee in fees)
                AttendanceCard(children: [
                  AttendanceTitle('${fee['groupName']} · Rs. ${num2(fee['amount'])}'),
                  if (widget.parent) AttendanceNote('Child: ${fee['studentName']}'),
                  AttendanceNote('${fee['course']} · ${fee['sessions']} class(es) waiting'),
                  const AttendanceNote('Payable once accepted (automatically if not answered).'),
                ]),
            ],
          );
        },
      );
}

/// Course fees first, then study group fees under their own heading.
List<Widget> feeSections(
    List<dynamic> fees, Widget Function(Map<String, dynamic>) card) {
  final all = [for (final fee in fees) Map<String, dynamic>.from(fee as Map)];
  final groups = all.where((f) => f['studyGroupId'] != null).toList();
  return [
    for (final fee in all.where((f) => f['studyGroupId'] == null)) card(fee),
    if (groups.isNotEmpty)
      const Padding(
        padding: EdgeInsets.only(top: 6, bottom: 10),
        child: Text('Study group fees',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      ),
    for (final fee in groups)
      card({
        ...fee,
        'course': '${fee['groupName']}\n'
            '${fee['courseTitle']} · ${fee['groupSessions'] ?? 0} sessions',
      }),
  ];
}
