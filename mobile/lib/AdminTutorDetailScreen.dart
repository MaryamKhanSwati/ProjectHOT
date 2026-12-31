import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:url_launcher/url_launcher.dart';

const Color _primary = Color(0xFF1E8E7E);

/// Full details of one tutor, with tap to call and tap to email.
class AdminTutorDetailScreen extends StatefulWidget {
  const AdminTutorDetailScreen({super.key, required this.tutorId});

  final int tutorId;

  @override
  State<AdminTutorDetailScreen> createState() => _AdminTutorDetailScreenState();
}

class _AdminTutorDetailScreenState extends State<AdminTutorDetailScreen> {
  Map<String, dynamic>? _tutor;
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    Map<String, dynamic>? tutor;
    var error = 'Unable to load tutor details.';
    try {
      final response =
          await ApiClient.get('/api/Admin/tutor/${widget.tutorId}');
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode == 200) {
        tutor = Map<String, dynamic>.from(data as Map);
      } else if (data is Map && data['message'] != null) {
        error = '${data['message']}';
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _tutor = tutor;
      _error = tutor == null ? error : '';
      _loading = false;
    });
  }

  Future<void> _open(String scheme, String value) async {
    var opened = false;
    try {
      opened = await launchUrl(Uri(scheme: scheme, path: value));
    } catch (_) {}
    if (!opened && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('No app can open $value')));
    }
  }

  String _text(dynamic value, [String suffix = '']) {
    final text = '${value ?? ''}'.trim();
    return text.isEmpty ? 'Not provided' : '$text$suffix';
  }

  Widget _row(IconData icon, String title, String value,
          {VoidCallback? onTap}) =>
      ListTile(
        leading: Icon(icon, color: _primary),
        title: Text(title,
            style: const TextStyle(fontSize: 12, color: Colors.grey)),
        subtitle: Text(value,
            style: const TextStyle(fontSize: 14, color: Colors.black87)),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        onTap: onTap,
      );

  Widget _card(String title, List<Widget> children) => Card(
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              ...children,
            ],
          ),
        ),
      );

  Widget _details(Map<String, dynamic> tutor) {
    final phone = '${tutor['phone'] ?? ''}'.trim();
    final email = '${tutor['email'] ?? ''}'.trim();
    final call = phone.isEmpty ? null : () => _open('tel', phone);
    final mail = email.isEmpty ? null : () => _open('mailto', email);
    final subjects = tutor['subjects'] is List ? tutor['subjects'] as List : [];
    final rating = tutor['rating'] is num ? tutor['rating'] as num : 0;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(_text(tutor['fullName']),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Center(child: Chip(label: Text('${tutor['status'] ?? 'Pending'}'))),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: call,
                icon: const Icon(Icons.call, size: 18),
                label: const Text('Call'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: mail,
                icon: const Icon(Icons.email_outlined, size: 18),
                label: const Text('Email'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _card('Personal Information', [
          _row(Icons.email_outlined, 'Email Address', _text(email),
              onTap: mail),
          _row(Icons.phone_outlined, 'Phone Number', _text(phone), onTap: call),
          _row(Icons.badge_outlined, 'CNIC / ID Number', _text(tutor['cnic'])),
          _row(Icons.school_outlined, 'Qualification',
              _text(tutor['qualification'])),
          _row(
              Icons.work_outline,
              'Teaching Experience',
              _text(tutor['experience'],
                  '${tutor['experience']}' == '1' ? ' Year' : ' Years')),
          _row(Icons.place_outlined, 'Primary Location',
              _text(tutor['location'])),
          _row(Icons.explore_outlined, 'Teaching Radius',
              _text(tutor['radius'], ' KM')),
        ]),
        _card('Subjects', [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: subjects.isEmpty
                ? const Text('No subjects added yet.')
                : Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final subject in subjects)
                        Chip(label: Text('$subject')),
                    ],
                  ),
          ),
        ]),
        _card('Performance Overview', [
          _row(Icons.star_outline, 'Average Rating', rating.toStringAsFixed(1)),
          _row(Icons.reviews_outlined, 'Total Reviews',
              '${tutor['totalReviews'] ?? 0}'),
        ]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: const Text('Tutor Details'),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black87,
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: _primary))
            : _tutor == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error),
                        TextButton(
                            onPressed: _load, child: const Text('Try again')),
                      ],
                    ),
                  )
                : _details(_tutor!),
      );
}
