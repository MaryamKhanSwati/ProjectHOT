// Tutor: write the questions of a final quiz, review the whole quiz and publish
// it. Pass [course] for a new quiz, or [quizId] for an existing one (read-only
// once published).
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/QuizOptions.dart';
import 'package:house_of_tutor/services/academic_service.dart';

const int _maxQuestions = 100;

/// The first problem with a question, or null.
String? checkQuizQuestion(Map question) {
  String text(String key) => '${question[key] ?? ''}'.trim();
  final options = [for (final l in quizLetters) text('option$l')];
  if (question['topicId'] == null) return 'Choose the topic.';
  if (text('questionText').isEmpty) return 'Write the question.';
  if (options.any((o) => o.isEmpty)) return 'Fill in all four options.';
  if (options.map((o) => o.toLowerCase()).toSet().length != 4) {
    return 'The four options must be different.';
  }
  if (question['correctOption'] == null) return 'Choose the correct answer.';
  return null;
}

class FinalQuizForm extends StatefulWidget {
  const FinalQuizForm({super.key, this.course, this.quizId});

  final Map? course;
  final int? quizId;

  @override
  State<FinalQuizForm> createState() => _FinalQuizFormState();
}

class _FinalQuizFormState extends State<FinalQuizForm> {
  late int? _quizId = widget.quizId;
  final _instructions = TextEditingController();
  List<Map<String, dynamic>> _questions = [];
  Map<String, dynamic>? _data;
  bool _review = false;
  bool _busy = false;
  bool _unsaved = false;

  @override
  void dispose() {
    _instructions.dispose();
    super.dispose();
  }

  // The quiz is read once; loading again must not undo what was typed.
  Future<Map<String, dynamic>> _load() async {
    if (_data != null) return _data!;
    final data = widget.quizId != null
        ? Map<String, dynamic>.from(await AcademicService.get(
            '/api/final-quiz/tutor/${widget.quizId}') as Map)
        : <String, dynamic>{
            ...Map<String, dynamic>.from(widget.course!),
            'status': 'Draft',
            'questions': <dynamic>[],
          };
    _questions = rows(data['questions']);
    _instructions.text = '${data['instructions'] ?? ''}';
    return _data = data;
  }

  void _change(List<Map<String, dynamic>> next) => setState(() {
        _unsaved = true;
        _questions = next;
      });

  Future<dynamic> _store() async {
    final data = _data!;
    final body = {
      'courseId': data['courseId'],
      'studentId': data['studentId'],
      'studyGroupId': data['studyGroupId'],
      'instructions': _instructions.text,
      'questions': _questions,
    };
    final result = _quizId != null
        ? await AcademicService.put('/api/final-quiz/$_quizId', body)
        : await AcademicService.post('/api/final-quiz', body);
    _quizId = (result['quizId'] as num).toInt();
    if (mounted) setState(() => _unsaved = false);
    return result;
  }

  Future<void> _run(Future<dynamic> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await academicAction(context, action);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  Future<void> _publish() async {
    final yes = await confirmAcademic(context, 'Publish final quiz',
        'The student can take it once and is notified now. You cannot change it afterwards.');
    if (!yes || !mounted) return;
    await _run(() async {
      final saved = await _store();
      return AcademicService.post(
          '/api/final-quiz/${saved['quizId']}/publish');
    });
  }

  Future<void> _edit(int index, Map<String, dynamic> question) async {
    final kept = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _QuestionDialog(
        number: index + 1,
        question: question,
        topics: rows(_data!['topics']),
      ),
    );
    if (kept == null || !mounted) return;
    final next = [..._questions];
    if (index < next.length) {
      next[index] = kept;
    } else {
      next.add(kept);
    }
    _change(next);
  }

  Future<void> _remove(int index) async {
    final yes = await confirmAcademic(
        context, 'Remove question', 'Remove question ${index + 1}?');
    if (yes && mounted) _change([..._questions]..removeAt(index));
  }

