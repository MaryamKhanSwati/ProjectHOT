import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/api_config.dart';
import 'package:house_of_tutor/services/attendance_service.dart';
import 'package:house_of_tutor/services/auth_store.dart';
import 'package:house_of_tutor/services/earnings_service.dart';

/// Calls for the assessment and progress screens. Errors arrive as
/// [AttendanceException], the same type the other class screens show.
class AcademicService {
  AcademicService._();

  static Future<dynamic> get(String path) =>
      AttendanceService.read(ApiClient.get(path));

  static Future<dynamic> post(String path, [Object? body]) =>
      AttendanceService.read(ApiClient.post(path, body ?? const {}));

  static Future<dynamic> put(String path, Object? body) =>
      AttendanceService.read(ApiClient.put(path, body));

  static Future<dynamic> delete(String path) =>
      AttendanceService.read(ApiClient.delete(path));

  /// Opens a protected file in an app installed on the device. The bytes are
  /// fetched with the login token and kept in the temporary folder.
  static Future<void> open(String path, String fileName) async {
    final response = await ApiClient.getBytes(path);
    if (response.statusCode != 200) {
      throw AttendanceException(
          ApiClient.messageFromBody(response.body) ??
              'Could not open the file (error ${response.statusCode}).',
          statusCode: response.statusCode);
    }
    // One folder per server path, so equal file names do not overwrite each other.
    final temporary = await getTemporaryDirectory();
    final folder = Directory(
        '${temporary.path}/view/${path.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}');
    await folder.create(recursive: true);
    final file = File('${folder.path}/${fileName.split(RegExp(r'[/\\]')).last}');
    await file.writeAsBytes(response.bodyBytes, flush: true);
    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done) {
      throw const AttendanceException(
          'No app on this device can open this file. Use Download instead.');
    }
  }

  static Future<dynamic> submit(int assessmentId, List<PlatformFile> files) async {
    await AuthStore.instance.hydrate();
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$apiBaseUrl/api/student/assessments/$assessmentId/submit'),
    );
    request.headers['Authorization'] = 'Bearer ${AuthStore.instance.token}';
    request.headers['Accept'] = 'application/json';
    for (final file in files) {
      final path = file.path;
      request.files.add(path != null
          ? await http.MultipartFile.fromPath('files', path, filename: file.name)
          : http.MultipartFile.fromBytes('files', file.bytes!,
              filename: file.name));
    }
    return AttendanceService.read(request
        .send()
        .timeout(const Duration(minutes: 5))
        .then(http.Response.fromStream));
  }

  /// Saves a PDF report or a submitted file where the user chooses.
  static Future<bool> download(String path, String fileName) =>
      EarningsService.downloadReport(path, fileName);
}
