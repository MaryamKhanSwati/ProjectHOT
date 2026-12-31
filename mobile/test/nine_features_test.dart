import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_tutor/ClassFeedbackScreens.dart';
import 'package:house_of_tutor/FeedbackReplies.dart';
import 'package:house_of_tutor/ForgotPassword.dart';
import 'package:house_of_tutor/HelpCenter.dart';
import 'package:house_of_tutor/NotificationSettings.dart';
import 'package:house_of_tutor/ParentChatScreens.dart';
import 'package:house_of_tutor/ReceiptButton.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/StudyMaterials.dart';
import 'package:house_of_tutor/TicketDetail.dart';
import 'package:house_of_tutor/TutorWorkload.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/download_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

late List<http.Request> requests;

/// Answers each request by "METHOD /path".
void serve(Map<String, Object> answers) {
  ApiClient.testClient = MockClient((request) async {
    requests.add(request);
    final key = '${request.method} ${request.url.path}';
    final answer = answers[key];
    if (answer == null) return http.Response('{"message":"No $key"}', 404);
    return http.Response.bytes(utf8.encode(jsonEncode(answer)), 200);
  });
}

/// Lets a request finish and its message box open.
Future<void> answer(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

http.Request sent(String method, String path) => requests
    .lastWhere((r) => r.method == method && r.url.path == path);

Map<String, dynamic> body(http.Request request) =>
    jsonDecode(request.body) as Map<String, dynamic>;

Future<void> show(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(1200, 4800);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: page));
  await tester.pumpAndSettle();
}

Finder field(String label) => find.descendant(
    of: find.ancestor(of: find.text(label), matching: find.byType(RefInput)),
    matching: find.byType(TextField));

