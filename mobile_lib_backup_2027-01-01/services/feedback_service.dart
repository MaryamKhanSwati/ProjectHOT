import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

/// One feedback the logged-in user wrote or received.
class FeedbackEntry {
  const FeedbackEntry({
    required this.id,
    required this.rating,
    required this.comment,
    required this.date,
    required this.courseName,
    required this.reviewerName,
    required this.reviewerRole,
    required this.receiverName,
    required this.enrolmentStatus,
    required this.enrolmentStartedDate,
  });

  final int id;
  final int rating;
  final String comment;
  final DateTime? date;
  final String courseName;
  final String reviewerName;
  final String reviewerRole;
  final String receiverName;
  final String? enrolmentStatus;
  final DateTime? enrolmentStartedDate;

  factory FeedbackEntry.fromJson(Map<dynamic, dynamic> json) => FeedbackEntry(
        id: _int(json['id']),
        rating: _int(json['rating']),
        comment: '${json['comment'] ?? ''}',
        date: _date(json['date']),
        courseName: '${json['courseName'] ?? ''}',
        reviewerName: '${json['reviewerName'] ?? ''}',
        reviewerRole: '${json['reviewerRole'] ?? ''}',
        receiverName: '${json['receiverName'] ?? ''}',
        enrolmentStatus: json['enrolmentStatus'] as String?,
        enrolmentStartedDate: _date(json['enrolmentStartedDate']),
      );
}

/// An enrolment the logged-in user has not rated yet.
class PendingFeedback {
  const PendingFeedback({
    required this.counterpartId,
    required this.counterpartName,
    required this.courseId,
    required this.courseName,
    required this.requestGroupId,
    required this.startedDate,
    required this.status,
  });

  final int counterpartId;
  final String counterpartName;
  final int courseId;
  final String courseName;
  final int? requestGroupId;
  final DateTime? startedDate;
  final String status;

  factory PendingFeedback.fromJson(Map<dynamic, dynamic> json) =>
      PendingFeedback(
        counterpartId: _int(json['counterpartId']),
        counterpartName: '${json['counterpartName'] ?? ''}',
        courseId: _int(json['courseId']),
        courseName: '${json['courseName'] ?? ''}',
        requestGroupId: (json['requestGroupId'] as num?)?.toInt(),
        startedDate: _date(json['startedDate']),
        status: '${json['status'] ?? ''}',
      );
}

class FeedbackOverview {
  const FeedbackOverview({
    required this.averageRating,
    required this.totalCount,
    required this.starCounts,
    required this.received,
    required this.given,
    required this.pending,
  });

  final double averageRating;
  final int totalCount;

  /// Received ratings per star: index 0 is one star, index 4 is five.
  final List<int> starCounts;
  final List<FeedbackEntry> received;
  final List<FeedbackEntry> given;
  final List<PendingFeedback> pending;
}

class FeedbackService {
  FeedbackService._();

  static const _base = '/api/Feedback';

  static Future<FeedbackOverview> overview() async {
    final results = await Future.wait([
      _read('$_base/received'),
      _read('$_base/given'),
      _read('$_base/pending'),
    ]);
    final received = results[0];
    if (received is! Map) {
      throw const AttendanceException('The server returned an invalid response.');
    }

    return FeedbackOverview(
      averageRating: (received['averageRating'] as num?)?.toDouble() ?? 0,
      totalCount: _int(received['totalCount']),
      starCounts: [
        for (var i = 0; i < 5; i++)
          _int((received['starCounts'] as List?)?.elementAtOrNull(i)),
      ],
      received: _list(received['items'], FeedbackEntry.fromJson),
      given: _list(results[1], FeedbackEntry.fromJson),
      pending: _list(results[2], PendingFeedback.fromJson),
    );
  }

  static Future<FeedbackEntry> details(int id) async {
    final data = await _read('$_base/$id');
    if (data is Map) return FeedbackEntry.fromJson(data);
    throw const AttendanceException('The server returned an invalid response.');
  }

  static Future<void> submit(
    PendingFeedback target,
    int rating,
    String comment,
  ) async {
    await AttendanceService.read(ApiClient.post(_base, {
      'counterpartId': target.counterpartId,
      'courseId': target.courseId,
      'requestGroupId': target.requestGroupId,
      'rating': rating,
      'comment': comment,
    }));
  }

  static Future<dynamic> _read(String path) =>
      AttendanceService.read(ApiClient.get(path));
}

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

DateTime? _date(Object? value) =>
    value == null ? null : DateTime.tryParse('$value')?.toLocal();

List<T> _list<T>(
  Object? data,
  T Function(Map<dynamic, dynamic>) fromJson,
) =>
    data is List ? data.whereType<Map>().map(fromJson).toList() : <T>[];
