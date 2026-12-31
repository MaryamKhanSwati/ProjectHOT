import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/api_config.dart';

/// Uploaded files are private: the API serves one only through a short-lived
/// link, and gives that link only to people who may see the file.
///
/// [stored] is the path or full URL the API returned for the file.
Future<String> fileLink(String stored) async {
  final res = await ApiClient.get(
    '/api/Files/link?path=${Uri.encodeQueryComponent(stored)}',
  );

  if (res.statusCode == 200) {
    final url = jsonDecode(res.body)['url']?.toString() ?? '';
    if (url.isNotEmpty) return '$apiBaseUrl$url';
  }

  throw FileLinkException(
    ApiClient.messageFromBody(res.body) ?? 'Unable to open this file.',
  );
}

class FileLinkException implements Exception {
  FileLinkException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// [Image.network] for a private uploaded file.
class ProtectedImage extends StatefulWidget {
  const ProtectedImage(
    this.path, {
    super.key,
    this.fit,
    this.loadingBuilder,
    this.errorBuilder,
  });

  final String path;
  final BoxFit? fit;
  final ImageLoadingBuilder? loadingBuilder;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  State<ProtectedImage> createState() => _ProtectedImageState();
}

class _ProtectedImageState extends State<ProtectedImage> {
  late Future<String> _link = fileLink(widget.path);

  @override
  void didUpdateWidget(ProtectedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _link = fileLink(widget.path);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _link,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return widget.errorBuilder
                  ?.call(context, snapshot.error!, snapshot.stackTrace) ??
              Center(child: Text(snapshot.error.toString()));
        }

        if (snapshot.connectionState != ConnectionState.done ||
            !snapshot.hasData) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          );
        }

        return Image.network(
          snapshot.data!,
          fit: widget.fit,
          loadingBuilder: widget.loadingBuilder,
          errorBuilder: widget.errorBuilder,
        );
      },
    );
  }
}