  Future<void> _leave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Leave without saving?'),
        content: const Text('The questions you changed are not saved yet.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: TextButton.styleFrom(foregroundColor: attendanceDanger),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  List<Widget> _content(BuildContext context, Map<String, dynamic> data) {
    final draft = data['status'] == 'Draft';
    final topics = rows(data['topics']);
    String topicName(Map q) =>
        topics
            .where((t) => t['topicId'] == q['topicId'])
            .map((t) => '${t['topicName']}')
            .firstOrNull ??
        '${q['topicName'] ?? 'Topic'}';
    final missing = topics
        .where((t) => !_questions.any((q) => q['topicId'] == t['topicId']))
        .toList();
    final showAll = _review || !draft;
    final editable = draft && !_review;

    return [
      AttendanceCard(children: [
        AttendanceTitle(
            '${data['courseTitle']}${data['isRetake'] == true ? ' (retake)' : ''}'),
        AttendanceNote((data['students'] as List? ?? []).join(', ')),
        AttendanceNote('${_questions.length} questions, 1 mark each'),
        if (!draft) ...[
          const SizedBox(height: 6),
          Align(
              alignment: Alignment.centerLeft,
              child: academicBadge('${data['status']}')),
        ],
      ]),
      if (draft)
        AttendanceCard(children: [
          AttendanceTitle(
              'Topics covered: ${topics.length - missing.length} of ${topics.length}'),
          AttendanceNote(missing.isNotEmpty
              ? 'Still needs a question: ${missing.map((t) => t['topicName']).join(', ')}'
              : 'The whole course is covered.'),
        ]),
      if (editable)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: _instructions,
            maxLength: 2000,
            minLines: 2,
            maxLines: 6,
            onChanged: (_) {
              if (!_unsaved) setState(() => _unsaved = true);
            },
            decoration: attendanceInput('Instructions (optional)'),
          ),
        )
      else if (_instructions.text.isNotEmpty)
        AttendanceCard(children: [AttendanceNote(_instructions.text)]),
      const AttendanceSection('Questions'),
      if (_questions.isEmpty) const AttendanceEmpty('No questions yet.'),
      for (var i = 0; i < _questions.length; i++)
        AttendanceCard(children: [
          AttendanceTitle('${i + 1}. ${_questions[i]['questionText']}'),
          AttendanceNote('Topic: ${topicName(_questions[i])}'),
          if (showAll)
            QuizOptions(_questions[i],
                correct: _questions[i]['correctOption']?.toString())
          else
            AttendanceNote(
                'Correct answer: ${_questions[i]['correctOption']}. '
                '${_questions[i]['option${_questions[i]['correctOption']}']}'),
          if (editable) ...[
            AttendanceButton(
              outlined: true,
              title: 'Edit',
              onPressed: () => _edit(i, _questions[i]),
            ),
            AttendanceButton(
              outlined: true,
              danger: true,
              title: 'Remove',
              onPressed: () => _remove(i),
            ),
          ],
        ]),
      if (editable) ...[
        if (_questions.length < _maxQuestions)
          AttendanceButton(
            title: 'Add question',
            onPressed: () => _edit(_questions.length, {
              'topicId': missing.firstOrNull?['topicId'],
              'questionText': '',
              for (final l in quizLetters) 'option$l': '',
              'correctOption': null,
            }),
          ),
        AttendanceButton(
          outlined: true,
          title: 'Save draft',
          busy: _busy,
          onPressed: _questions.isEmpty ? null : () => _run(_store),
        ),
        AttendanceButton(
          title: 'Review quiz',
          onPressed: _questions.isEmpty
              ? null
              : () => setState(() => _review = true),
        ),
      ],
      if (draft && _review) ...[
        AttendanceButton(
          title: 'Publish quiz',
          busy: _busy,
          onPressed: missing.isNotEmpty ? null : _publish,
        ),
        AttendanceButton(
          outlined: true,
          title: 'Back to editing',
          onPressed: () => setState(() => _review = false),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_unsaved,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: AttendancePage<Map<String, dynamic>>(
          title: _review ? 'Review Final Quiz' : 'Final Quiz',
          load: _load,
          builder: _content,
        ),
      );
}

class _QuestionDialog extends StatefulWidget {
  const _QuestionDialog({
    required this.number,
    required this.question,
    required this.topics,
  });

  final int number;
  final Map<String, dynamic> question;
  final List<Map<String, dynamic>> topics;

  @override
  State<_QuestionDialog> createState() => _QuestionDialogState();
}

class _QuestionDialogState extends State<_QuestionDialog> {
  late final Map<String, dynamic> _question = {...widget.question};
  late final Map<String, TextEditingController> _fields = {
    for (final key in ['questionText', for (final l in quizLetters) 'option$l'])
      key: TextEditingController(text: '${widget.question[key] ?? ''}'),
  };
  String? _error;

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _keep() {
    for (final field in _fields.entries) {
      _question[field.key] = field.value.text;
    }
    final error = checkQuizQuestion(_question);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, _question);
  }

  Widget _field(String key, String label, int maxLength) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: _fields[key],
          maxLength: maxLength,
          minLines: 1,
          maxLines: 4,
          decoration: attendanceInput(label),
        ),
      );

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: attendanceBackground,
        insetPadding: const EdgeInsets.all(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AttendanceTitle('Question ${widget.number}'),
              const SizedBox(height: 10),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 4),
                      AttendanceDropdown<int>(
                        label: 'Topic',
                        placeholder: 'Choose the topic',
                        selected: [
                          if (_question['topicId'] != null)
                            (_question['topicId'] as num).toInt(),
                        ],
                        options: [
                          for (final t in widget.topics)
                            AttendanceOption((t['topicId'] as num).toInt(),
                                '${t['topicName']}'),
                        ],
                        onChanged: (value) => setState(
                            () => _question['topicId'] = value.firstOrNull),
                      ),
                      _field('questionText', 'Question', 1000),
                      for (final l in quizLetters)
                        _field('option$l', 'Option $l', 300),
                      const AttendanceSection('Correct answer'),
                      AttendanceTabs(
                        options: quizLetters,
                        value: '${_question['correctOption'] ?? ''}',
                        onChanged: (value) => setState(
                            () => _question['correctOption'] = value),
                      ),
                    ],
                  ),
                ),
              ),
              if (_error != null)
                Text(_error!,
                    style: const TextStyle(color: attendanceDanger)),
              AttendanceButton(title: 'Keep question', onPressed: _keep),
              AttendanceButton(
                title: 'Cancel',
                outlined: true,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      );
}
