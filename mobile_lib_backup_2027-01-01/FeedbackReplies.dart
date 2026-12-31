import 'package:flutter/material.dart';
import 'package:house_of_tutor/FeatureWidgets.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/academic_service.dart';

/// Shows the tutor's reply to a review, or lets the tutor write it once.
class FeedbackReplyBox extends StatefulWidget {
  const FeedbackReplyBox({super.key, required this.feedbackId});

  final int feedbackId;

  @override
  State<FeedbackReplyBox> createState() => _FeedbackReplyBoxState();
}

class _FeedbackReplyBoxState extends State<FeedbackReplyBox> {
  final _text = TextEditingController();
  bool _busy = false;

  String get _path => '/api/FeedbackReply/${widget.feedbackId}';

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(Future<void> Function() reload) async {
    setState(() => _busy = true);
    final saved = await runFeatureAction(context,
        () => AcademicService.post(_path, {'replyText': _text.text.trim()}));
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) await reload();
  }

  @override
  Widget build(BuildContext context) => ReferenceStyle(
        child: RefLoad<Map<String, dynamic>>(
          loadKey: widget.feedbackId,
          load: () async => asMap(await AcademicService.get(_path)),
          builder: (context, data, error, loading, reload) {
            final reply = data?['reply'];
            if (reply is Map) {
              return AttendanceCard(children: [
                const AttendanceTitle("Tutor's reply"),
                RefBody('${reply['replyText']}'),
                AttendanceNote(localDateTime(reply['createdAt'])),
              ]);
            }
            if (data?['canReply'] != true) return const SizedBox.shrink();
            return AttendanceCard(children: [
              const AttendanceTitle('Reply to this review'),
              const AttendanceNote(
                  'Everyone who opens your reviews can read it. You can reply only once.'),
              const SizedBox(height: 10),
              RefInput(
                  controller: _text,
                  multiline: true,
                  maxLength: 500,
                  placeholder: 'Write your reply',
                  onChanged: (_) => setState(() {})),
              AttendanceButton(
                  title: 'Post reply',
                  busy: _busy,
                  onPressed: _text.text.trim().isEmpty
                      ? null
                      : () => _send(reload)),
            ]);
          },
        ),
      );
}

/// The reviews of one tutor with the tutor's replies.
class TutorReviews extends StatelessWidget {
  const TutorReviews({super.key, required this.tutorId});

  final int tutorId;

  Widget _stars(int rating) => Semantics(
        label: '$rating out of 5 stars',
        child: Row(children: [
          for (var star = 1; star <= 5; star++)
            Icon(star <= rating ? Icons.star : Icons.star_border,
                size: 18, color: const Color(0xfff5b82e)),
        ]),
      );

  @override
  Widget build(BuildContext context) => RefScreen<Map<String, dynamic>>(
        title: 'Reviews',
        load: () async => asMap(
            await AcademicService.get('/api/FeedbackReply/tutor/$tutorId')),
        builder: (context, data, reload, loading) {
          final reviews = maps(data['reviews']);
          return [
            AttendanceCard(children: [
              AttendanceTitle('${data['tutorName']}'),
              AttendanceNote(reviews.isEmpty
                  ? 'No reviews yet'
                  : '${data['averageRating']} of 5 from ${reviews.length} review(s)'),
            ]),
            if (reviews.isEmpty) const AttendanceEmpty('Nothing to show.'),
            for (final review in reviews)
              AttendanceCard(children: [
                _stars((review['rating'] as num?)?.toInt() ?? 0),
                AttendanceNote(
                    '${review['courseName']} · ${localDateTime(review['feedbackDate'])}'),
                RefBody('${review['comment'] ?? ''}'.isEmpty
                    ? 'No comment.'
                    : '${review['comment']}'),
                if (review['reply'] is Map)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: refLightGreen,
                      border: Border.all(color: refBorder),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ReferenceLabel("Tutor's reply"),
                        RefBody('${review['reply']['replyText']}'),
                      ],
                    ),
                  ),
              ]),
          ];
        },
      );
}
