import 'package:house_of_tutor/PeriodGroups.dart';
import 'package:house_of_tutor/FeedbackReplies.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart' show rows;
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/services/attendance_service.dart'
    show niceDate;
import 'package:house_of_tutor/FeedbackDialog.dart';
import 'package:house_of_tutor/services/feedback_service.dart';

/// Feedback and ratings of the logged-in student or tutor. The server decides
/// which of the two it is, so both drawers open the same screen.
class MyFeedbackScreen extends StatefulWidget {
  const MyFeedbackScreen({super.key, this.initialTab});

  /// "Topics" opens the topic feedback tab, as a notification does.
  final String? initialTab;

  @override
  State<MyFeedbackScreen> createState() => _MyFeedbackScreenState();
}

class _MyFeedbackScreenState extends State<MyFeedbackScreen> {
  static const _received = 'Received';
  static const _given = 'Given';
  static const _toRate = 'To Rate';
  static const _topicsTab = 'Topics';

  final _page = GlobalKey<AttendancePageState<FeedbackOverview>>();
  late String _tab = widget.initialTab ?? _received;

  List<Map<String, dynamic>> _topics = const [];
  String? _topicsError;

  Future<FeedbackOverview> _load() async {
    final overview = FeedbackService.overview();
    // A problem here must not hide the other tabs.
    try {
      _topics = rows(await AcademicService.get('/api/Feedback/topics'));
      _topicsError = null;
    } catch (error) {
      _topics = const [];
      _topicsError = '$error';
    }
    return overview;
  }

