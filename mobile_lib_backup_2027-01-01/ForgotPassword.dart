import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/attendance_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The secret stays on this phone, so only this phone can finish the reset.
const String passwordResetKey = 'passwordReset';

// These calls are made before the user is logged in.
Future<Map<String, dynamic>> _post(String path, Object body) async => asMap(
    await AttendanceService.read(
        ApiClient.post('/api/PasswordReset/$path', body, auth: false)));

const Map<String, String> _messages = {
  'Pending':
      'Waiting for the Admin. Keep your phone on: the Admin will call your registered number.',
  'Rejected': 'The Admin did not approve this request.',
  'Expired': 'This request has expired.',
  'Used': 'This request was already used.',
};

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  Future<Map<String, dynamic>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(passwordResetKey);
    if (text == null) return {'status': 'None'};
    final saved = asMap(jsonDecode(text));
    final answer = await _post('status', {'secret': saved['secret']});
    return {...saved, 'status': answer['status']};
  }

  Future<void> _startAgain(Future<void> Function() reload) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(passwordResetKey);
    await reload();
  }

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: 'Forgot password',
        load: _load,
        builder: (context, data, reload, loading) {
          final status = '${data['status']}';
          if (status == 'None') return [_RequestForm(onSent: reload)];
          if (status == 'Approved') {
            return [_NewPasswordForm(secret: '${data['secret']}')];
          }
          return [
            AttendanceCard(children: [
              AttendanceTitle(_messages[status] ?? status),
              if (status == 'Pending') ...[
                const AttendanceNote(
                    'Read this code to the Admin when they call:'),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: SelectableText(
                    '${data['callCode']}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 32,
                        letterSpacing: 6,
                        fontWeight: FontWeight.w800,
                        color: refPrimary),
                  ),
                ),
                AttendanceButton(
                    title: 'Check again', busy: loading, onPressed: reload),
              ],
              AttendanceButton(
                  title: 'Start a new request',
                  outlined: true,
                  onPressed: () => _startAgain(reload)),
            ]),
          ];
        },
      );
}

class _RequestForm extends StatefulWidget {
  const _RequestForm({required this.onSent});

  final Future<void> Function() onSent;

  @override
  State<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends State<_RequestForm> {
  final _email = TextEditingController();
  final _cnic = TextEditingController();
  final _phone = TextEditingController();
  bool _busy = false;

  bool get _ready => [_email, _cnic, _phone].every((c) => c.text.trim() != '');

  @override
  void dispose() {
    _email.dispose();
    _cnic.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      final result = await _post('request',
          {'email': _email.text, 'cnic': _cnic.text, 'phone': _phone.text});
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          passwordResetKey,
          jsonEncode(
              {'secret': result['secret'], 'callCode': result['callCode']}));
      if (!mounted) return;
      await showNotice(context, 'Request sent', '${result['message']}');
      await widget.onSent();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not sent', error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    void changed(String _) => setState(() {});
    return AttendanceCard(children: [
      const AttendanceTitle('Ask for a password reset'),
      const AttendanceNote('Enter the same details that you used to register.'),
      const SizedBox(height: 10),
      RefInput(
          label: 'Email',
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          onChanged: changed),
      RefInput(
          label: 'CNIC',
          controller: _cnic,
          keyboardType: TextInputType.number,
          maxLength: 15,
          placeholder: '13 digits',
          onChanged: changed),
      RefInput(
          label: 'Registered mobile number',
          controller: _phone,
          keyboardType: TextInputType.phone,
          maxLength: 16,
          placeholder: '03001234567',
          onChanged: changed),
      AttendanceButton(
          title: 'Send request',
          busy: _busy,
          onPressed: _ready ? _send : null),
    ]);
  }
}

class _NewPasswordForm extends StatefulWidget {
  const _NewPasswordForm({required this.secret});

  final String secret;

  @override
  State<_NewPasswordForm> createState() => _NewPasswordFormState();
}

class _NewPasswordFormState extends State<_NewPasswordForm> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_password.text != _again.text) {
      await showNotice(
          context, 'Password', 'The two passwords are not the same.');
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _post('finish',
          {'secret': widget.secret, 'newPassword': _password.text});
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(passwordResetKey);
      if (!mounted) return;
      final navigator = Navigator.of(context);
      await showNotice(context, 'Done', '${result['message']}');
      if (navigator.mounted) navigator.pop();
    } catch (error) {
      if (mounted) await showNotice(context, 'Not changed', error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    void changed(String _) => setState(() {});
    final ready = _password.text.isNotEmpty && _again.text.isNotEmpty;
    return AttendanceCard(children: [
      const AttendanceTitle('Choose a new password'),
      const AttendanceNote(
          'At least 8 characters, with a capital letter, a small letter, a number and a special character.'),
      const SizedBox(height: 10),
      RefInput(
          label: 'New password',
          controller: _password,
          obscure: true,
          onChanged: changed),
      RefInput(
          label: 'Repeat the new password',
          controller: _again,
          obscure: true,
          onChanged: changed),
      AttendanceButton(
          title: 'Save password',
          busy: _busy,
          onPressed: ready ? _save : null),
    ]);
  }
}
