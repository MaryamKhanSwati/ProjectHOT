import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/attendance_service.dart';
import 'package:house_of_tutor/services/earnings_service.dart';

/// Saves a protected file of the API into the phone's Downloads folder.
class DownloadService {
  DownloadService._();

  static const channel = MethodChannel('house_of_tutor/downloads');

  /// The bytes of a protected file, fetched with the login token.
  static Future<Uint8List> fetch(String path) async {
    final response = await ApiClient.getBytes(path);
    if (response.statusCode != 200) {
      throw AttendanceException(response.statusCode == 404
          ? 'File not found.'
          : 'Download failed (${response.statusCode}).');
    }
    return response.bodyBytes;
  }

  static String mimeType(String fileName) =>
      switch (fileName.split('.').last.toLowerCase()) {
        'pdf' => 'application/pdf',
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        _ => 'application/octet-stream',
      };

  /// Downloads [path] and tells the user where the file is.
  static Future<void> download(
      BuildContext context, String path, String fileName) async {
    final navigator = Navigator.of(context);
    Future<void> notice(String title, String message) async {
      if (navigator.mounted) {
        await showNotice(navigator.context, title, message);
      }
    }

    try {
      final safe = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      if (await _saveToDownloads(path, safe)) {
        await notice('Saved', '$safe is in your Downloads folder.');
      }
    } catch (error) {
      await notice(
          'Download',
          error is PlatformException
              ? error.message ?? 'The file could not be saved.'
              : error.toString());
    }
  }

  /// Returns true when the file is in Downloads. Phones without that support
  /// (below Android 10, and other systems) get the "Save as" dialog instead.
  static Future<bool> _saveToDownloads(String path, String name) async {
    final bytes = await fetch(path);
    try {
      final saved = await channel.invokeMethod<bool>('save', {
        'name': name,
        'mimeType': mimeType(name),
        'bytes': bytes,
      });
      if (saved == true) return true;
    } on MissingPluginException {
      // Not Android.
    }
    await EarningsService.downloadReport(path, name);
    return false;
  }
}
