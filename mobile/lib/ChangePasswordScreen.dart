import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

/// The password rules, the same as on the server.
List<({String label, bool met})> passwordRules(String password) => [
      (label: 'At least 8 characters', met: password.length >= 8),
      (label: 'One uppercase letter (A-Z)', met: password.contains(RegExp('[A-Z]'))),
      (label: 'One lowercase letter (a-z)', met: password.contains(RegExp('[a-z]'))),
      (label: 'One number (0-9)', met: password.contains(RegExp('[0-9]'))),
      (
        label: 'One special character (!@#\$...)',
        met: password.contains(RegExp('[^A-Za-z0-9]'))
      ),
    ];

/// Why the form cannot be sent, or null when it can.
String? passwordChangeProblem(String current, String next, String confirm) {
  if (current.isEmpty || next.isEmpty) return 'Fill in every field.';
  if (!passwordRules(next).every((rule) => rule.met)) {
    return 'Please make sure your new password meets all the requirements listed below.';
  }
  if (next != confirm) return 'The new passwords do not match.';
  if (current == next) {
    return 'Your new password should be different from your current password.';
  }
  return null;
}

/// Change password, for every role.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  final Set<TextEditingController> _visible = {};
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_current, _next, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final problem =
        passwordChangeProblem(_current.text, _next.text, _confirm.text);
    if (problem != null) {
      showAttendanceMessage(context, problem, error: true);
      return;
    }
    setState(() => _busy = true);
    final ok = await academicAction(
      context,
      () => AcademicService.post('/api/Auth/change-password', {
        'oldPassword': _current.text,
        'newPassword': _next.text,
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  Widget _field(TextEditingController controller, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: controller,
          obscureText: !_visible.contains(controller),
          enableSuggestions: false,
          autocorrect: false,
          maxLength: 100,
          onChanged: (_) => setState(() {}),
          decoration: attendanceInput(label).copyWith(
            counterText: '',
            suffixIcon: IconButton(
              tooltip: _visible.contains(controller) ? 'Hide' : 'Show',
              icon: Icon(_visible.contains(controller)
                  ? Icons.visibility_off
                  : Icons.visibility),
              onPressed: () => setState(() {
                if (!_visible.remove(controller)) _visible.add(controller);
              }),
            ),
          ),
        ),
      );

  Widget _strength(List<({String label, bool met})> rules) {
    final score = rules.where((rule) => rule.met).length;
    final color = score <= 2
        ? Colors.red
        : score <= 4
            ? Colors.orange
            : Colors.green;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [
        Expanded(
          child: LinearProgressIndicator(
              value: score / rules.length,
              color: color,
              backgroundColor: const Color(0xFFE2E8F0)),
        ),
        const SizedBox(width: 10),
        Text(
            score <= 2
                ? 'Weak'
                : score <= 4
                    ? 'Fair'
                    : 'Strong',
            style: TextStyle(color: color, fontWeight: FontWeight.bold)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rules = passwordRules(_next.text);
    final match = _next.text == _confirm.text;
    return Scaffold(
      backgroundColor: attendanceBackground,
      appBar: attendanceAppBar('Change Password'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _field(_current, 'Current password'),
          _field(_next, 'New password'),
          if (_next.text.isNotEmpty) _strength(rules),
          _field(_confirm, 'Confirm new password'),
          if (_confirm.text.isNotEmpty)
            Text(match ? 'Passwords match' : 'Passwords do not match',
                style: TextStyle(color: match ? Colors.green : Colors.red)),
          const SizedBox(height: 8),
          for (final rule in rules)
            Row(children: [
              Icon(rule.met ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 16, color: rule.met ? Colors.green : Colors.grey),
              const SizedBox(width: 8),
              Expanded(child: Text(rule.label)),
            ]),
          const SizedBox(height: 16),
          AttendanceButton(
              title: 'Change Password', busy: _busy, onPressed: _save),
        ],
      ),
    );
  }
}