  Future<void> _rateTopic(Map<String, dynamic> t) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => FeedbackDialog(
        name: '${t['counterpartName']}',
        course: '${t['courseName']}\nTopic: ${t['topicName']}',
        color: attendancePrimary,
        commentRequired: true,
        onSubmit: (rating, comment) async {
          try {
            final result =
                await AcademicService.post('/api/Feedback/topics', {
              'classKind': t['classKind'],
              'classId': t['classId'],
              'topicId': t['topicId'],
              'studentId': t['studentId'],
              'rating': rating,
              'comment': comment.trim(),
            });
            if (mounted) {
              showAttendanceMessage(context,
                  '${result is Map ? result['message'] : 'Feedback saved.'}');
            }
          } catch (error) {
            if (mounted) {
              showAttendanceMessage(context, '$error', error: true);
            }
          }
        },
      ),
    );
    // Also after a refusal: the list may be out of date.
    if (mounted) await _page.currentState?.reload();
  }

  Future<void> _rate(PendingFeedback target) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => FeedbackDialog(
        name: target.counterpartName,
        course: target.courseName,
        color: attendancePrimary,
        commentRequired: true,
        onSubmit: (rating, comment) async {
          try {
            await FeedbackService.submit(target, rating, comment);
            if (mounted) {
              showAttendanceMessage(context, 'Feedback submitted successfully');
            }
          } catch (error) {
            if (mounted) {
              showAttendanceMessage(context, '$error', error: true);
            }
          }
        },
      ),
    );
    // Also after a refusal: the list may be out of date.
    if (mounted) await _page.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return AttendancePage<FeedbackOverview>(
      key: _page,
      title: 'Feedback & Ratings',
      load: _load,
      builder: (context, data) => [
        _Narrow(children: [
          // The summary counts overall ratings only, not topic feedback.
          if (_tab != _topicsTab) _Summary(data),
          AttendanceTabs(
            options: const [_received, _given, _toRate, _topicsTab],
            value: _tab,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
          ...switch (_tab) {
            _received => data.received.isEmpty
                ? const [AttendanceEmpty('No feedback received yet.')]
                : [
                    PeriodGroups<FeedbackEntry>(
                      key: const ValueKey('received'),
                      items: data.received,
                      dateOf: (f) => f.date?.toLocal(),
                      ratingOf: (f) => f.rating,
                      render: (f) => _EntryCard(f, given: false),
                    )
                  ],
            _given => data.given.isEmpty
                ? const [AttendanceEmpty('You have not given any feedback yet.')]
                : [
                    PeriodGroups<FeedbackEntry>(
                      key: const ValueKey('given'),
                      items: data.given,
                      dateOf: (f) => f.date?.toLocal(),
                      ratingOf: (f) => f.rating,
                      render: (f) => _EntryCard(f, given: true),
                    )
                  ],
            _topicsTab => _topicList(),
            _ => data.pending.isEmpty
                ? const [AttendanceEmpty('Nothing to rate right now.')]
                : [for (final p in data.pending) _pendingCard(p)],
          },
        ]),
      ],
    );
  }

  List<Widget> _topicList() {
    if (_topicsError != null) {
      return [
        AttendanceCard(children: [
          Text(_topicsError!),
          AttendanceButton(
            title: 'Try again',
            outlined: true,
            onPressed: () => _page.currentState?.reload(),
          ),
        ]),
      ];
    }
    if (_topics.isEmpty) {
      return const [
        AttendanceEmpty(
            'No covered topics yet. A topic appears here after your tutor records it for a class you both attended.')
      ];
    }
    return [
      PeriodGroups<Map<String, dynamic>>(
        items: _topics,
        dateOf: (t) => t['classDate'],
        ratingOf: (t) => t['theirs'] is Map ? t['theirs']['rating'] : null,
        noun: 'topics',
        averageLabel: 'average received',
        render: _topicCard,
      )
    ];
  }

  Widget _topicCard(Map<String, dynamic> t) {
    final mine = t['mine'], theirs = t['theirs'];
    final canGive = t['canGive'] == true;
    final kind = switch (t['classKind']) {
      'Individual' => '',
      'Makeup' => ' · Make-up',
      _ => ' · Group',
    };
    return AttendanceCard(children: [
      AttendanceTitle('${t['topicName']}'),
      AttendanceNote(
          '${t['courseName']} · class of ${niceDate('${t['classDate']}')}$kind'),
      AttendanceNote('With ${t['counterpartName']}'),
      Align(
        alignment: Alignment.centerLeft,
        child: AttendanceBadge(
          status: mine != null ? 'Completed' : 'Scheduled',
          label: mine != null
              ? 'Given'
              : canGive
                  ? 'Pending'
                  : 'Closed',
        ),
      ),
      if (mine is Map) ..._topicText('Your feedback', mine),
      if (theirs is Map) ..._topicText('From ${t['counterpartName']}', theirs),
      if (canGive)
        AttendanceButton(title: 'Give Feedback', onPressed: () => _rateTopic(t)),
    ]);
  }

  List<Widget> _topicText(String label, Map<dynamic, dynamic> feedback) {
    final date = DateTime.tryParse('${feedback['date']}')?.toLocal();
    return [
      const SizedBox(height: 8),
      AttendanceNote(
          date == null ? label : '$label · ${_formatDate(date)}'),
      _Stars((feedback['rating'] as num?) ?? 0),
      Text('${feedback['comment'] ?? ''}'),
    ];
  }

  Widget _pendingCard(PendingFeedback target) => AttendanceCard(
        children: [
          AttendanceTitle(target.counterpartName),
          AttendanceNote(target.courseName),
          AttendanceNote([
            target.status,
            if (target.startedDate != null)
              'booked ${_formatDate(target.startedDate!)}',
          ].join(' · ')),
          AttendanceButton(
            title: 'Give Feedback',
            onPressed: () => _rate(target),
          ),
        ],
      );
}

/// Keeps the content readable on tablets and in the browser.
class _Narrow extends StatelessWidget {
  const _Narrow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );
}

class _Stars extends StatelessWidget {
  const _Stars(this.rating, {this.size = 18});

