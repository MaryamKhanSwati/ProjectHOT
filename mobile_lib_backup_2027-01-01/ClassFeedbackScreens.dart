import 'package:house_of_tutor/PeriodGroups.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

// Structured feedback after a class: the tutor writes it; that tutor, the
// student and the parents read it.

/// Green for the strong levels, amber for the middle one, red for the rest.
Color _tint(dynamic value) => switch (value) {
      'Excellent' || 'Good' || 'Highly Active' || 'Active' => refSuccess,
      'Average' => refWarning,
      'Needs Improvement' ||
      'Poor' ||
      'Not Submitted' ||
      'Less Active' =>
        refDanger,
      _ => refMuted,
    };

String _classWhen(Map<String, dynamic> item) =>
    '${niceDate('${item['classDate']}')} · ${niceTime('${item['startTime']}')}';

int? _id(dynamic value) => (value as num?)?.toInt();

bool _filled(dynamic value) => value != null && '$value'.isNotEmpty;

String _title(Map<String, dynamic> item) =>
    '${item['courseTitle']}${_filled(item['topicName']) ? ' · ${item['topicName']}' : ''}';

/// role is "tutor", "student" or "parent".
String classFeedbackPath(String role, int? studentId) => switch (role) {
      'tutor' => '/api/class-feedback/tutor/students/$studentId',
      'parent' => '/api/class-feedback/children/$studentId',
      _ => '/api/class-feedback/mine',
    };

class _Level extends StatelessWidget {
  const _Level(this.label, this.value, [this.comment]);

  final String label;
  final dynamic value;
  final dynamic comment;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: refMuted)),
          Text(_filled(value) ? '$value' : 'No homework rated',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _tint(value))),
          if (_filled(comment)) AttendanceNote('$comment'),
        ]),
      );
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard(this.item);

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final weak = maps(item['weakAreas']);
    return AttendanceCard(
      onTap: () => openAttendancePage(context,
          ClassFeedbackDetail(feedbackId: _id(item['feedbackId'])!)),
      children: [
        AttendanceTitle(_title(item)),
        AttendanceNote('${_classWhen(item)} · ${item['tutorName']}'),
        _Level('Understanding', item['understanding']),
        _Level('Homework', item['homework']),
        _Level('Participation', item['participation']),
        if (weak.isNotEmpty)
          AttendanceNote(
              'Weak areas: ${weak.map((w) => w['topicName']).join(', ')}'),
      ],
    );
  }
}

// ====================================================================
// TUTOR: ENDED CLASSES
// ====================================================================

class TutorClassFeedback extends StatelessWidget {
  const TutorClassFeedback({super.key, this.studentId});

  /// Only the classes of this student.
  final int? studentId;

  void _open(BuildContext context, Map<String, dynamic> item) =>
      openAttendancePage(
          context,
          item['feedbackId'] != null
              ? ClassFeedbackDetail(feedbackId: _id(item['feedbackId'])!)
              : ClassFeedbackForm(
                  requestId: _id(item['requestId']),
                  studyGroupId: _id(item['studyGroupId']),
                  studentId: _id(item['studentId']),
                ));

  @override
  Widget build(BuildContext context) =>
      RefScreen<List<Map<String, dynamic>>>(
        title: 'Class Feedback',
        load: () async => maps(await AcademicService.get(
            '/api/class-feedback/tutor/classes${studentId == null ? '' : '?studentId=$studentId'}')),
        builder: (context, items, reload, loading) => [
          if (studentId != null)
            AttendanceButton(
                title: 'View feedback history',
                outlined: true,
                onPressed: () => openAttendancePage(context,
                    ClassFeedbackHistory(role: 'tutor', studentId: studentId))),
          const AttendanceNote(
              'Feedback is optional. It can be given once a class has ended.'),
          const SizedBox(height: 8),
          if (items.isEmpty) const AttendanceEmpty('No ended classes yet.'),
          for (final item in items)
            AttendanceCard(
              onTap: _filled(item['blockedReason'])
                  ? null
                  : () => _open(context, item),
              children: [
                AttendanceTitle('${item['studentName']}'),
                AttendanceNote(
                    '${item['courseTitle']}${_filled(item['groupName']) ? ' · ${item['groupName']}' : ''}'),
                AttendanceNote(_classWhen(item)),
                if (_filled(item['blockedReason']))
                  AttendanceNote('${item['blockedReason']}')
                else
                  RefBadge(
                      item['feedbackId'] != null ? 'Completed' : 'Scheduled',
                      label: item['feedbackId'] != null
                          ? 'Feedback saved'
                          : 'Give feedback'),
              ],
            ),
        ],
      );
}