bool enabled(WidgetTester tester, String title) =>
    tester
        .widget<AttendanceButton>(
            find.widgetWithText(AttendanceButton, title))
        .onPressed !=
    null;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    requests = [];
  });
  tearDown(() => ApiClient.testClient = null);

  group('Forgot password', () {
    testWidgets('sends the details without a token, then shows the code',
        (tester) async {
      serve({
        'POST /api/PasswordReset/request': {
          'secret': 's1',
          'callCode': '4821',
          'message': 'Request saved.'
        },
        'POST /api/PasswordReset/status': {'status': 'Pending'},
      });
      await show(tester, const ForgotPasswordScreen());
      expect(enabled(tester, 'Send request'), isFalse);

      await tester.enterText(field('Email'), 'a@b.com');
      await tester.enterText(field('CNIC'), '3520112345671');
      await tester.enterText(
          field('Registered mobile number'), '03001234567');
      await tester.pump();
      await tester.tap(find.text('Send request'));
      await answer(tester);

      final request = sent('POST', '/api/PasswordReset/request');
      expect(body(request), {
        'email': 'a@b.com',
        'cnic': '3520112345671',
        'phone': '03001234567'
      });
      expect(request.headers.containsKey('Authorization'), isFalse);
      expect(find.text('Request saved.'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('4821'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(passwordResetKey), contains('s1'));
    });

    testWidgets('an approved request refuses two different passwords',
        (tester) async {
      SharedPreferences.setMockInitialValues(
          {passwordResetKey: '{"secret":"s1","callCode":"1"}'});
      serve({
        'POST /api/PasswordReset/status': {'status': 'Approved'}
      });
      await show(tester, const ForgotPasswordScreen());
      await tester.enterText(field('New password'), 'Abcdef1!');
      await tester.enterText(field('Repeat the new password'), 'Abcdef2!');
      await tester.pump();
      await tester.tap(find.text('Save password'));
      await tester.pumpAndSettle();
      expect(
          find.text('The two passwords are not the same.'), findsOneWidget);
      expect(requests.where((r) => r.url.path.endsWith('finish')), isEmpty);
    });

    testWidgets('an expired request can be started again', (tester) async {
      SharedPreferences.setMockInitialValues(
          {passwordResetKey: '{"secret":"s1","callCode":"1"}'});
      serve({
        'POST /api/PasswordReset/status': {'status': 'Expired'}
      });
      await show(tester, const ForgotPasswordScreen());
      expect(find.text('This request has expired.'), findsOneWidget);
      await tester.tap(find.text('Start a new request'));
      await tester.pumpAndSettle();
      expect(find.text('Ask for a password reset'), findsOneWidget);
    });
  });

  group('Help center', () {
    final answers = <String, Object>{
      'GET /api/Support/faqs': [
        {'faqId': 1, 'question': 'How to pay?', 'answer': 'Open My Fee.'}
      ],
      'GET /api/Support/tickets': <Object>[],
      'GET /api/Support/categories': ['Payment', 'Other'],
      'POST /api/Support/tickets': {'ticketId': 9, 'message': 'Ticket sent.'},
      'GET /api/Support/tickets/9': {
        'ticketId': 9,
        'subject': 'Fee',
        'category': 'Payment',
        'status': 'Closed',
        'createdAt': '2026-12-01T10:00:00',
        'replies': [
          {'replyId': 1, 'isAdmin': false, 'message': 'Help me'}
        ],
      },
    };

    testWidgets('shows answers and sends a new ticket', (tester) async {
      serve(answers);
      await show(tester, const HelpCenter());
      await tester.tap(find.text('How to pay?'));
      await tester.pump();
      expect(find.text('Open My Fee.'), findsOneWidget);

      await tester.tap(find.text('My tickets'));
      await tester.pump();
      expect(find.text('You have no tickets.'), findsOneWidget);

      await tester.tap(find.text('New ticket'));
      await tester.pump();
      expect(enabled(tester, 'Send ticket'), isFalse);
      await tester.tap(find.text('Select a category'));
      await tester.pump();
      await tester.tap(find.text('Payment'));
      await tester.pump();
      await tester.enterText(field('Subject'), 'Fee');
      await tester.enterText(field('Message'), 'Help me');
      await tester.pump();
      await tester.tap(find.text('Send ticket'));
      await answer(tester);
      expect(body(sent('POST', '/api/Support/tickets')),
          {'category': 'Payment', 'subject': 'Fee', 'message': 'Help me'});
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(TicketDetail), findsOneWidget);
    });

    testWidgets('a closed ticket has no reply box', (tester) async {
      serve(answers);
      await show(tester, const TicketDetail(ticketId: 9));
      expect(find.text('Help me'), findsOneWidget);
      expect(find.text('Send reply'), findsNothing);
    });

    testWidgets('a failed load can be tried again', (tester) async {
      serve({});
      await show(tester, const TicketDetail(ticketId: 9));
      expect(find.text('Try again'), findsOneWidget);
      serve(answers);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Fee'), findsOneWidget);
    });
  });

  testWidgets('a notification switch saves the choice', (tester) async {
    serve({
      'GET /api/NotificationPreference': [
        {'category': 'Messages', 'label': 'Messages', 'isEnabled': true}
      ],
      'PUT /api/NotificationPreference': {'message': 'Saved.'},
    });
    await show(tester, const NotificationSettings());
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(body(sent('PUT', '/api/NotificationPreference')),
        {'category': 'Messages', 'isEnabled': false});
  });

  testWidgets('parent chat sends a message and polls only while open',
      (tester) async {
    serve({
      'GET /api/ParentChat/messages/4': {
        'otherName': 'Sir Ali',
        'messages': <Object>[]
      },
      'POST /api/ParentChat/messages': {'messageId': 1},
    });
    await show(tester, const ParentChatThread(otherUserId: 4));
    expect(find.text('Sir Ali'), findsOneWidget);
    expect(find.text('Write the first message.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  Salam  ');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(body(sent('POST', '/api/ParentChat/messages')),
        {'otherUserId': 4, 'messageText': 'Salam'});

    final before = requests.length;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(requests.length, before + 1);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
    expect(requests.length, before + 1);
  });

  group('Study material', () {
    test('only PDF and pictures up to 10 MB are accepted', () {
      expect(materialFileProblem('notes.PDF', 100), isNull);
      expect(materialFileProblem('notes.docx', 100), contains('only PDF'));
      expect(materialFileProblem('a.png', 10 * 1024 * 1024 + 1),
          contains('10 MB'));
    });

    testWidgets('a student sees the shared files', (tester) async {
      serve({
        'GET /api/StudyMaterial/student': [
          {
            'materialId': 1,
            'courseId': 2,
            'courseTitle': 'Databases',
            'tutorName': 'Sir Ali',
            'title': 'Joins',
            'fileName': 'joins.pdf',
            'sizeBytes': 2048,
            'uploadedAt': '2026-12-01T10:00:00',
          }
        ]
      });
      await show(tester, const StudentMaterials());
      expect(find.text('Joins'), findsOneWidget);
      expect(find.text('Databases · Whole course'), findsOneWidget);
      expect(find.textContaining('joins.pdf · 2 KB'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);
    });

    testWidgets('a tutor without a verified course cannot share',
        (tester) async {
      serve({
        'GET /api/StudyMaterial/options': {
          'courses': <Object>[],
          'topics': <Object>[]
        },
        'GET /api/StudyMaterial/tutor': <Object>[],
      });
      await show(tester, const TutorMaterials());
      expect(find.text('Share a file'), findsNothing);
      expect(find.text('Nothing shared yet.'), findsOneWidget);
    });
  });

  testWidgets('a tutor replies to a review once', (tester) async {
    serve({
      'GET /api/FeedbackReply/7': {'canReply': true, 'reply': null},
      'POST /api/FeedbackReply/7': {'message': 'Reply saved.'},
    });
    await show(tester, const Scaffold(body: FeedbackReplyBox(feedbackId: 7)));
    await tester.enterText(find.byType(TextField), ' Thank you ');
    await tester.pump();
    await tester.tap(find.text('Post reply'));
    await answer(tester);
    expect(body(sent('POST', '/api/FeedbackReply/7')),
        {'replyText': 'Thank you'});
    expect(find.text('Reply saved.'), findsOneWidget);
  });

  group('Receipt', () {
    testWidgets('only a confirmed payment has one', (tester) async {
      await show(
          tester,
          const Scaffold(
              body: Column(children: [
            ReceiptButton(paymentId: 1, status: 'Pending'),
            ReceiptButton(paymentId: 2, status: 'Accepted'),
          ])));
      expect(find.text('Download receipt'), findsOneWidget);
    });

    testWidgets('saves Receipt_{id}.pdf to Downloads', (tester) async {
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(DownloadService.channel, (call) async {
        calls.add(call);
        return true;
      });
      serve({'GET /api/Receipt/2': 'pdf'});
      await show(
          tester,
          const Scaffold(
              body: ReceiptButton(paymentId: 2, status: 'accepted')));
      await tester.tap(find.text('Download receipt'));
      await tester.pumpAndSettle();
      expect(calls.single.method, 'save');
      expect(calls.single.arguments['name'], 'Receipt_2.pdf');
      expect(calls.single.arguments['mimeType'], 'application/pdf');
      expect(find.text('Receipt_2.pdf is in your Downloads folder.'),
          findsOneWidget);
    });
  });

  testWidgets('workload shows totals and asks for the next day',
      (tester) async {
    final totals = {
      'classes': 1,
      'completed': 0,
      'upcoming': 1,
      'notRecorded': 0,
      'cancelled': 0,
      'scheduledMinutes': 90,
      'availableMinutes': 180,
      'remainingMinutes': 90,
      'utilization': 50,
    };
    serve({
      'GET /api/Tutor/workload': {
        'today': '2026-12-31',
        'date': '2026-12-31',
        'weekStart': '2026-12-28',
        'weekEnd': '2027-01-03',
        'hasAvailability': true,
        'day': {'totals': totals, 'warnings': [], 'sessions': []},
        'week': {'totals': totals, 'warnings': [], 'days': []},
        'upcoming': [],
        'activeStudents': {'count': 0, 'students': []},
      },
    });
    await show(tester, const TutorWorkload());
    expect(find.text('1h 30m'), findsNWidgets(2));
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('No classes on this day.'), findsOneWidget);
    await tester.tap(find.byTooltip('Next day'));
    await tester.pumpAndSettle();
    expect(requests.last.url.queryParameters['date'], '2027-01-01');
  });

  testWidgets('class feedback checks the levels and sends the record',
      (tester) async {
    serve({
      'GET /api/class-feedback/tutor/form': {
        'requestId': 5,
        'studyGroupId': null,
        'studentId': 3,
        'studentName': 'Omar',
        'courseTitle': 'Databases',
        'classDate': '2026-12-30',
        'startTime': '10:00:00',
        'topics': [],
        'assignments': [],
        'levels': {
          'understanding': ['Good'],
          'homework': ['Average'],
          'participation': ['Active'],
        },
        'editDays': 7,
        'canEdit': true,
        'feedback': null,
      },
      'POST /api/class-feedback/tutor': {'message': 'Saved.'},
    });
    await show(
        tester, const ClassFeedbackForm(requestId: 5, studentId: 3));
    expect(requests.first.url.query, 'requestId=5&studentId=3');

    await tester.tap(find.text('Save feedback'));
    await answer(tester);
    expect(find.text('Choose the understanding level.'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Good'));
    await tester.tap(find.text('Active'));
    await tester.pump();
    await tester.tap(find.text('Save feedback'));
    await answer(tester);
    await tester.tap(find.text('Save'));
    await answer(tester);

    final record = body(sent('POST', '/api/class-feedback/tutor'));
    expect(record['understanding'], 'Good');
    expect(record['participation'], 'Active');
    expect(record['homework'], isNull);
    expect(record['weakAreas'], isEmpty);
  });

  testWidgets('a screen reloads after another page, not after a dialog',
      (tester) async {
    var loads = 0;
    await show(
        tester,
        RefScreen<int>(
          title: 'T',
          load: () async => ++loads,
          builder: (context, data, reload, loading) => [Text('load $data')],
        ));
    final context = tester.element(find.text('load 1'));
    showDialog<void>(context: context, builder: (_) => const Text('dialog'));
    await tester.pumpAndSettle();
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    expect(loads, 1);

    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    expect(loads, 2);
  });
}
