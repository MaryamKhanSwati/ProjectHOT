// The four options of a question. With onChoose they can be selected; otherwise
// they show the chosen answer and, when it is known, the correct one.
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';

const List<String> quizLetters = ['A', 'B', 'C', 'D'];

class QuizOptions extends StatelessWidget {
  const QuizOptions(this.question,
      {super.key, this.selected, this.correct, this.onChoose});

  final Map question;
  final String? selected;
  final String? correct;
  final ValueChanged<String>? onChoose;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final letter in quizLetters) _option(letter),
        ],
      );

  Widget _option(String letter) {
    final text = '$letter. ${question['option$letter'] ?? ''}';
    final choose = onChoose;
    if (choose != null) {
      return AttendanceCheckRow(
        multiple: false,
        label: text,
        checked: selected == letter,
        onTap: () => choose(letter),
      );
    }

    final isCorrect = correct == letter;
    final isWrong = selected == letter && question['isCorrect'] == false;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        '$text${isCorrect ? '  (correct)' : ''}'
        '${selected == letter ? '  (chosen)' : ''}',
        style: TextStyle(
          color: isCorrect
              ? const Color(0xff15803d)
              : isWrong
                  ? attendanceDanger
                  : attendanceText,
          fontWeight: isCorrect || selected == letter
              ? FontWeight.w700
              : FontWeight.w400,
        ),
      ),
    );
  }
}