// ====================================================================
// ONE RECORD
// ====================================================================

/// canEdit is true only for its tutor within the editing days.
class ClassFeedbackDetail extends StatelessWidget {
  const ClassFeedbackDetail({super.key, required this.feedbackId});

  final int feedbackId;

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: 'Class Feedback',
        load: () async => asMap(
            await AcademicService.get('/api/class-feedback/$feedbackId')),
        builder: (context, data, reload, loading) {
          final f = asMap(data['feedback']);
          final weak = maps(f['weakAreas']);
          return [
            AttendanceCard(children: [
              AttendanceTitle(_title(f)),
              AttendanceNote('Student: ${f['studentName']}'),
              AttendanceNote('Tutor: ${f['tutorName']}'),
              AttendanceNote('Class: ${_classWhen(f)}'),
              AttendanceNote(
                  'Feedback given: ${niceDate('${f['createdAt']}')}${f['updatedAt'] != f['createdAt'] ? ' · updated ${niceDate('${f['updatedAt']}')}' : ''}'),
            ]),
            AttendanceCard(children: [
              _Level('Understanding', f['understanding']),
              _Level('Homework', f['homework'], f['homeworkComment']),
              _Level('Participation', f['participation'],
                  f['participationComment']),
            ]),
            const AttendanceSection('Weak areas'),
            AttendanceCard(children: [
              if (weak.isEmpty) const AttendanceNote('None identified.'),
              for (final area in weak) ...[
                AttendanceTitle('${area['topicName']}'),
                AttendanceNote('${area['note']}'),
              ],
            ]),
            const AttendanceSection('Improvement suggestions'),
            AttendanceCard(children: [
              AttendanceNote(_filled(f['suggestions'])
                  ? '${f['suggestions']}'
                  : 'No suggestions written.'),
            ]),
            if (data['canEdit'] == true)
              AttendanceButton(
                  title: 'Edit feedback',
                  onPressed: () => openAttendancePage(
                      context, ClassFeedbackForm(feedbackId: feedbackId))),
          ];
        },
      );
}

// ====================================================================
// HISTORY
// ====================================================================

/// Feedback history with the changes per subject.
// Understanding levels on a 5 point scale, for the weekly and monthly averages.
const Map<String, int> _scores = {
  'Excellent': 5,
  'Good': 4,
  'Average': 3,
  'Needs Improvement': 2,
  'Poor': 1,
};

class ClassFeedbackHistory extends StatelessWidget {
  const ClassFeedbackHistory(
      {super.key, this.role = 'student', this.studentId});

  final String role;
  final int? studentId;

  Widget _trend(String label, dynamic data) {
    final levels = data is Map ? texts(data['levels']) : <String>[];
    if (levels.isEmpty) return const SizedBox.shrink();
    final change = (data as Map)['change'];
    return AttendanceNote(
        '$label: ${levels.join(' → ')}${_filled(change) ? ' ($change since last time)' : ''}');
  }

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: 'Feedback History',
        load: () async => asMap(await AcademicService.get(
            classFeedbackPath(role, studentId))),
        builder: (context, data, reload, loading) {
          final items = maps(data['items']);
          if (items.isEmpty) {
            return [const AttendanceEmpty('No class feedback yet.')];
          }
          return [
            const AttendanceSection('Progress by subject'),
            for (final s in maps(data['subjects']))
              AttendanceCard(children: [
                AttendanceTitle('${s['courseTitle']}'),
                AttendanceNote(
                    '${s['count']} feedback record${s['count'] == 1 ? '' : 's'}, oldest to newest (last 5)'),
                _trend('Understanding', s['understanding']),
                _trend('Homework', s['homework']),
                _trend('Participation', s['participation']),
                if (maps(s['recurringWeakAreas']).isNotEmpty)
                  AttendanceNote(
                      'Repeated weak areas: ${maps(s['recurringWeakAreas']).map((w) => '${w['topicName']} (${w['times']} times)').join(', ')}'),
              ]),
            const AttendanceSection('All feedback'),
            PeriodGroups<Map<String, dynamic>>(
              items: items,
              dateOf: (item) => item['classDate'],
              ratingOf: (item) => _scores[item['understanding']],
              averageLabel: 'average understanding',
              render: _FeedbackCard.new,
            ),
          ];
        },
      );
}

