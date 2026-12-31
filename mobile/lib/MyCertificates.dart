// Student: all earned certificates, with preview and download.
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

class MyCertificates extends StatelessWidget {
  const MyCertificates({super.key});

  @override
  Widget build(BuildContext context) =>
      AttendancePage<List<Map<String, dynamic>>>(
        title: 'My Certificates',
        load: () async =>
            rows(await AcademicService.get('/api/final-quiz/certificates')),
        builder: (context, certificates) => [
          if (certificates.isEmpty)
            const AttendanceEmpty(
                'No certificates yet. Pass a final quiz to earn one.'),
          for (final c in certificates)
            AttendanceCard(children: [
              AttendanceTitle('${c['courseName']}'),
              AttendanceNote('Tutor: ${c['tutorName']}'),
              AttendanceNote('Issued: ${day(c['issuedAt'])}'),
              AttendanceNote('Certificate number: ${c['certificateNumber']}'),
              AttendanceNote(
                  'Result: ${num2(c['obtainedMarks'])}/${num2(c['totalMarks'])} '
                  '(${percent(c['percentage'])})'),
              academicFile(
                context,
                '/api/final-quiz/certificates/${c['certificateId']}/pdf',
                '${c['certificateNumber']}.pdf',
                label: 'Certificate',
              ),
            ]),
        ],
      );
}