  final num rating;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$rating out of 5 stars',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var star = 1; star <= 5; star++)
              Icon(
                rating >= star - 0.25
                    ? Icons.star_rounded
                    : rating >= star - 0.75
                        ? Icons.star_half_rounded
                        : Icons.star_outline_rounded,
                color: _starColor,
                size: size,
              ),
          ],
        ),
      );
}

const Color _starColor = Color(0xFFF5B82E);

/// Average, total and the spread of the ratings received.
class _Summary extends StatelessWidget {
  const _Summary(this.data);

  final FeedbackOverview data;

  @override
  Widget build(BuildContext context) {
    final total = data.totalCount;

    return AttendanceCard(
      children: [
        Row(
          children: [
            Column(
              children: [
                Text(
                  total == 0 ? '–' : data.averageRating.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    color: attendanceText,
                  ),
                ),
                _Stars(data.averageRating),
                AttendanceNote('$total review${total == 1 ? '' : 's'}'),
              ],
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                children: [
                  for (var star = 5; star >= 1; star--)
                    _bar(star, data.starCounts[star - 1], total),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _bar(int star, int count, int total) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            SizedBox(width: 12, child: Text('$star', style: _small)),
            const Icon(Icons.star_rounded, size: 12, color: _starColor),
            const SizedBox(width: 6),
            Expanded(
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : count / total,
                minHeight: 7,
                borderRadius: BorderRadius.circular(4),
                color: _starColor,
                backgroundColor: attendanceBorder,
              ),
            ),
            SizedBox(
              width: 26,
              child: Text('$count', textAlign: TextAlign.end, style: _small),
            ),
          ],
        ),
      );

  static const _small = TextStyle(fontSize: 12, color: attendanceMuted);
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(this.entry, {required this.given});

  final FeedbackEntry entry;

  /// Written by the user, so the other person is the receiver.
  final bool given;

  @override
  Widget build(BuildContext context) => AttendanceCard(
        onTap: () => openAttendancePage(context, FeedbackDetailScreen(entry.id)),
        children: [
          AttendanceTitle(
              given ? 'To ${entry.receiverName}' : entry.reviewerName),
          const SizedBox(height: 4),
          Row(
            children: [
              _Stars(entry.rating),
              const Spacer(),
              if (entry.date != null)
                Text(
                  _formatDate(entry.date!),
                  style:
                      const TextStyle(fontSize: 12, color: attendanceMuted),
                ),
            ],
          ),
          AttendanceNote(entry.courseName),
          if (entry.comment.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                entry.comment,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      );
}

class FeedbackDetailScreen extends StatelessWidget {
  const FeedbackDetailScreen(this.id, {super.key});

  final int id;

  @override
  Widget build(BuildContext context) {
    return AttendancePage<FeedbackEntry>(
      title: 'Feedback Details',
      load: () => FeedbackService.details(id),
      builder: (context, f) => [
        _Narrow(children: [
          AttendanceCard(
            children: [
              Center(child: _Stars(f.rating, size: 34)),
              Center(child: AttendanceNote('${f.rating} out of 5')),
              const AttendanceSection('Comment'),
              Text(f.comment.isEmpty ? 'No comment.' : f.comment),
              const AttendanceSection('Details'),
              _row('From', '${f.reviewerName} (${f.reviewerRole})'),
              _row('To', f.receiverName),
              _row('Course', f.courseName),
              if (f.date != null) _row('Submitted', _formatDate(f.date!)),
              if (f.enrolmentStartedDate != null)
                _row('Booked', _formatDate(f.enrolmentStartedDate!)),
              if (f.enrolmentStatus != null)
                _row('Enrolment', f.enrolmentStatus!),
            ],
          ),
          FeedbackReplyBox(feedbackId: id),
        ]),
      ],
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 90,
              child: Text(label,
                  style: const TextStyle(color: attendanceMuted)),
            ),
            Expanded(child: Text(value)),
          ],
        ),
      );
}

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