/// The latest class feedback, shown on the performance screen.
class ClassFeedbackCard extends StatelessWidget {
  const ClassFeedbackCard(
      {super.key, required this.viewer, this.studentId, this.refreshKey});

  final String viewer;
  final int? studentId;
  final Object? refreshKey;

  @override
  Widget build(BuildContext context) {
    final path = classFeedbackPath(viewer, studentId);
    return ReferenceStyle(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const AttendanceSection('Class Feedback'),
        RefLoad<Map<String, dynamic>>(
          // A new state per student, so the previous student's record is
          // never shown while the next one loads.
          key: ValueKey(path),
          loadKey: refreshKey,
          load: () async => asMap(await AcademicService.get(path)),
          builder: (context, data, error, loading, reload) {
            if (error != null) return RefError(error, onRetry: reload);
            if (data == null) return const AttendanceLoader();
            final items = maps(data['items']);
            if (items.isEmpty) {
              return const AttendanceCard(
                  children: [AttendanceEmpty('No class feedback yet.')]);
            }
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FeedbackCard(items.first),
                  AttendanceButton(
                      title: 'View all (${items.length}) and progress',
                      outlined: true,
                      onPressed: () => openAttendancePage(
                          context,
                          ClassFeedbackHistory(
                              role: viewer, studentId: studentId))),
                ]);
          },
        ),
      ]),
    );
  }
}

// ====================================================================
// CREATE OR EDIT
// ====================================================================

/// The feedback of one student for one class. Give the class and student for a
/// new one, or [feedbackId] to edit.
class ClassFeedbackForm extends StatelessWidget {
  const ClassFeedbackForm({
    super.key,
    this.feedbackId,
    this.requestId,
    this.studyGroupId,
    this.studentId,
  });

  final int? feedbackId;
  final int? requestId;
  final int? studyGroupId;
  final int? studentId;

  String get _query => feedbackId != null
      ? 'feedbackId=$feedbackId'
      : 'requestId=$requestId&studentId=$studentId'
          '${studyGroupId != null ? '&studyGroupId=$studyGroupId' : ''}';

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: 'Class Feedback',
        load: () async => asMap(await AcademicService.get(
            '/api/class-feedback/tutor/form?$_query')),
        builder: (context, form, reload, loading) => [_Fields(form)],
      );
}

class _Fields extends StatefulWidget {
  const _Fields(this.form);

  final Map<String, dynamic> form;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  late final Map<String, dynamic>? _saved = widget.form['feedback'] is Map
      ? asMap(widget.form['feedback'])
      : null;
  late int? _topicId =
      _id(_saved != null ? _saved['topicId'] : widget.form['suggestedTopicId']);
  late String? _understanding = _saved?['understanding'] as String?;
  late String? _homework = _saved?['homework'] as String?;
  late String? _participation = _saved?['participation'] as String?;
  late final _homeworkComment = _controller(_saved?['homeworkComment']);
  late final _participationComment =
      _controller(_saved?['participationComment']);
  late final _suggestions = _controller(_saved?['suggestions']);
  late List<int> _weak = [
    for (final w in maps(_saved?['weakAreas'])) _id(w['topicId'])!
  ];
  late final Map<int, TextEditingController> _notes = {
    for (final w in maps(_saved?['weakAreas']))
      _id(w['topicId'])!: _controller(w['note'])
  };
  bool _busy = false;

  TextEditingController _controller(dynamic text) =>
      TextEditingController(text: '${text ?? ''}');

  TextEditingController _note(int topicId) =>
      _notes.putIfAbsent(topicId, TextEditingController.new);

