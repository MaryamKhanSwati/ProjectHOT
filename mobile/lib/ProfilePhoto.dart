import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart' show showNotice;
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/api_config.dart';

// Optional profile photos of students and tutors. JPG or PNG, up to 5 MB.

const int _maxBytes = 5 * 1024 * 1024;
const int _maxSide = 800;
const Color _color = Color(0xFF1E8E7E);

/// The server gives a path with a signed link; an image needs the whole address.
String? photoUrl(dynamic url) {
  final path = '${url ?? ''}';
  if (path.isEmpty) return null;
  return '$apiBaseUrl/${path.replaceFirst(RegExp(r'^/+'), '')}';
}

/// The picture of a tutor card, or what the card showed before when there is none.
class TutorPhoto extends StatelessWidget {
  const TutorPhoto(
      {super.key,
      required this.url,
      required this.size,
      required this.fallback});

  final dynamic url;
  final double size;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final address = photoUrl(url);
    if (address == null) return fallback;
    return ClipOval(
      child: Image.network(address,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback),
    );
  }
}

/// Returns the chosen picture's path, or null when nothing usable was chosen.
/// A copy of the photo no larger than [_maxSide] pixels on its long side.
/// Returns [path] itself when it is already small or cannot be read.
Future<String> shrinkPhoto(String path) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(
        await File(path).readAsBytes());
    final info = await ui.ImageDescriptor.encoded(buffer);
    final wide = info.width >= info.height;
    if ((wide ? info.width : info.height) <= _maxSide) return path;
    final codec = await info.instantiateCodec(
        targetWidth: wide ? _maxSide : null,
        targetHeight: wide ? null : _maxSide);
    final frame = await codec.getNextFrame();
    final png =
        await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    if (png == null) return path;
    final copy = File('${Directory.systemTemp.path}/'
        'profile_${DateTime.now().microsecondsSinceEpoch}.png');
    await copy.writeAsBytes(png.buffer.asUint8List());
    return copy.path;
  } catch (_) {
    return path;
  }
}

Future<String?> pickPhoto(BuildContext context) async {
  final result = await FilePicker.platform.pickFiles(type: FileType.image);
  final file = result?.files.firstOrNull;
  final path = file?.path;
  if (file == null || path == null) return null;
  String? problem;
  var chosen = path;
  if (!RegExp(r'\.(jpe?g|png)$', caseSensitive: false).hasMatch(file.name)) {
    problem = 'Only JPG and PNG photos are allowed.';
  } else {
    chosen = await shrinkPhoto(path);
    // The limit applies to what is really uploaded.
    final size = chosen == path ? file.size : await File(chosen).length();
    if (size > _maxBytes) problem = 'The photo must be 5 MB or smaller.';
  }
  if (problem == null) return chosen;
  if (context.mounted) await showNotice(context, 'Photo not used', problem);
  return null;
}

/// [signupToken] is given during registration, when there is no login yet.
/// Returns the new photo link.
Future<String?> uploadPhoto(String path, {String? signupToken}) async {
  final response = await ApiClient.uploadFile(
    '/api/ProfileImage',
    file: File(path),
    fields: {if (signupToken != null) 'locationToken': signupToken},
    auth: signupToken == null,
  );
  Object? data;
  try {
    data = jsonDecode(response.body);
  } catch (_) {
    // Some error responses have no body.
  }
  if (response.statusCode != 200) {
    throw Exception(data is Map && data['message'] != null
        ? data['message']
        : 'The photo could not be saved.');
  }
  return data is Map ? data['url']?.toString() : null;
}

/// Optional photo on the signup screens. It is uploaded after the account is
/// created.
class SignupPhoto extends StatelessWidget {
  const SignupPhoto({super.key, required this.path, required this.onChanged});

  final String? path;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Semantics(
            button: true,
            label: 'Add profile photo',
            child: GestureDetector(
              onTap: () async {
                final chosen = await pickPhoto(context);
                if (chosen != null) onChanged(chosen);
              },
              child: CircleAvatar(
                radius: 44,
                backgroundColor: Colors.white,
                backgroundImage: path == null ? null : FileImage(File(path!)),
                child: path == null
                    ? const Icon(Icons.add_a_photo,
                        size: 28, color: Colors.grey)
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Text('Profile photo (optional)',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
          if (path != null)
            TextButton(
              onPressed: () => onChanged(null),
              child: const Text('Remove'),
            ),
          const SizedBox(height: 12),
        ],
      );
}

/// The signed-in student's or tutor's own photo, with a button to change it.
class MyPhoto extends StatefulWidget {
  const MyPhoto({super.key, this.size = 88});

  final double size;

  @override
  State<MyPhoto> createState() => _MyPhotoState();
}

class _MyPhotoState extends State<MyPhoto> {
  String _name = '';
  String? _url;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await AcademicService.get('/api/ProfileImage/me');
      if (!mounted || me is! Map) return;
      setState(() {
        _name = '${me['name'] ?? ''}';
        _url = me['url']?.toString();
      });
    } catch (_) {
      // The initials stay.
    }
  }

  Future<void> _change() async {
    final path = await pickPhoto(context);
    if (path == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final url = await uploadPhoto(path);
      if (mounted) setState(() => _url = url);
    } catch (error) {
      if (mounted) {
        await showNotice(context, 'Photo not saved',
            '$error'.replaceFirst('Exception: ', ''));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final initials = _name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TutorPhoto(
          url: _url,
          size: widget.size,
          fallback: CircleAvatar(
            radius: widget.size / 2,
            backgroundColor: _color,
            child: Text(initials.isEmpty ? '?' : initials,
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: widget.size * 0.34)),
          ),
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.all(8),
            child: SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else
          TextButton(
            onPressed: _change,
            child: Text(_url == null ? 'Add photo' : 'Change photo'),
          ),
      ],
    );
  }
}