  @override
  void dispose() {
    _homeworkComment.dispose();
    _participationComment.dispose();
    _suggestions.dispose();
    for (final note in _notes.values) {
      note.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_understanding == null) {
      return showNotice(context, 'Required', 'Choose the understanding level.');
    }
    if (_participation == null) {
      return showNotice(context, 'Required', 'Choose the participation level.');
    }
    if (_weak.any((id) => _note(id).text.trim().isEmpty)) {
      return showNotice(context, 'Required', 'Explain every weak area.');
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(_saved != null ? 'Update feedback?' : 'Save feedback?'),
        content: Text(_saved != null
            ? 'The student will see the new version.'
            : 'The student and parents will see it. You can edit it for ${widget.form['editDays']} days.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (confirmed == true && mounted) await _save();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final body = {
      'requestId': widget.form['requestId'],
      'studyGroupId': widget.form['studyGroupId'],
      'studentId': widget.form['studentId'],
      'topicId': _topicId,
      'understanding': _understanding,
      'homework': _homework,
      'participation': _participation,
      'homeworkComment': _homeworkComment.text,
      'participationComment': _participationComment.text,
      'suggestions': _suggestions.text,
      'weakAreas': [
        for (final id in _weak) {'topicId': id, 'note': _note(id).text},
      ],
    };
    try {
      final result = asMap(_saved != null
          ? await AcademicService.put(
              '/api/class-feedback/tutor/${_saved['feedbackId']}', body)
          : await AcademicService.post('/api/class-feedback/tutor', body));
      if (!mounted) return;
      final navigator = Navigator.of(context);
      await showNotice(context, 'Class feedback', '${result['message']}');
      if (navigator.mounted) navigator.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showNotice(context, 'Error', error.toString());
    }
  }

  Widget _choices(dynamic options, String? value, ValueChanged<String> tap) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final option in texts(options))
            Semantics(
              inMutuallyExclusiveGroup: true,
              selected: option == value,
              child: Material(
                color: option == value ? refPrimary : Colors.white,
                shape: StadiumBorder(
                    side: BorderSide(
                        color: option == value ? refPrimary : refBorder)),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => tap(option),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    child: Text(option,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color:
                                option == value ? Colors.white : refText)),
                  ),
                ),
              ),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final form = widget.form;
    if (form['canEdit'] != true) {
      return AttendanceEmpty(
          'Feedback can only be changed for ${form['editDays']} days.');
    }
    final options = [
      for (final t in maps(form['topics']))
        AttendanceOption<int>(_id(t['topicId'])!, '${t['topicName']}'),
    ];
    final levels = asMap(form['levels']);
    final assignments = maps(form['assignments']);
    String topicName(int id) =>
        options.where((o) => o.value == id).map((o) => o.label).join();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AttendanceCard(children: [
        AttendanceTitle('${form['studentName']}'),
        AttendanceNote('${form['courseTitle']}'),
        AttendanceNote(_classWhen(form)),
      ]),
      AttendanceDropdown<int>(
        label: 'Topic of the class (optional)',
        placeholder: 'Select a topic',
        options: options,
        selected: [?_topicId],
        onChanged: (values) => setState(() => _topicId = values.first),
      ),
      const AttendanceSection('Understanding level'),
      _choices(levels['understanding'], _understanding,
          (value) => setState(() => _understanding = value)),
      const AttendanceSection('Homework performance (tap again to clear)'),
      if (assignments.isNotEmpty)
        AttendanceCard(children: [
          const AttendanceNote('Recent assignments in this subject:'),
          for (final a in assignments)
            AttendanceNote(
                '• ${a['title']}: ${a['status']}${a['obtainedMarks'] == null ? '' : ', ${a['obtainedMarks']}/${a['totalMarks']}'}'),
        ]),
      _choices(
          levels['homework'],
          _homework,
          (value) => setState(
              () => _homework = value == _homework ? null : value)),
      RefInput(
          label: 'Homework comment (optional)',
          controller: _homeworkComment,
          multiline: true,
          maxLength: 500),
      const AttendanceSection('Class participation'),
      _choices(levels['participation'], _participation,
          (value) => setState(() => _participation = value)),
      RefInput(
          label: 'About the participation (optional)',
          controller: _participationComment,
          multiline: true,
          maxLength: 500),
      const AttendanceSection('Weak areas'),
      AttendanceDropdown<int>(
        multiple: true,
        label: 'Topics the student is struggling with',
        placeholder: 'Select topics',
        options: options,
        selected: _weak,
        onChanged: (values) => setState(() => _weak = values),
      ),
      for (final id in _weak)
        RefInput(
            key: ValueKey(id),
            label: '${topicName(id)}: what is difficult?',
            controller: _note(id),
            multiline: true,
            maxLength: 500),
      const AttendanceSection('Improvement suggestions'),
      RefInput(
          controller: _suggestions,
          multiline: true,
          maxLength: 1000,
          placeholder:
              'For example: revise the last topic and practise extra exercises.'),
      AttendanceButton(
          title: _saved != null ? 'Update feedback' : 'Save feedback',
          busy: _busy,
          onPressed: _submit),
    ]);
  }
}
