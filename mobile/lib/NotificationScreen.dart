import 'package:house_of_tutor/TutorRecord.dart';
import 'package:house_of_tutor/AdminTutorMonitoring.dart';
import 'package:house_of_tutor/StudentHome.dart';
import 'package:house_of_tutor/TutorHome.dart';
import 'package:house_of_tutor/TopicStudy.dart';
import 'package:house_of_tutor/MyFeedbackScreen.dart';
import 'package:house_of_tutor/ClassFeedbackScreens.dart';
import 'package:house_of_tutor/ParentChatScreens.dart';
import 'package:house_of_tutor/TicketDetail.dart';
import 'package:house_of_tutor/StudyMaterials.dart';
import 'package:house_of_tutor/Announcements.dart';
import 'package:house_of_tutor/AttendanceHistory.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/IndividualMakeups.dart';
import 'package:house_of_tutor/Recommendations.dart';
import 'package:house_of_tutor/ScheduleRequestsScreen.dart';
import 'package:house_of_tutor/StudentAttendanceVerify.dart';
import 'package:house_of_tutor/ClassCancellationRequestsScreen.dart';
import 'package:house_of_tutor/TutorGroupAttendance.dart';
import 'package:house_of_tutor/TutorAssessmentDetail.dart';
import 'package:house_of_tutor/StudentAssessments.dart';
import 'package:house_of_tutor/AcademicDashboard.dart';
import 'package:house_of_tutor/MakeupClassDetail.dart';
import 'package:house_of_tutor/ParentChildFee.dart';
import 'package:house_of_tutor/StudentAllClasses.dart';
import 'package:house_of_tutor/StudentMyFee.dart';
import 'package:house_of_tutor/TutorAllClasses.dart';
import 'package:house_of_tutor/TutorEarningsDashboard.dart';
import 'package:house_of_tutor/TutorPayment.dart';
import 'package:house_of_tutor/TutorStudentRequest.dart';
import 'package:house_of_tutor/AdminTutorReplacement.dart';
import 'package:house_of_tutor/ParentChildReplacement.dart';
import 'package:house_of_tutor/StudentTutorReplacement.dart';
import 'package:house_of_tutor/TutorReplacementAssignments.dart';
import 'package:house_of_tutor/services/attendance_service.dart';
import 'package:house_of_tutor/services/auth_store.dart';
import 'package:house_of_tutor/services/in_app_notification_service.dart';
import 'package:house_of_tutor/EarlyWarnings.dart';
import 'package:house_of_tutor/FinalQuizPerformance.dart';
import 'package:house_of_tutor/LessonDetail.dart';
import 'package:house_of_tutor/StudentFinalQuiz.dart';
import 'package:house_of_tutor/TutorLessons.dart';
import 'package:house_of_tutor/LearningGoals.dart';
import 'package:house_of_tutor/StudyPlan.dart';

/// Category chip and icon of each notification type.
const Map<String, (String, IconData)> _typeInfo = {
  'announcement': ('Announcement', Icons.campaign),
  'passwordreset': ('Account', Icons.lock_reset),
  'supportreply': ('Support', Icons.support_agent),
  'parentmessage': ('Message', Icons.forum),
  'studymaterial': ('Study material', Icons.folder_open),
  'feedbackreply': ('Feedback', Icons.rate_review),
  'classfeedback': ('Class feedback', Icons.fact_check),
  'tutorleave': ('Schedule', Icons.beach_access),
  'tutormonitoring': ('Account', Icons.admin_panel_settings),
  'studyreminder': ('Study plan', Icons.event_available),
  'studyrecommendation': ('Study advice', Icons.school),
  'tutorrecommendation': ('Recommendation', Icons.thumb_up),
  'newtutorrequest': ('Tutor request', Icons.school),
  'requestaccepted': ('Request', Icons.check_circle_outline),
  'requestrejected': ('Request', Icons.highlight_off),
  'upcomingclassreminder': ('Class reminder', Icons.event),
  'classrescheduled': ('Schedule update', Icons.update),
  'paymentrecorded': ('Payment', Icons.payments),
  'paymentconfirmed': ('Payment', Icons.verified),
  'paymentrejected': ('Payment', Icons.highlight_off),
  'makeupscheduled': ('Make-up class', Icons.event_repeat),
  'makeupcancelled': ('Make-up class', Icons.event_busy),
  'assessmentcreated': ('Assessment', Icons.quiz),
  'assignmentpublished': ('Assignment', Icons.assignment),
  'assignmentdeadline': ('Assignment deadline', Icons.alarm),
  'assignmentsubmitted': ('Submission', Icons.upload_file),
  'assignmentreviewed': ('Submission', Icons.rate_review),
  'resultpublished': ('Result', Icons.grade),
  'assessmentfailed': ('Result', Icons.error_outline),
  'markscorrected': ('Result', Icons.edit),
  'performancebelowthreshold': ('Performance', Icons.trending_down),
  'monthlyreportavailable': ('Monthly report', Icons.insights),
  'tutorwarning': ('Tutor record', Icons.report_problem),
  'classarrival': ('Class', Icons.where_to_vote),
  'feechoice': ('Fee', Icons.request_quote),
  'attendancesubmitted': ('Attendance', Icons.fact_check),
  'attendanceaccepted': ('Attendance', Icons.task_alt),
  'attendancerejected': ('Attendance', Icons.report_problem),
};

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen>
    with WidgetsBindingObserver {
  static const Color _primary = Color(0xFF1E8E7E);
  static const Color _tealDark = Color(0xFF0F665B);
  static const Color _tealSoft = Color(0xFFE3F4F1);
  static const Color _tealBorder = Color(0xFFB4DFD7);
  static const Color _background = Color(0xFFF3F7F6);
  static const Color _surfaceAlt = Color(0xFFF8FBFA);
  static const Color _line = Color(0xFFE2ECE9);
  static const Color _text = Color(0xFF17312E);
  static const Color _secondary = Color(0xFF546864);
  static const Color _muted = Color(0xFF7B8D89);
  static const TextStyle _stateStyle =
      TextStyle(color: _muted, fontSize: 13, height: 1.45);

  String _filter = 'All';

  List<InAppNotification> _items = [];
  bool _loading = true;
  bool _refreshing = false;
  bool _markingAll = false;
  int? _busyId;
  String? _error;
  String _role = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  Future<void> _initialize() async {
    await AuthStore.instance.hydrate();
    if (!mounted) return;
    setState(() => _role = AuthStore.instance.role ?? '');
    await _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(pullRefresh: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load({bool pullRefresh = false}) async {
    if (!mounted) return;
    setState(() {
      if (pullRefresh) {
        _refreshing = true;
      } else {
        _loading = true;
      }
      _error = null;
    });
    try {
      final items = await InAppNotificationService.fetchMine();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        _refreshing = false;
      });
      await NotificationCountStore.refresh();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _refreshing = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _markAllRead() async {
    if (_markingAll || !_items.any((item) => !item.isRead)) return;
    setState(() => _markingAll = true);
    try {
      await InAppNotificationService.markAllRead();
      final now = DateTime.now();
      if (!mounted) return;
      setState(() {
        _items = _items.map((item) => item.copyWith(isRead: true, readAt: now)).toList();
        _markingAll = false;
      });
      NotificationCountStore.clear();
      _message('All notifications marked as read.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _markingAll = false);
      _message(error.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _openItem(InAppNotification item) async {
    if (_busyId != null) return;
    setState(() => _busyId = item.notificationId);
    try {
      if (!item.isRead) {
        await InAppNotificationService.markRead(item.notificationId);
        if (!mounted) return;
        setState(() {
          _items = _items
              .map((row) => row.notificationId == item.notificationId
                  ? row.copyWith(isRead: true, readAt: DateTime.now())
                  : row)
              .toList();
        });
        await NotificationCountStore.refresh();
      }

      final Widget? destination = _destinationFor(item);
      if (destination != null && mounted) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => destination),
        );
        await NotificationCountStore.refresh();
      }
    } catch (error) {
      if (mounted) {
        _message(error.toString().replaceFirst('Exception: ', ''), error: true);
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Widget? _destinationFor(InAppNotification item) {
    final role = _role.toLowerCase();
    final route = (item.actionRoute ?? '').toLowerCase();
    final type = item.notificationType.toLowerCase();

    // Support tickets, parent messages, study material and feedback.
    final linkedId = item.actionId;
    if (route == 'studentmaterials' && role == 'student') {
      return const StudentMaterials();
    }
    // Topic study, course restrictions and topic feedback.
    if (route == 'topicstudy' && role == 'student') {
      return const TopicStudyScreen();
    }
    if (route == 'tutortopicrequests' && role == 'tutor') {
      return const TutorStudentRequest();
    }
    if (route == 'tutorrestrictions' && role == 'tutor') {
      return const TutorHome();
    }
    if (route == 'studentrestrictions' && role == 'student') {
      return const StudentHome();
    }
    if (route == 'adminrestrictions' && role == 'admin') {
      return const AdminTutorMonitoring(initialView: 'Restrictions');
    }
    // Late arrival, warnings and fee choices.
    if (route == 'tutorrecord' && role == 'tutor') return const TutorRecord();
    if (route == 'studentattendancehistory' && role == 'student') {
      return const AttendanceHistory(role: AttendanceRole.student);
    }
    if (route == 'admintutormonitoring' && role == 'admin') {
      return AdminTutorMonitoring(
          initialView:
              item.title == 'Disputed class report' ? 'Reports' : null);
    }
    if (route == 'topicfeedback' && (role == 'student' || role == 'tutor')) {
      return const MyFeedbackScreen(initialTab: 'Topics');
    }
    if (linkedId != null) {
      if (route == 'supportticketdetail') {
        return TicketDetail(ticketId: linkedId);
      }
      if (route == 'parentchatthread' &&
          (role == 'parent' || role == 'tutor')) {
        return ParentChatThread(otherUserId: linkedId);
      }
      if (route == 'feedbackdetail') return FeedbackDetailScreen(linkedId);
      if (route == 'classfeedbackdetail') {
        return ClassFeedbackDetail(feedbackId: linkedId);
      }
      if (route == 'learninggoal' && role == 'student') {
        return GoalDetail(goalId: linkedId);
      }
      if (route == 'parentclassfeedback' && role == 'parent') {
        return ClassFeedbackHistory(role: 'parent', studentId: linkedId);
      }
    }

    if ((route == 'announcements' || type == 'announcement') && role != 'admin') {
      return AnnouncementsScreen(isParent: role == 'parent');
    }
    if (route == 'tutorstudentrequest' && role == 'tutor') {
      return const TutorStudentRequest();
    }
    if (route == 'studentallclasses' && role == 'student') {
      return const StudentAllClasses();
    }
    if (route == 'tutorallclasses' && role == 'tutor') {
      return const TutorAllClasses();
    }
    if (route == 'earlywarnings' && role == 'tutor') {
      return const EarlyWarnings();
    }
    if (route == 'studyplan' && role == 'student') {
      return const StudyPlan();
    }
    if (route == 'tutorlessons' && role == 'tutor') {
      return const TutorLessons();
    }
    if (route == 'tutorearnings' && role == 'tutor') {
      return const TutorEarningsDashboard();
    }
    if ((route == 'paymentScreen'.toLowerCase() || route == 'tutorpayment') &&
        role == 'tutor') {
      return const TutorPayment();
    }
    if (route == 'studentfee' && role == 'student') {
      return const StudentMyFee();
    }
    if (route == 'parentchildfee' && role == 'parent') {
      return const ParentChildFee();
    }

    // Smart Tutor Replacement notifications (actionRoute
    // "/tutor-replacement"). Each role lands on its own screen; parents
    // receive the linked child's studentId as actionId.
    if (route == '/tutor-replacement' || route == 'tutorreplacement') {
      if (role == 'student') {
        return const StudentTutorReplacementScreen();
      }
      if (role == 'tutor') {
        return const TutorReplacementAssignmentsScreen();
      }
      if (role == 'admin') {
        return const AdminTutorReplacementScreen();
      }
      if (role == 'parent' && item.actionId != null) {
        return ParentChildReplacementScreen(
          child: {'studentId': item.actionId},
        );
      }
      return null;
    }

    // Assessments, results and progress reports.
    final academicId = item.actionId;
    if (academicId != null) {
      // Lesson plans and final quizzes.
      if (route == 'lessondetail' && (role == 'student' || role == 'tutor')) {
        return LessonDetail(lessonId: academicId);
      }
      if (route == 'studentfinalquiz' && role == 'student') {
        return StudentFinalQuiz(quizId: academicId);
      }
      if (route == 'studentfinalquizperformance' && role == 'student') {
        return FinalQuizPerformance(quizId: academicId);
      }
      if (route == 'tutorfinalquizperformance' && role == 'tutor') {
        return FinalQuizPerformance(attemptId: academicId);
      }
      if (route == 'studentassessment' && role == 'student') {
        return StudentAssessmentDetail(assessmentId: academicId);
      }
      if (route == 'tutorassessment' && role == 'tutor') {
        return TutorAssessmentDetail(assessmentId: academicId);
      }
      if (route == 'parentacademic' && role == 'parent') {
        return AcademicDashboard(
          path: '/api/academics/parent/children/$academicId',
          title: 'Child Progress',
        );
      }
    }

    // Make-up class scheduled / cancelled.
    final makeupClassId = item.actionId;
    if (route == 'makeupdetail' && makeupClassId != null) {
      for (final viewer in AttendanceRole.values) {
        if (viewer.name == role) {
          return MakeupClassDetail(makeupClassId: makeupClassId, role: viewer);
        }
      }
    }

    // Reschedule and preschedule requests.
    if (route == 'notification' && (role == 'student' || role == 'tutor')) {
      return ScheduleRequestsScreen(
          role: role == 'tutor' ? 'Tutor' : 'Student');
    }
    if (route == 'individualmakeups' && (role == 'tutor' || role == 'student')) {
      return IndividualMakeups(tutor: role == 'tutor');
    }
    if (route == 'studentrecommendations' && role == 'student') {
      return const Recommendations();
    }
    if (route == 'tutorgroupattendance' && role == 'tutor') return const TutorGroupAttendance();
    if (route == 'tutorattendancehistory' && role == 'tutor') {
      return const AttendanceHistory(role: AttendanceRole.tutor);
    }
    if (route == 'studentattendanceverify' && role == 'student') {
      return StudentAttendanceVerify(attendanceId: item.actionId);
    }
    if (route == 'tutorcancellationrequests' && role == 'tutor') {
      return const ClassCancellationRequestsScreen(isTutor: true);
    }
    if (route == 'studentcancellationrequests' && role == 'student') {
      return const ClassCancellationRequestsScreen(isTutor: false);
    }
    // Admin decisions are sent without a route.
    if ((type == 'attendanceaccepted' || type == 'attendancerejected') &&
        role == 'tutor') {
      return const AttendanceHistory(role: AttendanceRole.tutor);
    }
    if (route == 'studentgroupfees' && role == 'student') return const StudentMyFee();
    if (route == 'parentgroupfees' && role == 'parent') {
      return const ParentChildFee();
    }

    // Fallback routing for older notification rows without an ActionRoute.
    if (type == 'newtutorrequest' && role == 'tutor') {
      return const TutorStudentRequest();
    }
    if ((type == 'requestaccepted' || type == 'requestrejected' ||
            type == 'classrescheduled') &&
        role == 'student') {
      return const StudentAllClasses();
    }
    if (type == 'classrescheduled' && role == 'tutor') {
      return const TutorAllClasses();
    }
    if (type.startsWith('payment') && role == 'tutor') {
      return const TutorPayment();
    }
    if (type.startsWith('payment') && role == 'student') {
      return const StudentMyFee();
    }
    if (type.startsWith('payment') && role == 'parent') {
      return const ParentChildFee();
    }
    return null;
  }

  void _message(String text, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: error ? const Color(0xFFB91C1C) : _primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _category(String type) => _typeInfo[type.toLowerCase()]?.$1 ?? 'Notification';

  IconData _icon(String type) =>
      _typeInfo[type.toLowerCase()]?.$2 ?? Icons.notifications;

  String _date(DateTime? value) {
    if (value == null) return '';
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((item) => !item.isRead).length;
    final visible = _filter == 'Unread'
        ? _items.where((item) => !item.isRead).toList()
        : _items;
    return Scaffold(
      backgroundColor: _background,
      body: Column(
        children: [
          _header(unread),
          if (!_loading && _items.isNotEmpty) _filterBar(unread),
          Expanded(
            child: _loading
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: _primary),
                        SizedBox(height: 8),
                        Text('Loading notifications…', style: _stateStyle),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    color: _primary,
                    onRefresh: () => _load(pullRefresh: true),
                    child: visible.isEmpty
                        ? _emptyView()
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                            itemCount: visible.length,
                            itemBuilder: (_, index) =>
                                _centered(_notificationCard(visible[index])),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _centered(Widget child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: child,
        ),
      );

  Widget _header(int unread) {
    final canMark = unread > 0 && !_markingAll;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: SafeArea(
        bottom: false,
        child: _centered(Row(
          children: [
            Semantics(
              button: true,
              label: 'Go back',
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.maybePop(context),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _surfaceAlt,
                    shape: BoxShape.circle,
                    border: Border.all(color: _line),
                  ),
                  child: const Icon(Icons.arrow_back, size: 21, color: _text),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Flexible(
                        child: Text('Notifications',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                                color: _text)),
                      ),
                      if (unread > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          constraints: const BoxConstraints(minWidth: 22),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text('$unread',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  const Text('Updates for your House of Tutor account',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: _muted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            InkWell(
              onTap: canMark ? _markAllRead : null,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(_markingAll ? 'Saving…' : 'Mark all read',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: canMark
                            ? _primary
                            : _muted.withValues(alpha: 0.65))),
              ),
            ),
          ],
        )),
      ),
    );
  }

  Widget _filterBar(int unread) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: _line)),
        ),
        child: _centered(Row(
          children: [
            _filterPill('All', 'All (${_items.length})'),
            const SizedBox(width: 8),
            _filterPill('Unread', 'Unread ($unread)'),
          ],
        )),
      );

  Widget _filterPill(String key, String label) {
    final active = _filter == key;
    return Semantics(
      button: true,
      selected: active,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() => _filter = key),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: active ? _tealSoft : _surfaceAlt,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? _tealBorder : _line),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  color: active ? _tealDark : _secondary)),
        ),
      ),
    );
  }

  /// Nothing to list: the error with a retry, or why the list is empty.
  Widget _emptyView() {
    final failed = _error != null && _items.isEmpty;
    final unreadTab = _filter == 'Unread' && !failed;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 460),
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _line),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: _tealSoft,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: _tealBorder),
                    ),
                    child: Icon(
                        failed
                            ? Icons.cloud_off_outlined
                            : unreadTab
                                ? Icons.done_all
                                : Icons.notifications_none,
                        size: 32,
                        color: _primary),
                  ),
                  const SizedBox(height: 14),
                  Text(
                      failed
                          ? 'Could not load notifications'
                          : unreadTab
                              ? 'No unread notifications'
                              : 'You’re all caught up',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: _text,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(
                      failed
                          ? _error!
                          : unreadTab
                              ? 'Switch to All to review your earlier updates.'
                              : 'New requests, class updates, and payments will appear here.',
                      textAlign: TextAlign.center,
                      style: _stateStyle),
                  if (failed)
                    TextButton.icon(
                      onPressed: () => _load(),
                      style: TextButton.styleFrom(foregroundColor: _primary),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try again'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _notificationCard(InAppNotification item) {
    final unread = !item.isRead;
    final busy = _busyId == item.notificationId;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: unread ? const Color(0xFFFCFFFE) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0A0F2925), blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: unread ? _tealBorder : _line),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 4,
            child: ColoredBox(color: unread ? _primary : _line),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: busy ? null : () => _openItem(item),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(17, 14, 14, 14),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: unread ? _tealSoft : _surfaceAlt,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: unread ? _tealBorder : _line),
                      ),
                      child: Icon(_icon(item.notificationType),
                          size: 21, color: unread ? _tealDark : _secondary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: _cardText(item, unread)),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 24,
                      child: Center(
                        child: busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: _primary),
                              )
                            : const Icon(Icons.chevron_right,
                                size: 20, color: _muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardText(InAppNotification item, bool unread) {
    final date = _date(item.createdAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: _text,
                      height: 1.35,
                      fontWeight: unread ? FontWeight.w800 : FontWeight.w700,
                      fontSize: 14.5)),
            ),
            if (unread)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(left: 6, top: 6),
                decoration: const BoxDecoration(
                    color: _primary, shape: BoxShape.circle),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(item.message,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: _secondary, fontSize: 12.5, height: 1.45)),
        const SizedBox(height: 10),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: unread ? _tealSoft : _surfaceAlt,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: unread ? _tealBorder : _line),
              ),
              child: Text(_category(item.notificationType),
                  style: TextStyle(
                      color: unread ? _tealDark : _secondary,
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(date,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(color: _muted, fontSize: 10.5)),
            ),
          ],
        ),
      ],
    );
  }
}































































// import 'package:flutter/material.dart';
// import 'package:house_of_tutor/TutorAssessmentDetail.dart';
// import 'package:house_of_tutor/StudentAssessments.dart';
// import 'package:house_of_tutor/AcademicDashboard.dart';
// import 'package:house_of_tutor/MakeupClassDetail.dart';
// import 'package:house_of_tutor/ParentChildFee.dart';
// import 'package:house_of_tutor/StudentAllClasses.dart';
// import 'package:house_of_tutor/StudentMyFee.dart';
// import 'package:house_of_tutor/TutorAllClasses.dart';
// import 'package:house_of_tutor/TutorEarningsDashboard.dart';
// import 'package:house_of_tutor/TutorPayment.dart';
// import 'package:house_of_tutor/TutorStudentRequest.dart';
// import 'package:house_of_tutor/services/attendance_service.dart';
// import 'package:house_of_tutor/services/auth_store.dart';
// import 'package:house_of_tutor/services/in_app_notification_service.dart';

// class NotificationScreen extends StatefulWidget {
//   const NotificationScreen({super.key});

//   @override
//   State<NotificationScreen> createState() => _NotificationScreenState();
// }

// class _NotificationScreenState extends State<NotificationScreen>
//     with WidgetsBindingObserver {
//   static const Color _primary = Color(0xFF1E8E7E);

//   List<InAppNotification> _items = [];
//   bool _loading = true;
//   bool _refreshing = false;
//   bool _markingAll = false;
//   int? _busyId;
//   String? _error;
//   String _role = '';

//   @override
//   void initState() {
//     super.initState();
//     WidgetsBinding.instance.addObserver(this);
//     _initialize();
//   }

//   Future<void> _initialize() async {
//     await AuthStore.instance.hydrate();
//     if (!mounted) return;
//     setState(() => _role = AuthStore.instance.role ?? '');
//     await _load();
//   }

//   @override
//   void didChangeAppLifecycleState(AppLifecycleState state) {
//     if (state == AppLifecycleState.resumed) _load(pullRefresh: true);
//   }

//   @override
//   void dispose() {
//     WidgetsBinding.instance.removeObserver(this);
//     super.dispose();
//   }

//   Future<void> _load({bool pullRefresh = false}) async {
//     if (!mounted) return;
//     setState(() {
//       if (pullRefresh) {
//         _refreshing = true;
//       } else {
//         _loading = true;
//       }
//       _error = null;
//     });
//     try {
//       final items = await InAppNotificationService.fetchMine();
//       if (!mounted) return;
//       setState(() {
//         _items = items;
//         _loading = false;
//         _refreshing = false;
//       });
//       await NotificationCountStore.refresh();
//     } catch (error) {
//       if (!mounted) return;
//       setState(() {
//         _loading = false;
//         _refreshing = false;
//         _error = error.toString().replaceFirst('Exception: ', '');
//       });
//     }
//   }

//   Future<void> _markAllRead() async {
//     if (_markingAll || !_items.any((item) => !item.isRead)) return;
//     setState(() => _markingAll = true);
//     try {
//       await InAppNotificationService.markAllRead();
//       final now = DateTime.now();
//       if (!mounted) return;
//       setState(() {
//         _items = _items.map((item) => item.copyWith(isRead: true, readAt: now)).toList();
//         _markingAll = false;
//       });
//       NotificationCountStore.clear();
//       _message('All notifications marked as read.');
//     } catch (error) {
//       if (!mounted) return;
//       setState(() => _markingAll = false);
//       _message(error.toString().replaceFirst('Exception: ', ''), error: true);
//     }
//   }

//   Future<void> _openItem(InAppNotification item) async {
//     if (_busyId != null) return;
//     setState(() => _busyId = item.notificationId);
//     try {
//       if (!item.isRead) {
//         await InAppNotificationService.markRead(item.notificationId);
//         if (!mounted) return;
//         setState(() {
//           _items = _items
//               .map((row) => row.notificationId == item.notificationId
//                   ? row.copyWith(isRead: true, readAt: DateTime.now())
//                   : row)
//               .toList();
//         });
//         await NotificationCountStore.refresh();
//       }

//       final Widget? destination = _destinationFor(item);
//       if (destination != null && mounted) {
//         await Navigator.of(context).push<void>(
//           MaterialPageRoute(builder: (_) => destination),
//         );
//         await NotificationCountStore.refresh();
//       }
//     } catch (error) {
//       if (mounted) {
//         _message(error.toString().replaceFirst('Exception: ', ''), error: true);
//       }
//     } finally {
//       if (mounted) setState(() => _busyId = null);
//     }
//   }

//   Widget? _destinationFor(InAppNotification item) {
//     final role = _role.toLowerCase();
//     final route = (item.actionRoute ?? '').toLowerCase();
//     final type = item.notificationType.toLowerCase();

//     if (route == 'tutorstudentrequest' && role == 'tutor') {
//       return const TutorStudentRequest();
//     }
//     if (route == 'studentallclasses' && role == 'student') {
//       return const StudentAllClasses();
//     }
//     if (route == 'tutorallclasses' && role == 'tutor') {
//       return const TutorAllClasses();
//     }
//     if (route == 'tutorearnings' && role == 'tutor') {
//       return const TutorEarningsDashboard();
//     }
//     if ((route == 'paymentScreen'.toLowerCase() || route == 'tutorpayment') &&
//         role == 'tutor') {
//       return const TutorPayment();
//     }
//     if (route == 'studentfee' && role == 'student') {
//       return const StudentMyFee();
//     }
//     if (route == 'parentchildfee' && role == 'parent') {
//       return const ParentChildFee();
//     }

//     // Assessments, results and progress reports.
//     final academicId = item.actionId;
//     if (academicId != null) {
//       if (route == 'studentassessment' && role == 'student') {
//         return StudentAssessmentDetail(assessmentId: academicId);
//       }
//       if (route == 'tutorassessment' && role == 'tutor') {
//         return TutorAssessmentDetail(assessmentId: academicId);
//       }
//       if (route == 'parentacademic' && role == 'parent') {
//         return AcademicDashboard(
//           path: '/api/academics/parent/children/$academicId',
//           title: 'Child Progress',
//         );
//       }
//     }

//     // Make-up class scheduled / cancelled.
//     final makeupClassId = item.actionId;
//     if (route == 'makeupdetail' && makeupClassId != null) {
//       for (final viewer in AttendanceRole.values) {
//         if (viewer.name == role) {
//           return MakeupClassDetail(makeupClassId: makeupClassId, role: viewer);
//         }
//       }
//     }

//     // Fallback routing for older notification rows without an ActionRoute.
//     if (type == 'newtutorrequest' && role == 'tutor') {
//       return const TutorStudentRequest();
//     }
//     if ((type == 'requestaccepted' || type == 'requestrejected' ||
//             type == 'classrescheduled') &&
//         role == 'student') {
//       return const StudentAllClasses();
//     }
//     if (type == 'classrescheduled' && role == 'tutor') {
//       return const TutorAllClasses();
//     }
//     if (type.startsWith('payment') && role == 'tutor') {
//       return const TutorPayment();
//     }
//     if (type.startsWith('payment') && role == 'student') {
//       return const StudentMyFee();
//     }
//     if (type.startsWith('payment') && role == 'parent') {
//       return const ParentChildFee();
//     }
//     return null;
//   }

//   void _message(String text, {bool error = false}) {
//     ScaffoldMessenger.of(context)
//       ..hideCurrentSnackBar()
//       ..showSnackBar(
//         SnackBar(
//           content: Text(text),
//           backgroundColor: error ? const Color(0xFFB91C1C) : _primary,
//           behavior: SnackBarBehavior.floating,
//         ),
//       );
//   }

//   String _category(String type) {
//     switch (type.toLowerCase()) {
//       case 'newtutorrequest':
//         return 'Tutor request';
//       case 'requestaccepted':
//       case 'requestrejected':
//         return 'Class request';
//       case 'upcomingclassreminder':
//       case 'classrescheduled':
//         return 'Class update';
//       case 'paymentrecorded':
//       case 'paymentconfirmed':
//       case 'paymentrejected':
//         return 'Payment';
//       case 'makeupscheduled':
//       case 'makeupcancelled':
//         return 'Make-up class';
//       case 'assessmentcreated':
//       case 'assignmentpublished':
//       case 'assignmentdeadline':
//       case 'assignmentsubmitted':
//       case 'assignmentreviewed':
//         return 'Assessment';
//       case 'resultpublished':
//       case 'assessmentfailed':
//       case 'markscorrected':
//         return 'Result';
//       case 'performancebelowthreshold':
//       case 'monthlyreportavailable':
//         return 'Progress';
//       default:
//         return 'Notification';
//     }
//   }

//   IconData _icon(String type) {
//     switch (type.toLowerCase()) {
//       case 'newtutorrequest':
//         return Icons.school_outlined;
//       case 'requestaccepted':
//       case 'paymentconfirmed':
//         return Icons.check_circle_outline_rounded;
//       case 'requestrejected':
//       case 'paymentrejected':
//         return Icons.highlight_off_rounded;
//       case 'classrescheduled':
//         return Icons.update_rounded;
//       case 'paymentrecorded':
//         return Icons.payments_outlined;
//       case 'upcomingclassreminder':
//         return Icons.event_outlined;
//       case 'makeupscheduled':
//         return Icons.event_repeat;
//       case 'makeupcancelled':
//         return Icons.event_busy_outlined;
//       case 'assessmentcreated':
//       case 'assignmentpublished':
//       case 'assignmentsubmitted':
//       case 'assignmentreviewed':
//         return Icons.assignment_outlined;
//       case 'assignmentdeadline':
//         return Icons.schedule;
//       case 'resultpublished':
//       case 'assessmentfailed':
//       case 'markscorrected':
//         return Icons.grading_outlined;
//       case 'performancebelowthreshold':
//       case 'monthlyreportavailable':
//         return Icons.insights;
//       default:
//         return Icons.notifications_none_rounded;
//     }
//   }

//   String _date(DateTime? value) {
//     if (value == null) return '';
//     final local = value.toLocal();
//     return '${local.day.toString().padLeft(2, '0')}/'
//         '${local.month.toString().padLeft(2, '0')}/${local.year} '
//         '${local.hour.toString().padLeft(2, '0')}:'
//         '${local.minute.toString().padLeft(2, '0')}';
//   }

//   @override
//   Widget build(BuildContext context) {
//     final hasUnread = _items.any((item) => !item.isRead);
//     return Scaffold(
//       backgroundColor: const Color(0xFFF7F9FC),
//       appBar: AppBar(
//         title: const Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Text('Notifications',
//                 style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
//             Text('Updates for your House of Tutor account',
//                 style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
//           ],
//         ),
//         backgroundColor: Colors.white,
//         foregroundColor: const Color(0xFF172033),
//         elevation: 0,
//         actions: [
//           TextButton(
//             onPressed: hasUnread && !_markingAll ? _markAllRead : null,
//             child: _markingAll
//                 ? const SizedBox(
//                     width: 17,
//                     height: 17,
//                     child: CircularProgressIndicator(strokeWidth: 2),
//                   )
//                 : const Text('Mark all read'),
//           ),
//         ],
//       ),
//       body: RefreshIndicator(
//         color: _primary,
//         onRefresh: () => _load(pullRefresh: true),
//         child: ListView(
//           physics: const AlwaysScrollableScrollPhysics(),
//           padding: const EdgeInsets.all(14),
//           children: [
//             if (_loading)
//               const Padding(
//                 padding: EdgeInsets.symmetric(vertical: 42),
//                 child: Center(child: CircularProgressIndicator(color: _primary)),
//               )
//             else if (_error != null && _items.isEmpty)
//               _stateCard(
//                 icon: Icons.cloud_off_outlined,
//                 title: 'Could not load notifications',
//                 message: _error!,
//                 action: TextButton.icon(
//                   onPressed: () => _load(),
//                   icon: const Icon(Icons.refresh),
//                   label: const Text('Try again'),
//                 ),
//               )
//             else if (_items.isEmpty)
//               _stateCard(
//                 icon: Icons.notifications_none_rounded,
//                 title: 'You’re all caught up',
//                 message: 'New requests, class updates and payments will appear here.',
//               )
//             else ..._items.map(_notificationCard),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _stateCard({
//     required IconData icon,
//     required String title,
//     required String message,
//     Widget? action,
//   }) => Container(
//         margin: const EdgeInsets.only(top: 42),
//         padding: const EdgeInsets.all(25),
//         decoration: BoxDecoration(
//           color: Colors.white,
//           borderRadius: BorderRadius.circular(16),
//           border: Border.all(color: const Color(0xFFE2E8F0)),
//         ),
//         child: Column(
//           children: [
//             Icon(icon, size: 46, color: const Color(0xFF94A3B8)),
//             const SizedBox(height: 13),
//             Text(title,
//                 textAlign: TextAlign.center,
//                 style: const TextStyle(
//                     color: Color(0xFF243044),
//                     fontSize: 17,
//                     fontWeight: FontWeight.w800)),
//             const SizedBox(height: 7),
//             Text(message,
//                 textAlign: TextAlign.center,
//                 style: const TextStyle(
//                     color: Color(0xFF64748B), fontSize: 12, height: 1.5)),
//             if (action != null) ...[const SizedBox(height: 10), action],
//           ],
//         ),
//       );

//   Widget _notificationCard(InAppNotification item) {
//     final unread = !item.isRead;
//     final busy = _busyId == item.notificationId;
//     final date = _date(item.createdAt);
//     return Material(
//       color: Colors.transparent,
//       child: InkWell(
//         borderRadius: BorderRadius.circular(15),
//         onTap: busy ? null : () => _openItem(item),
//         child: Container(
//           margin: const EdgeInsets.only(bottom: 10),
//           padding: const EdgeInsets.all(14),
//           decoration: BoxDecoration(
//             color: unread ? const Color(0xFFFCFFFE) : Colors.white,
//             borderRadius: BorderRadius.circular(15),
//             border: Border.all(
//                 color: unread ? const Color(0xFFBFE7DE) : const Color(0xFFE9EEF4)),
//             boxShadow: const [
//               BoxShadow(
//                   color: Color(0x080F172A), blurRadius: 6, offset: Offset(0, 2)),
//             ],
//           ),
//           child: Row(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               Container(
//                 width: 42,
//                 height: 42,
//                 decoration: BoxDecoration(
//                   color: unread
//                       ? const Color(0xFFE2F5F0)
//                       : const Color(0xFFF0F4F7),
//                   borderRadius: BorderRadius.circular(13),
//                 ),
//                 child: Icon(_icon(item.notificationType),
//                     size: 21, color: _primary),
//               ),
//               const SizedBox(width: 12),
//               Expanded(
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Row(
//                       children: [
//                         Expanded(
//                           child: Text(item.title,
//                               maxLines: 2,
//                               overflow: TextOverflow.ellipsis,
//                               style: const TextStyle(
//                                   color: Color(0xFF1F2937),
//                                   fontWeight: FontWeight.w700,
//                                   fontSize: 14)),
//                         ),
//                         if (unread)
//                           Container(
//                             width: 8,
//                             height: 8,
//                             margin: const EdgeInsets.only(left: 7),
//                             decoration: const BoxDecoration(
//                                 color: _primary, shape: BoxShape.circle),
//                           ),
//                       ],
//                     ),
//                     const SizedBox(height: 4),
//                     Text(item.message,
//                         style: const TextStyle(
//                             color: Color(0xFF526071), fontSize: 12, height: 1.5)),
//                     const SizedBox(height: 9),
//                     Row(
//                       children: [
//                         Text(_category(item.notificationType),
//                             style: const TextStyle(
//                                 color: _primary,
//                                 fontWeight: FontWeight.w700,
//                                 fontSize: 10)),
//                         const Spacer(),
//                         if (date.isNotEmpty)
//                           Flexible(
//                             child: Text(date,
//                                 maxLines: 1,
//                                 overflow: TextOverflow.ellipsis,
//                                 textAlign: TextAlign.right,
//                                 style: const TextStyle(
//                                     color: Color(0xFF8792A1), fontSize: 10)),
//                           ),
//                       ],
//                     ),
//                   ],
//                 ),
//               ),
//               const SizedBox(width: 4),
//               busy
//                   ? const Padding(
//                       padding: EdgeInsets.only(top: 10),
//                       child: SizedBox(
//                           width: 18,
//                           height: 18,
//                           child: CircularProgressIndicator(strokeWidth: 2)),
//                     )
//                   : const Padding(
//                       padding: EdgeInsets.only(top: 10),
//                       child: Icon(Icons.chevron_right_rounded,
//                           size: 20, color: Color(0xFF94A3B8)),
//                     ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }































































// // import 'package:flutter/material.dart';
// // import 'package:house_of_tutor/ParentChildFee.dart';
// // import 'package:house_of_tutor/StudentAllClasses.dart';
// // import 'package:house_of_tutor/StudentMyFee.dart';
// // import 'package:house_of_tutor/TutorAllClasses.dart';
// // import 'package:house_of_tutor/TutorPayment.dart';
// // import 'package:house_of_tutor/TutorStudentRequest.dart';
// // import 'package:house_of_tutor/services/auth_store.dart';
// // import 'package:house_of_tutor/services/in_app_notification_service.dart';

// // class NotificationScreen extends StatefulWidget {
// //   const NotificationScreen({super.key});

// //   @override
// //   State<NotificationScreen> createState() => _NotificationScreenState();
// // }

// // class _NotificationScreenState extends State<NotificationScreen>
// //     with WidgetsBindingObserver {
// //   static const Color _primary = Color(0xFF1E8E7E);

// //   List<InAppNotification> _items = [];
// //   bool _loading = true;
// //   bool _refreshing = false;
// //   bool _markingAll = false;
// //   int? _busyId;
// //   String? _error;
// //   String _role = '';

// //   @override
// //   void initState() {
// //     super.initState();
// //     WidgetsBinding.instance.addObserver(this);
// //     _initialize();
// //   }

// //   Future<void> _initialize() async {
// //     await AuthStore.instance.hydrate();
// //     if (!mounted) return;
// //     setState(() => _role = AuthStore.instance.role ?? '');
// //     await _load();
// //   }

// //   @override
// //   void didChangeAppLifecycleState(AppLifecycleState state) {
// //     if (state == AppLifecycleState.resumed) _load(pullRefresh: true);
// //   }

// //   @override
// //   void dispose() {
// //     WidgetsBinding.instance.removeObserver(this);
// //     super.dispose();
// //   }

// //   Future<void> _load({bool pullRefresh = false}) async {
// //     if (!mounted) return;
// //     setState(() {
// //       if (pullRefresh) {
// //         _refreshing = true;
// //       } else {
// //         _loading = true;
// //       }
// //       _error = null;
// //     });
// //     try {
// //       final items = await InAppNotificationService.fetchMine();
// //       if (!mounted) return;
// //       setState(() {
// //         _items = items;
// //         _loading = false;
// //         _refreshing = false;
// //       });
// //       await NotificationCountStore.refresh();
// //     } catch (error) {
// //       if (!mounted) return;
// //       setState(() {
// //         _loading = false;
// //         _refreshing = false;
// //         _error = error.toString().replaceFirst('Exception: ', '');
// //       });
// //     }
// //   }

// //   Future<void> _markAllRead() async {
// //     if (_markingAll || !_items.any((item) => !item.isRead)) return;
// //     setState(() => _markingAll = true);
// //     try {
// //       await InAppNotificationService.markAllRead();
// //       final now = DateTime.now();
// //       if (!mounted) return;
// //       setState(() {
// //         _items = _items.map((item) => item.copyWith(isRead: true, readAt: now)).toList();
// //         _markingAll = false;
// //       });
// //       NotificationCountStore.clear();
// //       _message('All notifications marked as read.');
// //     } catch (error) {
// //       if (!mounted) return;
// //       setState(() => _markingAll = false);
// //       _message(error.toString().replaceFirst('Exception: ', ''), error: true);
// //     }
// //   }

// //   Future<void> _openItem(InAppNotification item) async {
// //     if (_busyId != null) return;
// //     setState(() => _busyId = item.notificationId);
// //     try {
// //       if (!item.isRead) {
// //         await InAppNotificationService.markRead(item.notificationId);
// //         if (!mounted) return;
// //         setState(() {
// //           _items = _items
// //               .map((row) => row.notificationId == item.notificationId
// //                   ? row.copyWith(isRead: true, readAt: DateTime.now())
// //                   : row)
// //               .toList();
// //         });
// //         await NotificationCountStore.refresh();
// //       }

// //       final Widget? destination = _destinationFor(item);
// //       if (destination != null && mounted) {
// //         await Navigator.of(context).push<void>(
// //           MaterialPageRoute(builder: (_) => destination),
// //         );
// //         await NotificationCountStore.refresh();
// //       }
// //     } catch (error) {
// //       if (mounted) {
// //         _message(error.toString().replaceFirst('Exception: ', ''), error: true);
// //       }
// //     } finally {
// //       if (mounted) setState(() => _busyId = null);
// //     }
// //   }

// //   Widget? _destinationFor(InAppNotification item) {
// //     final role = _role.toLowerCase();
// //     final route = (item.actionRoute ?? '').toLowerCase();
// //     final type = item.notificationType.toLowerCase();

// //     if (route == 'tutorstudentrequest' && role == 'tutor') {
// //       return const TutorStudentRequest();
// //     }
// //     if (route == 'studentallclasses' && role == 'student') {
// //       return const StudentAllClasses();
// //     }
// //     if (route == 'tutorallclasses' && role == 'tutor') {
// //       return const TutorAllClasses();
// //     }
// //     if ((route == 'paymentScreen'.toLowerCase() || route == 'tutorpayment') &&
// //         role == 'tutor') {
// //       return const TutorPayment();
// //     }
// //     if (route == 'studentfee' && role == 'student') {
// //       return const StudentMyFee();
// //     }
// //     if (route == 'parentchildfee' && role == 'parent') {
// //       return const ParentChildFee();
// //     }

// //     // Fallback routing for older notification rows without an ActionRoute.
// //     if (type == 'newtutorrequest' && role == 'tutor') {
// //       return const TutorStudentRequest();
// //     }
// //     if ((type == 'requestaccepted' || type == 'requestrejected' ||
// //             type == 'classrescheduled') &&
// //         role == 'student') {
// //       return const StudentAllClasses();
// //     }
// //     if (type == 'classrescheduled' && role == 'tutor') {
// //       return const TutorAllClasses();
// //     }
// //     if (type.startsWith('payment') && role == 'tutor') {
// //       return const TutorPayment();
// //     }
// //     if (type.startsWith('payment') && role == 'student') {
// //       return const StudentMyFee();
// //     }
// //     if (type.startsWith('payment') && role == 'parent') {
// //       return const ParentChildFee();
// //     }
// //     return null;
// //   }

// //   void _message(String text, {bool error = false}) {
// //     ScaffoldMessenger.of(context)
// //       ..hideCurrentSnackBar()
// //       ..showSnackBar(
// //         SnackBar(
// //           content: Text(text),
// //           backgroundColor: error ? const Color(0xFFB91C1C) : _primary,
// //           behavior: SnackBarBehavior.floating,
// //         ),
// //       );
// //   }

// //   String _category(String type) {
// //     switch (type.toLowerCase()) {
// //       case 'newtutorrequest':
// //         return 'Tutor request';
// //       case 'requestaccepted':
// //       case 'requestrejected':
// //         return 'Class request';
// //       case 'upcomingclassreminder':
// //       case 'classrescheduled':
// //         return 'Class update';
// //       case 'paymentrecorded':
// //       case 'paymentconfirmed':
// //       case 'paymentrejected':
// //         return 'Payment';
// //       default:
// //         return 'Notification';
// //     }
// //   }

// //   IconData _icon(String type) {
// //     switch (type.toLowerCase()) {
// //       case 'newtutorrequest':
// //         return Icons.school_outlined;
// //       case 'requestaccepted':
// //       case 'paymentconfirmed':
// //         return Icons.check_circle_outline_rounded;
// //       case 'requestrejected':
// //       case 'paymentrejected':
// //         return Icons.highlight_off_rounded;
// //       case 'classrescheduled':
// //         return Icons.update_rounded;
// //       case 'paymentrecorded':
// //         return Icons.payments_outlined;
// //       case 'upcomingclassreminder':
// //         return Icons.event_outlined;
// //       default:
// //         return Icons.notifications_none_rounded;
// //     }
// //   }

// //   String _date(DateTime? value) {
// //     if (value == null) return '';
// //     final local = value.toLocal();
// //     return '${local.day.toString().padLeft(2, '0')}/'
// //         '${local.month.toString().padLeft(2, '0')}/${local.year} '
// //         '${local.hour.toString().padLeft(2, '0')}:'
// //         '${local.minute.toString().padLeft(2, '0')}';
// //   }

// //   @override
// //   Widget build(BuildContext context) {
// //     final hasUnread = _items.any((item) => !item.isRead);
// //     return Scaffold(
// //       backgroundColor: const Color(0xFFF7F9FC),
// //       appBar: AppBar(
// //         title: const Column(
// //           crossAxisAlignment: CrossAxisAlignment.start,
// //           children: [
// //             Text('Notifications',
// //                 style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
// //             Text('Updates for your House of Tutor account',
// //                 style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
// //           ],
// //         ),
// //         backgroundColor: Colors.white,
// //         foregroundColor: const Color(0xFF172033),
// //         elevation: 0,
// //         actions: [
// //           TextButton(
// //             onPressed: hasUnread && !_markingAll ? _markAllRead : null,
// //             child: _markingAll
// //                 ? const SizedBox(
// //                     width: 17,
// //                     height: 17,
// //                     child: CircularProgressIndicator(strokeWidth: 2),
// //                   )
// //                 : const Text('Mark all read'),
// //           ),
// //         ],
// //       ),
// //       body: RefreshIndicator(
// //         color: _primary,
// //         onRefresh: () => _load(pullRefresh: true),
// //         child: ListView(
// //           physics: const AlwaysScrollableScrollPhysics(),
// //           padding: const EdgeInsets.all(14),
// //           children: [
// //             if (_loading)
// //               const Padding(
// //                 padding: EdgeInsets.symmetric(vertical: 42),
// //                 child: Center(child: CircularProgressIndicator(color: _primary)),
// //               )
// //             else if (_error != null && _items.isEmpty)
// //               _stateCard(
// //                 icon: Icons.cloud_off_outlined,
// //                 title: 'Could not load notifications',
// //                 message: _error!,
// //                 action: TextButton.icon(
// //                   onPressed: () => _load(),
// //                   icon: const Icon(Icons.refresh),
// //                   label: const Text('Try again'),
// //                 ),
// //               )
// //             else if (_items.isEmpty)
// //               _stateCard(
// //                 icon: Icons.notifications_none_rounded,
// //                 title: 'You’re all caught up',
// //                 message: 'New requests, class updates and payments will appear here.',
// //               )
// //             else ..._items.map(_notificationCard),
// //           ],
// //         ),
// //       ),
// //     );
// //   }

// //   Widget _stateCard({
// //     required IconData icon,
// //     required String title,
// //     required String message,
// //     Widget? action,
// //   }) => Container(
// //         margin: const EdgeInsets.only(top: 42),
// //         padding: const EdgeInsets.all(25),
// //         decoration: BoxDecoration(
// //           color: Colors.white,
// //           borderRadius: BorderRadius.circular(16),
// //           border: Border.all(color: const Color(0xFFE2E8F0)),
// //         ),
// //         child: Column(
// //           children: [
// //             Icon(icon, size: 46, color: const Color(0xFF94A3B8)),
// //             const SizedBox(height: 13),
// //             Text(title,
// //                 textAlign: TextAlign.center,
// //                 style: const TextStyle(
// //                     color: Color(0xFF243044),
// //                     fontSize: 17,
// //                     fontWeight: FontWeight.w800)),
// //             const SizedBox(height: 7),
// //             Text(message,
// //                 textAlign: TextAlign.center,
// //                 style: const TextStyle(
// //                     color: Color(0xFF64748B), fontSize: 12, height: 1.5)),
// //             if (action != null) ...[const SizedBox(height: 10), action],
// //           ],
// //         ),
// //       );

// //   Widget _notificationCard(InAppNotification item) {
// //     final unread = !item.isRead;
// //     final busy = _busyId == item.notificationId;
// //     final date = _date(item.createdAt);
// //     return Material(
// //       color: Colors.transparent,
// //       child: InkWell(
// //         borderRadius: BorderRadius.circular(15),
// //         onTap: busy ? null : () => _openItem(item),
// //         child: Container(
// //           margin: const EdgeInsets.only(bottom: 10),
// //           padding: const EdgeInsets.all(14),
// //           decoration: BoxDecoration(
// //             color: unread ? const Color(0xFFFCFFFE) : Colors.white,
// //             borderRadius: BorderRadius.circular(15),
// //             border: Border.all(
// //                 color: unread ? const Color(0xFFBFE7DE) : const Color(0xFFE9EEF4)),
// //             boxShadow: const [
// //               BoxShadow(
// //                   color: Color(0x080F172A), blurRadius: 6, offset: Offset(0, 2)),
// //             ],
// //           ),
// //           child: Row(
// //             crossAxisAlignment: CrossAxisAlignment.start,
// //             children: [
// //               Container(
// //                 width: 42,
// //                 height: 42,
// //                 decoration: BoxDecoration(
// //                   color: unread
// //                       ? const Color(0xFFE2F5F0)
// //                       : const Color(0xFFF0F4F7),
// //                   borderRadius: BorderRadius.circular(13),
// //                 ),
// //                 child: Icon(_icon(item.notificationType),
// //                     size: 21, color: _primary),
// //               ),
// //               const SizedBox(width: 12),
// //               Expanded(
// //                 child: Column(
// //                   crossAxisAlignment: CrossAxisAlignment.start,
// //                   children: [
// //                     Row(
// //                       children: [
// //                         Expanded(
// //                           child: Text(item.title,
// //                               maxLines: 2,
// //                               overflow: TextOverflow.ellipsis,
// //                               style: const TextStyle(
// //                                   color: Color(0xFF1F2937),
// //                                   fontWeight: FontWeight.w700,
// //                                   fontSize: 14)),
// //                         ),
// //                         if (unread)
// //                           Container(
// //                             width: 8,
// //                             height: 8,
// //                             margin: const EdgeInsets.only(left: 7),
// //                             decoration: const BoxDecoration(
// //                                 color: _primary, shape: BoxShape.circle),
// //                           ),
// //                       ],
// //                     ),
// //                     const SizedBox(height: 4),
// //                     Text(item.message,
// //                         style: const TextStyle(
// //                             color: Color(0xFF526071), fontSize: 12, height: 1.5)),
// //                     const SizedBox(height: 9),
// //                     Row(
// //                       children: [
// //                         Text(_category(item.notificationType),
// //                             style: const TextStyle(
// //                                 color: _primary,
// //                                 fontWeight: FontWeight.w700,
// //                                 fontSize: 10)),
// //                         const Spacer(),
// //                         if (date.isNotEmpty)
// //                           Flexible(
// //                             child: Text(date,
// //                                 maxLines: 1,
// //                                 overflow: TextOverflow.ellipsis,
// //                                 textAlign: TextAlign.right,
// //                                 style: const TextStyle(
// //                                     color: Color(0xFF8792A1), fontSize: 10)),
// //                           ),
// //                       ],
// //                     ),
// //                   ],
// //                 ),
// //               ),
// //               const SizedBox(width: 4),
// //               busy
// //                   ? const Padding(
// //                       padding: EdgeInsets.only(top: 10),
// //                       child: SizedBox(
// //                           width: 18,
// //                           height: 18,
// //                           child: CircularProgressIndicator(strokeWidth: 2)),
// //                     )
// //                   : const Padding(
// //                       padding: EdgeInsets.only(top: 10),
// //                       child: Icon(Icons.chevron_right_rounded,
// //                           size: 20, color: Color(0xFF94A3B8)),
// //                     ),
// //             ],
// //           ),
// //         ),
// //       ),
// //     );
// //   }
// // }

































// // import 'package:flutter/material.dart';
// // import 'package:house_of_tutor/MakeupClassDetail.dart';
// // import 'package:house_of_tutor/ParentChildFee.dart';
// // import 'package:house_of_tutor/StudentAllClasses.dart';
// // import 'package:house_of_tutor/StudentMyFee.dart';
// // import 'package:house_of_tutor/TutorAllClasses.dart';
// // import 'package:house_of_tutor/TutorEarningsDashboard.dart';
// // import 'package:house_of_tutor/TutorPayment.dart';
// // import 'package:house_of_tutor/TutorStudentRequest.dart';
// // import 'package:house_of_tutor/services/attendance_service.dart';
// // import 'package:house_of_tutor/services/auth_store.dart';
// // import 'package:house_of_tutor/services/in_app_notification_service.dart';

// // class NotificationScreen extends StatefulWidget {
// //   const NotificationScreen({super.key});

// //   @override
// //   State<NotificationScreen> createState() => _NotificationScreenState();
// // }

// // class _NotificationScreenState extends State<NotificationScreen>
// //     with WidgetsBindingObserver {
// //   static const Color _primary = Color(0xFF1E8E7E);

// //   List<InAppNotification> _items = [];
// //   bool _loading = true;
// //   bool _refreshing = false;
// //   bool _markingAll = false;
// //   int? _busyId;
// //   String? _error;
// //   String _role = '';

// //   @override
// //   void initState() {
// //     super.initState();
// //     WidgetsBinding.instance.addObserver(this);
// //     _initialize();
// //   }

// //   Future<void> _initialize() async {
// //     await AuthStore.instance.hydrate();
// //     if (!mounted) return;
// //     setState(() => _role = AuthStore.instance.role ?? '');
// //     await _load();
// //   }

// //   @override
// //   void didChangeAppLifecycleState(AppLifecycleState state) {
// //     if (state == AppLifecycleState.resumed) _load(pullRefresh: true);
// //   }

// //   @override
// //   void dispose() {
// //     WidgetsBinding.instance.removeObserver(this);
// //     super.dispose();
// //   }

// //   Future<void> _load({bool pullRefresh = false}) async {
// //     if (!mounted) return;
// //     setState(() {
// //       if (pullRefresh) {
// //         _refreshing = true;
// //       } else {
// //         _loading = true;
// //       }
// //       _error = null;
// //     });
// //     try {
// //       final items = await InAppNotificationService.fetchMine();
// //       if (!mounted) return;
// //       setState(() {
// //         _items = items;
// //         _loading = false;
// //         _refreshing = false;
// //       });
// //       await NotificationCountStore.refresh();
// //     } catch (error) {
// //       if (!mounted) return;
// //       setState(() {
// //         _loading = false;
// //         _refreshing = false;
// //         _error = error.toString().replaceFirst('Exception: ', '');
// //       });
// //     }
// //   }

// //   Future<void> _markAllRead() async {
// //     if (_markingAll || !_items.any((item) => !item.isRead)) return;
// //     setState(() => _markingAll = true);
// //     try {
// //       await InAppNotificationService.markAllRead();
// //       final now = DateTime.now();
// //       if (!mounted) return;
// //       setState(() {
// //         _items = _items.map((item) => item.copyWith(isRead: true, readAt: now)).toList();
// //         _markingAll = false;
// //       });
// //       NotificationCountStore.clear();
// //       _message('All notifications marked as read.');
// //     } catch (error) {
// //       if (!mounted) return;
// //       setState(() => _markingAll = false);
// //       _message(error.toString().replaceFirst('Exception: ', ''), error: true);
// //     }
// //   }

// //   Future<void> _openItem(InAppNotification item) async {
// //     if (_busyId != null) return;
// //     setState(() => _busyId = item.notificationId);
// //     try {
// //       if (!item.isRead) {
// //         await InAppNotificationService.markRead(item.notificationId);
// //         if (!mounted) return;
// //         setState(() {
// //           _items = _items
// //               .map((row) => row.notificationId == item.notificationId
// //                   ? row.copyWith(isRead: true, readAt: DateTime.now())
// //                   : row)
// //               .toList();
// //         });
// //         await NotificationCountStore.refresh();
// //       }

// //       final Widget? destination = _destinationFor(item);
// //       if (destination != null && mounted) {
// //         await Navigator.of(context).push<void>(
// //           MaterialPageRoute(builder: (_) => destination),
// //         );
// //         await NotificationCountStore.refresh();
// //       }
// //     } catch (error) {
// //       if (mounted) {
// //         _message(error.toString().replaceFirst('Exception: ', ''), error: true);
// //       }
// //     } finally {
// //       if (mounted) setState(() => _busyId = null);
// //     }
// //   }

// //   Widget? _destinationFor(InAppNotification item) {
// //     final role = _role.toLowerCase();
// //     final route = (item.actionRoute ?? '').toLowerCase();
// //     final type = item.notificationType.toLowerCase();

// //     if (route == 'tutorstudentrequest' && role == 'tutor') {
// //       return const TutorStudentRequest();
// //     }
// //     if (route == 'studentallclasses' && role == 'student') {
// //       return const StudentAllClasses();
// //     }
// //     if (route == 'tutorallclasses' && role == 'tutor') {
// //       return const TutorAllClasses();
// //     }
// //     if (route == 'tutorearnings' && role == 'tutor') {
// //       return const TutorEarningsDashboard();
// //     }
// //     if ((route == 'paymentScreen'.toLowerCase() || route == 'tutorpayment') &&
// //         role == 'tutor') {
// //       return const TutorPayment();
// //     }
// //     if (route == 'studentfee' && role == 'student') {
// //       return const StudentMyFee();
// //     }
// //     if (route == 'parentchildfee' && role == 'parent') {
// //       return const ParentChildFee();
// //     }

// //     // Make-up class scheduled / cancelled.
// //     final makeupClassId = item.actionId;
// //     if (route == 'makeupdetail' && makeupClassId != null) {
// //       for (final viewer in AttendanceRole.values) {
// //         if (viewer.name == role) {
// //           return MakeupClassDetail(makeupClassId: makeupClassId, role: viewer);
// //         }
// //       }
// //     }

// //     // Fallback routing for older notification rows without an ActionRoute.
// //     if (type == 'newtutorrequest' && role == 'tutor') {
// //       return const TutorStudentRequest();
// //     }
// //     if ((type == 'requestaccepted' || type == 'requestrejected' ||
// //             type == 'classrescheduled') &&
// //         role == 'student') {
// //       return const StudentAllClasses();
// //     }
// //     if (type == 'classrescheduled' && role == 'tutor') {
// //       return const TutorAllClasses();
// //     }
// //     if (type.startsWith('payment') && role == 'tutor') {
// //       return const TutorPayment();
// //     }
// //     if (type.startsWith('payment') && role == 'student') {
// //       return const StudentMyFee();
// //     }
// //     if (type.startsWith('payment') && role == 'parent') {
// //       return const ParentChildFee();
// //     }
// //     return null;
// //   }

// //   void _message(String text, {bool error = false}) {
// //     ScaffoldMessenger.of(context)
// //       ..hideCurrentSnackBar()
// //       ..showSnackBar(
// //         SnackBar(
// //           content: Text(text),
// //           backgroundColor: error ? const Color(0xFFB91C1C) : _primary,
// //           behavior: SnackBarBehavior.floating,
// //         ),
// //       );
// //   }

// //   String _category(String type) {
// //     switch (type.toLowerCase()) {
// //       case 'newtutorrequest':
// //         return 'Tutor request';
// //       case 'requestaccepted':
// //       case 'requestrejected':
// //         return 'Class request';
// //       case 'upcomingclassreminder':
// //       case 'classrescheduled':
// //         return 'Class update';
// //       case 'paymentrecorded':
// //       case 'paymentconfirmed':
// //       case 'paymentrejected':
// //         return 'Payment';
// //       case 'makeupscheduled':
// //       case 'makeupcancelled':
// //         return 'Make-up class';
// //       default:
// //         return 'Notification';
// //     }
// //   }

// //   IconData _icon(String type) {
// //     switch (type.toLowerCase()) {
// //       case 'newtutorrequest':
// //         return Icons.school_outlined;
// //       case 'requestaccepted':
// //       case 'paymentconfirmed':
// //         return Icons.check_circle_outline_rounded;
// //       case 'requestrejected':
// //       case 'paymentrejected':
// //         return Icons.highlight_off_rounded;
// //       case 'classrescheduled':
// //         return Icons.update_rounded;
// //       case 'paymentrecorded':
// //         return Icons.payments_outlined;
// //       case 'upcomingclassreminder':
// //         return Icons.event_outlined;
// //       case 'makeupscheduled':
// //         return Icons.event_repeat;
// //       case 'makeupcancelled':
// //         return Icons.event_busy_outlined;
// //       default:
// //         return Icons.notifications_none_rounded;
// //     }
// //   }

// //   String _date(DateTime? value) {
// //     if (value == null) return '';
// //     final local = value.toLocal();
// //     return '${local.day.toString().padLeft(2, '0')}/'
// //         '${local.month.toString().padLeft(2, '0')}/${local.year} '
// //         '${local.hour.toString().padLeft(2, '0')}:'
// //         '${local.minute.toString().padLeft(2, '0')}';
// //   }

// //   @override
// //   Widget build(BuildContext context) {
// //     final hasUnread = _items.any((item) => !item.isRead);
// //     return Scaffold(
// //       backgroundColor: const Color(0xFFF7F9FC),
// //       appBar: AppBar(
// //         title: const Column(
// //           crossAxisAlignment: CrossAxisAlignment.start,
// //           children: [
// //             Text('Notifications',
// //                 style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
// //             Text('Updates for your House of Tutor account',
// //                 style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
// //           ],
// //         ),
// //         backgroundColor: Colors.white,
// //         foregroundColor: const Color(0xFF172033),
// //         elevation: 0,
// //         actions: [
// //           TextButton(
// //             onPressed: hasUnread && !_markingAll ? _markAllRead : null,
// //             child: _markingAll
// //                 ? const SizedBox(
// //                     width: 17,
// //                     height: 17,
// //                     child: CircularProgressIndicator(strokeWidth: 2),
// //                   )
// //                 : const Text('Mark all read'),
// //           ),
// //         ],
// //       ),
// //       body: RefreshIndicator(
// //         color: _primary,
// //         onRefresh: () => _load(pullRefresh: true),
// //         child: ListView(
// //           physics: const AlwaysScrollableScrollPhysics(),
// //           padding: const EdgeInsets.all(14),
// //           children: [
// //             if (_loading)
// //               const Padding(
// //                 padding: EdgeInsets.symmetric(vertical: 42),
// //                 child: Center(child: CircularProgressIndicator(color: _primary)),
// //               )
// //             else if (_error != null && _items.isEmpty)
// //               _stateCard(
// //                 icon: Icons.cloud_off_outlined,
// //                 title: 'Could not load notifications',
// //                 message: _error!,
// //                 action: TextButton.icon(
// //                   onPressed: () => _load(),
// //                   icon: const Icon(Icons.refresh),
// //                   label: const Text('Try again'),
// //                 ),
// //               )
// //             else if (_items.isEmpty)
// //               _stateCard(
// //                 icon: Icons.notifications_none_rounded,
// //                 title: 'You’re all caught up',
// //                 message: 'New requests, class updates and payments will appear here.',
// //               )
// //             else ..._items.map(_notificationCard),
// //           ],
// //         ),
// //       ),
// //     );
// //   }

// //   Widget _stateCard({
// //     required IconData icon,
// //     required String title,
// //     required String message,
// //     Widget? action,
// //   }) => Container(
// //         margin: const EdgeInsets.only(top: 42),
// //         padding: const EdgeInsets.all(25),
// //         decoration: BoxDecoration(
// //           color: Colors.white,
// //           borderRadius: BorderRadius.circular(16),
// //           border: Border.all(color: const Color(0xFFE2E8F0)),
// //         ),
// //         child: Column(
// //           children: [
// //             Icon(icon, size: 46, color: const Color(0xFF94A3B8)),
// //             const SizedBox(height: 13),
// //             Text(title,
// //                 textAlign: TextAlign.center,
// //                 style: const TextStyle(
// //                     color: Color(0xFF243044),
// //                     fontSize: 17,
// //                     fontWeight: FontWeight.w800)),
// //             const SizedBox(height: 7),
// //             Text(message,
// //                 textAlign: TextAlign.center,
// //                 style: const TextStyle(
// //                     color: Color(0xFF64748B), fontSize: 12, height: 1.5)),
// //             if (action != null) ...[const SizedBox(height: 10), action],
// //           ],
// //         ),
// //       );

// //   Widget _notificationCard(InAppNotification item) {
// //     final unread = !item.isRead;
// //     final busy = _busyId == item.notificationId;
// //     final date = _date(item.createdAt);
// //     return Material(
// //       color: Colors.transparent,
// //       child: InkWell(
// //         borderRadius: BorderRadius.circular(15),
// //         onTap: busy ? null : () => _openItem(item),
// //         child: Container(
// //           margin: const EdgeInsets.only(bottom: 10),
// //           padding: const EdgeInsets.all(14),
// //           decoration: BoxDecoration(
// //             color: unread ? const Color(0xFFFCFFFE) : Colors.white,
// //             borderRadius: BorderRadius.circular(15),
// //             border: Border.all(
// //                 color: unread ? const Color(0xFFBFE7DE) : const Color(0xFFE9EEF4)),
// //             boxShadow: const [
// //               BoxShadow(
// //                   color: Color(0x080F172A), blurRadius: 6, offset: Offset(0, 2)),
// //             ],
// //           ),
// //           child: Row(
// //             crossAxisAlignment: CrossAxisAlignment.start,
// //             children: [
// //               Container(
// //                 width: 42,
// //                 height: 42,
// //                 decoration: BoxDecoration(
// //                   color: unread
// //                       ? const Color(0xFFE2F5F0)
// //                       : const Color(0xFFF0F4F7),
// //                   borderRadius: BorderRadius.circular(13),
// //                 ),
// //                 child: Icon(_icon(item.notificationType),
// //                     size: 21, color: _primary),
// //               ),
// //               const SizedBox(width: 12),
// //               Expanded(
// //                 child: Column(
// //                   crossAxisAlignment: CrossAxisAlignment.start,
// //                   children: [
// //                     Row(
// //                       children: [
// //                         Expanded(
// //                           child: Text(item.title,
// //                               maxLines: 2,
// //                               overflow: TextOverflow.ellipsis,
// //                               style: const TextStyle(
// //                                   color: Color(0xFF1F2937),
// //                                   fontWeight: FontWeight.w700,
// //                                   fontSize: 14)),
// //                         ),
// //                         if (unread)
// //                           Container(
// //                             width: 8,
// //                             height: 8,
// //                             margin: const EdgeInsets.only(left: 7),
// //                             decoration: const BoxDecoration(
// //                                 color: _primary, shape: BoxShape.circle),
// //                           ),
// //                       ],
// //                     ),
// //                     const SizedBox(height: 4),
// //                     Text(item.message,
// //                         style: const TextStyle(
// //                             color: Color(0xFF526071), fontSize: 12, height: 1.5)),
// //                     const SizedBox(height: 9),
// //                     Row(
// //                       children: [
// //                         Text(_category(item.notificationType),
// //                             style: const TextStyle(
// //                                 color: _primary,
// //                                 fontWeight: FontWeight.w700,
// //                                 fontSize: 10)),
// //                         const Spacer(),
// //                         if (date.isNotEmpty)
// //                           Flexible(
// //                             child: Text(date,
// //                                 maxLines: 1,
// //                                 overflow: TextOverflow.ellipsis,
// //                                 textAlign: TextAlign.right,
// //                                 style: const TextStyle(
// //                                     color: Color(0xFF8792A1), fontSize: 10)),
// //                           ),
// //                       ],
// //                     ),
// //                   ],
// //                 ),
// //               ),
// //               const SizedBox(width: 4),
// //               busy
// //                   ? const Padding(
// //                       padding: EdgeInsets.only(top: 10),
// //                       child: SizedBox(
// //                           width: 18,
// //                           height: 18,
// //                           child: CircularProgressIndicator(strokeWidth: 2)),
// //                     )
// //                   : const Padding(
// //                       padding: EdgeInsets.only(top: 10),
// //                       child: Icon(Icons.chevron_right_rounded,
// //                           size: 20, color: Color(0xFF94A3B8)),
// //                     ),
// //             ],
// //           ),
// //         ),
// //       ),
// //     );
// //   }
// // }































































// // // import 'package:flutter/material.dart';
// // // import 'package:house_of_tutor/ParentChildFee.dart';
// // // import 'package:house_of_tutor/StudentAllClasses.dart';
// // // import 'package:house_of_tutor/StudentMyFee.dart';
// // // import 'package:house_of_tutor/TutorAllClasses.dart';
// // // import 'package:house_of_tutor/TutorPayment.dart';
// // // import 'package:house_of_tutor/TutorStudentRequest.dart';
// // // import 'package:house_of_tutor/services/auth_store.dart';
// // // import 'package:house_of_tutor/services/in_app_notification_service.dart';

// // // class NotificationScreen extends StatefulWidget {
// // //   const NotificationScreen({super.key});

// // //   @override
// // //   State<NotificationScreen> createState() => _NotificationScreenState();
// // // }

// // // class _NotificationScreenState extends State<NotificationScreen>
// // //     with WidgetsBindingObserver {
// // //   static const Color _primary = Color(0xFF1E8E7E);

// // //   List<InAppNotification> _items = [];
// // //   bool _loading = true;
// // //   bool _refreshing = false;
// // //   bool _markingAll = false;
// // //   int? _busyId;
// // //   String? _error;
// // //   String _role = '';

// // //   @override
// // //   void initState() {
// // //     super.initState();
// // //     WidgetsBinding.instance.addObserver(this);
// // //     _initialize();
// // //   }

// // //   Future<void> _initialize() async {
// // //     await AuthStore.instance.hydrate();
// // //     if (!mounted) return;
// // //     setState(() => _role = AuthStore.instance.role ?? '');
// // //     await _load();
// // //   }

// // //   @override
// // //   void didChangeAppLifecycleState(AppLifecycleState state) {
// // //     if (state == AppLifecycleState.resumed) _load(pullRefresh: true);
// // //   }

// // //   @override
// // //   void dispose() {
// // //     WidgetsBinding.instance.removeObserver(this);
// // //     super.dispose();
// // //   }

// // //   Future<void> _load({bool pullRefresh = false}) async {
// // //     if (!mounted) return;
// // //     setState(() {
// // //       if (pullRefresh) {
// // //         _refreshing = true;
// // //       } else {
// // //         _loading = true;
// // //       }
// // //       _error = null;
// // //     });
// // //     try {
// // //       final items = await InAppNotificationService.fetchMine();
// // //       if (!mounted) return;
// // //       setState(() {
// // //         _items = items;
// // //         _loading = false;
// // //         _refreshing = false;
// // //       });
// // //       await NotificationCountStore.refresh();
// // //     } catch (error) {
// // //       if (!mounted) return;
// // //       setState(() {
// // //         _loading = false;
// // //         _refreshing = false;
// // //         _error = error.toString().replaceFirst('Exception: ', '');
// // //       });
// // //     }
// // //   }

// // //   Future<void> _markAllRead() async {
// // //     if (_markingAll || !_items.any((item) => !item.isRead)) return;
// // //     setState(() => _markingAll = true);
// // //     try {
// // //       await InAppNotificationService.markAllRead();
// // //       final now = DateTime.now();
// // //       if (!mounted) return;
// // //       setState(() {
// // //         _items = _items.map((item) => item.copyWith(isRead: true, readAt: now)).toList();
// // //         _markingAll = false;
// // //       });
// // //       NotificationCountStore.clear();
// // //       _message('All notifications marked as read.');
// // //     } catch (error) {
// // //       if (!mounted) return;
// // //       setState(() => _markingAll = false);
// // //       _message(error.toString().replaceFirst('Exception: ', ''), error: true);
// // //     }
// // //   }

// // //   Future<void> _openItem(InAppNotification item) async {
// // //     if (_busyId != null) return;
// // //     setState(() => _busyId = item.notificationId);
// // //     try {
// // //       if (!item.isRead) {
// // //         await InAppNotificationService.markRead(item.notificationId);
// // //         if (!mounted) return;
// // //         setState(() {
// // //           _items = _items
// // //               .map((row) => row.notificationId == item.notificationId
// // //                   ? row.copyWith(isRead: true, readAt: DateTime.now())
// // //                   : row)
// // //               .toList();
// // //         });
// // //         await NotificationCountStore.refresh();
// // //       }

// // //       final Widget? destination = _destinationFor(item);
// // //       if (destination != null && mounted) {
// // //         await Navigator.of(context).push<void>(
// // //           MaterialPageRoute(builder: (_) => destination),
// // //         );
// // //         await NotificationCountStore.refresh();
// // //       }
// // //     } catch (error) {
// // //       if (mounted) {
// // //         _message(error.toString().replaceFirst('Exception: ', ''), error: true);
// // //       }
// // //     } finally {
// // //       if (mounted) setState(() => _busyId = null);
// // //     }
// // //   }

// // //   Widget? _destinationFor(InAppNotification item) {
// // //     final role = _role.toLowerCase();
// // //     final route = (item.actionRoute ?? '').toLowerCase();
// // //     final type = item.notificationType.toLowerCase();

// // //     if (route == 'tutorstudentrequest' && role == 'tutor') {
// // //       return const TutorStudentRequest();
// // //     }
// // //     if (route == 'studentallclasses' && role == 'student') {
// // //       return const StudentAllClasses();
// // //     }
// // //     if (route == 'tutorallclasses' && role == 'tutor') {
// // //       return const TutorAllClasses();
// // //     }
// // //     if ((route == 'paymentScreen'.toLowerCase() || route == 'tutorpayment') &&
// // //         role == 'tutor') {
// // //       return const TutorPayment();
// // //     }
// // //     if (route == 'studentfee' && role == 'student') {
// // //       return const StudentMyFee();
// // //     }
// // //     if (route == 'parentchildfee' && role == 'parent') {
// // //       return const ParentChildFee();
// // //     }

// // //     // Fallback routing for older notification rows without an ActionRoute.
// // //     if (type == 'newtutorrequest' && role == 'tutor') {
// // //       return const TutorStudentRequest();
// // //     }
// // //     if ((type == 'requestaccepted' || type == 'requestrejected' ||
// // //             type == 'classrescheduled') &&
// // //         role == 'student') {
// // //       return const StudentAllClasses();
// // //     }
// // //     if (type == 'classrescheduled' && role == 'tutor') {
// // //       return const TutorAllClasses();
// // //     }
// // //     if (type.startsWith('payment') && role == 'tutor') {
// // //       return const TutorPayment();
// // //     }
// // //     if (type.startsWith('payment') && role == 'student') {
// // //       return const StudentMyFee();
// // //     }
// // //     if (type.startsWith('payment') && role == 'parent') {
// // //       return const ParentChildFee();
// // //     }
// // //     return null;
// // //   }

// // //   void _message(String text, {bool error = false}) {
// // //     ScaffoldMessenger.of(context)
// // //       ..hideCurrentSnackBar()
// // //       ..showSnackBar(
// // //         SnackBar(
// // //           content: Text(text),
// // //           backgroundColor: error ? const Color(0xFFB91C1C) : _primary,
// // //           behavior: SnackBarBehavior.floating,
// // //         ),
// // //       );
// // //   }

// // //   String _category(String type) {
// // //     switch (type.toLowerCase()) {
// // //       case 'newtutorrequest':
// // //         return 'Tutor request';
// // //       case 'requestaccepted':
// // //       case 'requestrejected':
// // //         return 'Class request';
// // //       case 'upcomingclassreminder':
// // //       case 'classrescheduled':
// // //         return 'Class update';
// // //       case 'paymentrecorded':
// // //       case 'paymentconfirmed':
// // //       case 'paymentrejected':
// // //         return 'Payment';
// // //       default:
// // //         return 'Notification';
// // //     }
// // //   }

// // //   IconData _icon(String type) {
// // //     switch (type.toLowerCase()) {
// // //       case 'newtutorrequest':
// // //         return Icons.school_outlined;
// // //       case 'requestaccepted':
// // //       case 'paymentconfirmed':
// // //         return Icons.check_circle_outline_rounded;
// // //       case 'requestrejected':
// // //       case 'paymentrejected':
// // //         return Icons.highlight_off_rounded;
// // //       case 'classrescheduled':
// // //         return Icons.update_rounded;
// // //       case 'paymentrecorded':
// // //         return Icons.payments_outlined;
// // //       case 'upcomingclassreminder':
// // //         return Icons.event_outlined;
// // //       default:
// // //         return Icons.notifications_none_rounded;
// // //     }
// // //   }

// // //   String _date(DateTime? value) {
// // //     if (value == null) return '';
// // //     final local = value.toLocal();
// // //     return '${local.day.toString().padLeft(2, '0')}/'
// // //         '${local.month.toString().padLeft(2, '0')}/${local.year} '
// // //         '${local.hour.toString().padLeft(2, '0')}:'
// // //         '${local.minute.toString().padLeft(2, '0')}';
// // //   }

// // //   @override
// // //   Widget build(BuildContext context) {
// // //     final hasUnread = _items.any((item) => !item.isRead);
// // //     return Scaffold(
// // //       backgroundColor: const Color(0xFFF7F9FC),
// // //       appBar: AppBar(
// // //         title: const Column(
// // //           crossAxisAlignment: CrossAxisAlignment.start,
// // //           children: [
// // //             Text('Notifications',
// // //                 style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
// // //             Text('Updates for your House of Tutor account',
// // //                 style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
// // //           ],
// // //         ),
// // //         backgroundColor: Colors.white,
// // //         foregroundColor: const Color(0xFF172033),
// // //         elevation: 0,
// // //         actions: [
// // //           TextButton(
// // //             onPressed: hasUnread && !_markingAll ? _markAllRead : null,
// // //             child: _markingAll
// // //                 ? const SizedBox(
// // //                     width: 17,
// // //                     height: 17,
// // //                     child: CircularProgressIndicator(strokeWidth: 2),
// // //                   )
// // //                 : const Text('Mark all read'),
// // //           ),
// // //         ],
// // //       ),
// // //       body: RefreshIndicator(
// // //         color: _primary,
// // //         onRefresh: () => _load(pullRefresh: true),
// // //         child: ListView(
// // //           physics: const AlwaysScrollableScrollPhysics(),
// // //           padding: const EdgeInsets.all(14),
// // //           children: [
// // //             if (_loading)
// // //               const Padding(
// // //                 padding: EdgeInsets.symmetric(vertical: 42),
// // //                 child: Center(child: CircularProgressIndicator(color: _primary)),
// // //               )
// // //             else if (_error != null && _items.isEmpty)
// // //               _stateCard(
// // //                 icon: Icons.cloud_off_outlined,
// // //                 title: 'Could not load notifications',
// // //                 message: _error!,
// // //                 action: TextButton.icon(
// // //                   onPressed: () => _load(),
// // //                   icon: const Icon(Icons.refresh),
// // //                   label: const Text('Try again'),
// // //                 ),
// // //               )
// // //             else if (_items.isEmpty)
// // //               _stateCard(
// // //                 icon: Icons.notifications_none_rounded,
// // //                 title: 'You’re all caught up',
// // //                 message: 'New requests, class updates and payments will appear here.',
// // //               )
// // //             else ..._items.map(_notificationCard),
// // //           ],
// // //         ),
// // //       ),
// // //     );
// // //   }

// // //   Widget _stateCard({
// // //     required IconData icon,
// // //     required String title,
// // //     required String message,
// // //     Widget? action,
// // //   }) => Container(
// // //         margin: const EdgeInsets.only(top: 42),
// // //         padding: const EdgeInsets.all(25),
// // //         decoration: BoxDecoration(
// // //           color: Colors.white,
// // //           borderRadius: BorderRadius.circular(16),
// // //           border: Border.all(color: const Color(0xFFE2E8F0)),
// // //         ),
// // //         child: Column(
// // //           children: [
// // //             Icon(icon, size: 46, color: const Color(0xFF94A3B8)),
// // //             const SizedBox(height: 13),
// // //             Text(title,
// // //                 textAlign: TextAlign.center,
// // //                 style: const TextStyle(
// // //                     color: Color(0xFF243044),
// // //                     fontSize: 17,
// // //                     fontWeight: FontWeight.w800)),
// // //             const SizedBox(height: 7),
// // //             Text(message,
// // //                 textAlign: TextAlign.center,
// // //                 style: const TextStyle(
// // //                     color: Color(0xFF64748B), fontSize: 12, height: 1.5)),
// // //             if (action != null) ...[const SizedBox(height: 10), action],
// // //           ],
// // //         ),
// // //       );

// // //   Widget _notificationCard(InAppNotification item) {
// // //     final unread = !item.isRead;
// // //     final busy = _busyId == item.notificationId;
// // //     final date = _date(item.createdAt);
// // //     return Material(
// // //       color: Colors.transparent,
// // //       child: InkWell(
// // //         borderRadius: BorderRadius.circular(15),
// // //         onTap: busy ? null : () => _openItem(item),
// // //         child: Container(
// // //           margin: const EdgeInsets.only(bottom: 10),
// // //           padding: const EdgeInsets.all(14),
// // //           decoration: BoxDecoration(
// // //             color: unread ? const Color(0xFFFCFFFE) : Colors.white,
// // //             borderRadius: BorderRadius.circular(15),
// // //             border: Border.all(
// // //                 color: unread ? const Color(0xFFBFE7DE) : const Color(0xFFE9EEF4)),
// // //             boxShadow: const [
// // //               BoxShadow(
// // //                   color: Color(0x080F172A), blurRadius: 6, offset: Offset(0, 2)),
// // //             ],
// // //           ),
// // //           child: Row(
// // //             crossAxisAlignment: CrossAxisAlignment.start,
// // //             children: [
// // //               Container(
// // //                 width: 42,
// // //                 height: 42,
// // //                 decoration: BoxDecoration(
// // //                   color: unread
// // //                       ? const Color(0xFFE2F5F0)
// // //                       : const Color(0xFFF0F4F7),
// // //                   borderRadius: BorderRadius.circular(13),
// // //                 ),
// // //                 child: Icon(_icon(item.notificationType),
// // //                     size: 21, color: _primary),
// // //               ),
// // //               const SizedBox(width: 12),
// // //               Expanded(
// // //                 child: Column(
// // //                   crossAxisAlignment: CrossAxisAlignment.start,
// // //                   children: [
// // //                     Row(
// // //                       children: [
// // //                         Expanded(
// // //                           child: Text(item.title,
// // //                               maxLines: 2,
// // //                               overflow: TextOverflow.ellipsis,
// // //                               style: const TextStyle(
// // //                                   color: Color(0xFF1F2937),
// // //                                   fontWeight: FontWeight.w700,
// // //                                   fontSize: 14)),
// // //                         ),
// // //                         if (unread)
// // //                           Container(
// // //                             width: 8,
// // //                             height: 8,
// // //                             margin: const EdgeInsets.only(left: 7),
// // //                             decoration: const BoxDecoration(
// // //                                 color: _primary, shape: BoxShape.circle),
// // //                           ),
// // //                       ],
// // //                     ),
// // //                     const SizedBox(height: 4),
// // //                     Text(item.message,
// // //                         style: const TextStyle(
// // //                             color: Color(0xFF526071), fontSize: 12, height: 1.5)),
// // //                     const SizedBox(height: 9),
// // //                     Row(
// // //                       children: [
// // //                         Text(_category(item.notificationType),
// // //                             style: const TextStyle(
// // //                                 color: _primary,
// // //                                 fontWeight: FontWeight.w700,
// // //                                 fontSize: 10)),
// // //                         const Spacer(),
// // //                         if (date.isNotEmpty)
// // //                           Flexible(
// // //                             child: Text(date,
// // //                                 maxLines: 1,
// // //                                 overflow: TextOverflow.ellipsis,
// // //                                 textAlign: TextAlign.right,
// // //                                 style: const TextStyle(
// // //                                     color: Color(0xFF8792A1), fontSize: 10)),
// // //                           ),
// // //                       ],
// // //                     ),
// // //                   ],
// // //                 ),
// // //               ),
// // //               const SizedBox(width: 4),
// // //               busy
// // //                   ? const Padding(
// // //                       padding: EdgeInsets.only(top: 10),
// // //                       child: SizedBox(
// // //                           width: 18,
// // //                           height: 18,
// // //                           child: CircularProgressIndicator(strokeWidth: 2)),
// // //                     )
// // //                   : const Padding(
// // //                       padding: EdgeInsets.only(top: 10),
// // //                       child: Icon(Icons.chevron_right_rounded,
// // //                           size: 20, color: Color(0xFF94A3B8)),
// // //                     ),
// // //             ],
// // //           ),
// // //         ),
// // //       ),
// // //     );
// // //   }
// // // }





































// // // import 'package:flutter/material.dart';
// // // import 'package:house_of_tutor/MakeupClassDetail.dart';
// // // import 'package:house_of_tutor/ParentChildFee.dart';
// // // import 'package:house_of_tutor/StudentAllClasses.dart';
// // // import 'package:house_of_tutor/StudentMyFee.dart';
// // // import 'package:house_of_tutor/TutorAllClasses.dart';
// // // import 'package:house_of_tutor/TutorPayment.dart';
// // // import 'package:house_of_tutor/TutorStudentRequest.dart';
// // // import 'package:house_of_tutor/services/attendance_service.dart';
// // // import 'package:house_of_tutor/services/auth_store.dart';
// // // import 'package:house_of_tutor/services/in_app_notification_service.dart';

// // // class NotificationScreen extends StatefulWidget {
// // //   const NotificationScreen({super.key});

// // //   @override
// // //   State<NotificationScreen> createState() => _NotificationScreenState();
// // // }

// // // class _NotificationScreenState extends State<NotificationScreen>
// // //     with WidgetsBindingObserver {
// // //   static const Color _primary = Color(0xFF1E8E7E);

// // //   List<InAppNotification> _items = [];
// // //   bool _loading = true;
// // //   bool _refreshing = false;
// // //   bool _markingAll = false;
// // //   int? _busyId;
// // //   String? _error;
// // //   String _role = '';

// // //   @override
// // //   void initState() {
// // //     super.initState();
// // //     WidgetsBinding.instance.addObserver(this);
// // //     _initialize();
// // //   }

// // //   Future<void> _initialize() async {
// // //     await AuthStore.instance.hydrate();
// // //     if (!mounted) return;
// // //     setState(() => _role = AuthStore.instance.role ?? '');
// // //     await _load();
// // //   }

// // //   @override
// // //   void didChangeAppLifecycleState(AppLifecycleState state) {
// // //     if (state == AppLifecycleState.resumed) _load(pullRefresh: true);
// // //   }

// // //   @override
// // //   void dispose() {
// // //     WidgetsBinding.instance.removeObserver(this);
// // //     super.dispose();
// // //   }

// // //   Future<void> _load({bool pullRefresh = false}) async {
// // //     if (!mounted) return;
// // //     setState(() {
// // //       if (pullRefresh) {
// // //         _refreshing = true;
// // //       } else {
// // //         _loading = true;
// // //       }
// // //       _error = null;
// // //     });
// // //     try {
// // //       final items = await InAppNotificationService.fetchMine();
// // //       if (!mounted) return;
// // //       setState(() {
// // //         _items = items;
// // //         _loading = false;
// // //         _refreshing = false;
// // //       });
// // //       await NotificationCountStore.refresh();
// // //     } catch (error) {
// // //       if (!mounted) return;
// // //       setState(() {
// // //         _loading = false;
// // //         _refreshing = false;
// // //         _error = error.toString().replaceFirst('Exception: ', '');
// // //       });
// // //     }
// // //   }

// // //   Future<void> _markAllRead() async {
// // //     if (_markingAll || !_items.any((item) => !item.isRead)) return;
// // //     setState(() => _markingAll = true);
// // //     try {
// // //       await InAppNotificationService.markAllRead();
// // //       final now = DateTime.now();
// // //       if (!mounted) return;
// // //       setState(() {
// // //         _items = _items.map((item) => item.copyWith(isRead: true, readAt: now)).toList();
// // //         _markingAll = false;
// // //       });
// // //       NotificationCountStore.clear();
// // //       _message('All notifications marked as read.');
// // //     } catch (error) {
// // //       if (!mounted) return;
// // //       setState(() => _markingAll = false);
// // //       _message(error.toString().replaceFirst('Exception: ', ''), error: true);
// // //     }
// // //   }

// // //   Future<void> _openItem(InAppNotification item) async {
// // //     if (_busyId != null) return;
// // //     setState(() => _busyId = item.notificationId);
// // //     try {
// // //       if (!item.isRead) {
// // //         await InAppNotificationService.markRead(item.notificationId);
// // //         if (!mounted) return;
// // //         setState(() {
// // //           _items = _items
// // //               .map((row) => row.notificationId == item.notificationId
// // //                   ? row.copyWith(isRead: true, readAt: DateTime.now())
// // //                   : row)
// // //               .toList();
// // //         });
// // //         await NotificationCountStore.refresh();
// // //       }

// // //       final Widget? destination = _destinationFor(item);
// // //       if (destination != null && mounted) {
// // //         await Navigator.of(context).push<void>(
// // //           MaterialPageRoute(builder: (_) => destination),
// // //         );
// // //         await NotificationCountStore.refresh();
// // //       }
// // //     } catch (error) {
// // //       if (mounted) {
// // //         _message(error.toString().replaceFirst('Exception: ', ''), error: true);
// // //       }
// // //     } finally {
// // //       if (mounted) setState(() => _busyId = null);
// // //     }
// // //   }

// // //   Widget? _destinationFor(InAppNotification item) {
// // //     final role = _role.toLowerCase();
// // //     final route = (item.actionRoute ?? '').toLowerCase();
// // //     final type = item.notificationType.toLowerCase();

// // //     if (route == 'tutorstudentrequest' && role == 'tutor') {
// // //       return const TutorStudentRequest();
// // //     }
// // //     if (route == 'studentallclasses' && role == 'student') {
// // //       return const StudentAllClasses();
// // //     }
// // //     if (route == 'tutorallclasses' && role == 'tutor') {
// // //       return const TutorAllClasses();
// // //     }
// // //     if ((route == 'paymentScreen'.toLowerCase() || route == 'tutorpayment') &&
// // //         role == 'tutor') {
// // //       return const TutorPayment();
// // //     }
// // //     if (route == 'studentfee' && role == 'student') {
// // //       return const StudentMyFee();
// // //     }
// // //     if (route == 'parentchildfee' && role == 'parent') {
// // //       return const ParentChildFee();
// // //     }

// // //     // Make-up class scheduled / cancelled.
// // //     final makeupClassId = item.actionId;
// // //     if (route == 'makeupdetail' && makeupClassId != null) {
// // //       for (final viewer in AttendanceRole.values) {
// // //         if (viewer.name == role) {
// // //           return MakeupClassDetail(makeupClassId: makeupClassId, role: viewer);
// // //         }
// // //       }
// // //     }

// // //     // Fallback routing for older notification rows without an ActionRoute.
// // //     if (type == 'newtutorrequest' && role == 'tutor') {
// // //       return const TutorStudentRequest();
// // //     }
// // //     if ((type == 'requestaccepted' || type == 'requestrejected' ||
// // //             type == 'classrescheduled') &&
// // //         role == 'student') {
// // //       return const StudentAllClasses();
// // //     }
// // //     if (type == 'classrescheduled' && role == 'tutor') {
// // //       return const TutorAllClasses();
// // //     }
// // //     if (type.startsWith('payment') && role == 'tutor') {
// // //       return const TutorPayment();
// // //     }
// // //     if (type.startsWith('payment') && role == 'student') {
// // //       return const StudentMyFee();
// // //     }
// // //     if (type.startsWith('payment') && role == 'parent') {
// // //       return const ParentChildFee();
// // //     }
// // //     return null;
// // //   }

// // //   void _message(String text, {bool error = false}) {
// // //     ScaffoldMessenger.of(context)
// // //       ..hideCurrentSnackBar()
// // //       ..showSnackBar(
// // //         SnackBar(
// // //           content: Text(text),
// // //           backgroundColor: error ? const Color(0xFFB91C1C) : _primary,
// // //           behavior: SnackBarBehavior.floating,
// // //         ),
// // //       );
// // //   }

// // //   String _category(String type) {
// // //     switch (type.toLowerCase()) {
// // //       case 'newtutorrequest':
// // //         return 'Tutor request';
// // //       case 'requestaccepted':
// // //       case 'requestrejected':
// // //         return 'Class request';
// // //       case 'upcomingclassreminder':
// // //       case 'classrescheduled':
// // //         return 'Class update';
// // //       case 'paymentrecorded':
// // //       case 'paymentconfirmed':
// // //       case 'paymentrejected':
// // //         return 'Payment';
// // //       case 'makeupscheduled':
// // //       case 'makeupcancelled':
// // //         return 'Make-up class';
// // //       default:
// // //         return 'Notification';
// // //     }
// // //   }

// // //   IconData _icon(String type) {
// // //     switch (type.toLowerCase()) {
// // //       case 'newtutorrequest':
// // //         return Icons.school_outlined;
// // //       case 'requestaccepted':
// // //       case 'paymentconfirmed':
// // //         return Icons.check_circle_outline_rounded;
// // //       case 'requestrejected':
// // //       case 'paymentrejected':
// // //         return Icons.highlight_off_rounded;
// // //       case 'classrescheduled':
// // //         return Icons.update_rounded;
// // //       case 'paymentrecorded':
// // //         return Icons.payments_outlined;
// // //       case 'upcomingclassreminder':
// // //         return Icons.event_outlined;
// // //       case 'makeupscheduled':
// // //         return Icons.event_repeat;
// // //       case 'makeupcancelled':
// // //         return Icons.event_busy_outlined;
// // //       default:
// // //         return Icons.notifications_none_rounded;
// // //     }
// // //   }

// // //   String _date(DateTime? value) {
// // //     if (value == null) return '';
// // //     final local = value.toLocal();
// // //     return '${local.day.toString().padLeft(2, '0')}/'
// // //         '${local.month.toString().padLeft(2, '0')}/${local.year} '
// // //         '${local.hour.toString().padLeft(2, '0')}:'
// // //         '${local.minute.toString().padLeft(2, '0')}';
// // //   }

// // //   @override
// // //   Widget build(BuildContext context) {
// // //     final hasUnread = _items.any((item) => !item.isRead);
// // //     return Scaffold(
// // //       backgroundColor: const Color(0xFFF7F9FC),
// // //       appBar: AppBar(
// // //         title: const Column(
// // //           crossAxisAlignment: CrossAxisAlignment.start,
// // //           children: [
// // //             Text('Notifications',
// // //                 style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
// // //             Text('Updates for your House of Tutor account',
// // //                 style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
// // //           ],
// // //         ),
// // //         backgroundColor: Colors.white,
// // //         foregroundColor: const Color(0xFF172033),
// // //         elevation: 0,
// // //         actions: [
// // //           TextButton(
// // //             onPressed: hasUnread && !_markingAll ? _markAllRead : null,
// // //             child: _markingAll
// // //                 ? const SizedBox(
// // //                     width: 17,
// // //                     height: 17,
// // //                     child: CircularProgressIndicator(strokeWidth: 2),
// // //                   )
// // //                 : const Text('Mark all read'),
// // //           ),
// // //         ],
// // //       ),
// // //       body: RefreshIndicator(
// // //         color: _primary,
// // //         onRefresh: () => _load(pullRefresh: true),
// // //         child: ListView(
// // //           physics: const AlwaysScrollableScrollPhysics(),
// // //           padding: const EdgeInsets.all(14),
// // //           children: [
// // //             if (_loading)
// // //               const Padding(
// // //                 padding: EdgeInsets.symmetric(vertical: 42),
// // //                 child: Center(child: CircularProgressIndicator(color: _primary)),
// // //               )
// // //             else if (_error != null && _items.isEmpty)
// // //               _stateCard(
// // //                 icon: Icons.cloud_off_outlined,
// // //                 title: 'Could not load notifications',
// // //                 message: _error!,
// // //                 action: TextButton.icon(
// // //                   onPressed: () => _load(),
// // //                   icon: const Icon(Icons.refresh),
// // //                   label: const Text('Try again'),
// // //                 ),
// // //               )
// // //             else if (_items.isEmpty)
// // //               _stateCard(
// // //                 icon: Icons.notifications_none_rounded,
// // //                 title: 'You’re all caught up',
// // //                 message: 'New requests, class updates and payments will appear here.',
// // //               )
// // //             else ..._items.map(_notificationCard),
// // //           ],
// // //         ),
// // //       ),
// // //     );
// // //   }

// // //   Widget _stateCard({
// // //     required IconData icon,
// // //     required String title,
// // //     required String message,
// // //     Widget? action,
// // //   }) => Container(
// // //         margin: const EdgeInsets.only(top: 42),
// // //         padding: const EdgeInsets.all(25),
// // //         decoration: BoxDecoration(
// // //           color: Colors.white,
// // //           borderRadius: BorderRadius.circular(16),
// // //           border: Border.all(color: const Color(0xFFE2E8F0)),
// // //         ),
// // //         child: Column(
// // //           children: [
// // //             Icon(icon, size: 46, color: const Color(0xFF94A3B8)),
// // //             const SizedBox(height: 13),
// // //             Text(title,
// // //                 textAlign: TextAlign.center,
// // //                 style: const TextStyle(
// // //                     color: Color(0xFF243044),
// // //                     fontSize: 17,
// // //                     fontWeight: FontWeight.w800)),
// // //             const SizedBox(height: 7),
// // //             Text(message,
// // //                 textAlign: TextAlign.center,
// // //                 style: const TextStyle(
// // //                     color: Color(0xFF64748B), fontSize: 12, height: 1.5)),
// // //             if (action != null) ...[const SizedBox(height: 10), action],
// // //           ],
// // //         ),
// // //       );

// // //   Widget _notificationCard(InAppNotification item) {
// // //     final unread = !item.isRead;
// // //     final busy = _busyId == item.notificationId;
// // //     final date = _date(item.createdAt);
// // //     return Material(
// // //       color: Colors.transparent,
// // //       child: InkWell(
// // //         borderRadius: BorderRadius.circular(15),
// // //         onTap: busy ? null : () => _openItem(item),
// // //         child: Container(
// // //           margin: const EdgeInsets.only(bottom: 10),
// // //           padding: const EdgeInsets.all(14),
// // //           decoration: BoxDecoration(
// // //             color: unread ? const Color(0xFFFCFFFE) : Colors.white,
// // //             borderRadius: BorderRadius.circular(15),
// // //             border: Border.all(
// // //                 color: unread ? const Color(0xFFBFE7DE) : const Color(0xFFE9EEF4)),
// // //             boxShadow: const [
// // //               BoxShadow(
// // //                   color: Color(0x080F172A), blurRadius: 6, offset: Offset(0, 2)),
// // //             ],
// // //           ),
// // //           child: Row(
// // //             crossAxisAlignment: CrossAxisAlignment.start,
// // //             children: [
// // //               Container(
// // //                 width: 42,
// // //                 height: 42,
// // //                 decoration: BoxDecoration(
// // //                   color: unread
// // //                       ? const Color(0xFFE2F5F0)
// // //                       : const Color(0xFFF0F4F7),
// // //                   borderRadius: BorderRadius.circular(13),
// // //                 ),
// // //                 child: Icon(_icon(item.notificationType),
// // //                     size: 21, color: _primary),
// // //               ),
// // //               const SizedBox(width: 12),
// // //               Expanded(
// // //                 child: Column(
// // //                   crossAxisAlignment: CrossAxisAlignment.start,
// // //                   children: [
// // //                     Row(
// // //                       children: [
// // //                         Expanded(
// // //                           child: Text(item.title,
// // //                               maxLines: 2,
// // //                               overflow: TextOverflow.ellipsis,
// // //                               style: const TextStyle(
// // //                                   color: Color(0xFF1F2937),
// // //                                   fontWeight: FontWeight.w700,
// // //                                   fontSize: 14)),
// // //                         ),
// // //                         if (unread)
// // //                           Container(
// // //                             width: 8,
// // //                             height: 8,
// // //                             margin: const EdgeInsets.only(left: 7),
// // //                             decoration: const BoxDecoration(
// // //                                 color: _primary, shape: BoxShape.circle),
// // //                           ),
// // //                       ],
// // //                     ),
// // //                     const SizedBox(height: 4),
// // //                     Text(item.message,
// // //                         style: const TextStyle(
// // //                             color: Color(0xFF526071), fontSize: 12, height: 1.5)),
// // //                     const SizedBox(height: 9),
// // //                     Row(
// // //                       children: [
// // //                         Text(_category(item.notificationType),
// // //                             style: const TextStyle(
// // //                                 color: _primary,
// // //                                 fontWeight: FontWeight.w700,
// // //                                 fontSize: 10)),
// // //                         const Spacer(),
// // //                         if (date.isNotEmpty)
// // //                           Flexible(
// // //                             child: Text(date,
// // //                                 maxLines: 1,
// // //                                 overflow: TextOverflow.ellipsis,
// // //                                 textAlign: TextAlign.right,
// // //                                 style: const TextStyle(
// // //                                     color: Color(0xFF8792A1), fontSize: 10)),
// // //                           ),
// // //                       ],
// // //                     ),
// // //                   ],
// // //                 ),
// // //               ),
// // //               const SizedBox(width: 4),
// // //               busy
// // //                   ? const Padding(
// // //                       padding: EdgeInsets.only(top: 10),
// // //                       child: SizedBox(
// // //                           width: 18,
// // //                           height: 18,
// // //                           child: CircularProgressIndicator(strokeWidth: 2)),
// // //                     )
// // //                   : const Padding(
// // //                       padding: EdgeInsets.only(top: 10),
// // //                       child: Icon(Icons.chevron_right_rounded,
// // //                           size: 20, color: Color(0xFF94A3B8)),
// // //                     ),
// // //             ],
// // //           ),
// // //         ),
// // //       ),
// // //     );
// // //   }
// // // }































































// // // // import 'package:flutter/material.dart';
// // // // import 'package:house_of_tutor/ParentChildFee.dart';
// // // // import 'package:house_of_tutor/StudentAllClasses.dart';
// // // // import 'package:house_of_tutor/StudentMyFee.dart';
// // // // import 'package:house_of_tutor/TutorAllClasses.dart';
// // // // import 'package:house_of_tutor/TutorPayment.dart';
// // // // import 'package:house_of_tutor/TutorStudentRequest.dart';
// // // // import 'package:house_of_tutor/services/auth_store.dart';
// // // // import 'package:house_of_tutor/services/in_app_notification_service.dart';

// // // // class NotificationScreen extends StatefulWidget {
// // // //   const NotificationScreen({super.key});

// // // //   @override
// // // //   State<NotificationScreen> createState() => _NotificationScreenState();
// // // // }

// // // // class _NotificationScreenState extends State<NotificationScreen>
// // // //     with WidgetsBindingObserver {
// // // //   static const Color _primary = Color(0xFF1E8E7E);

// // // //   List<InAppNotification> _items = [];
// // // //   bool _loading = true;
// // // //   bool _refreshing = false;
// // // //   bool _markingAll = false;
// // // //   int? _busyId;
// // // //   String? _error;
// // // //   String _role = '';

// // // //   @override
// // // //   void initState() {
// // // //     super.initState();
// // // //     WidgetsBinding.instance.addObserver(this);
// // // //     _initialize();
// // // //   }

// // // //   Future<void> _initialize() async {
// // // //     await AuthStore.instance.hydrate();
// // // //     if (!mounted) return;
// // // //     setState(() => _role = AuthStore.instance.role ?? '');
// // // //     await _load();
// // // //   }

// // // //   @override
// // // //   void didChangeAppLifecycleState(AppLifecycleState state) {
// // // //     if (state == AppLifecycleState.resumed) _load(pullRefresh: true);
// // // //   }

// // // //   @override
// // // //   void dispose() {
// // // //     WidgetsBinding.instance.removeObserver(this);
// // // //     super.dispose();
// // // //   }

// // // //   Future<void> _load({bool pullRefresh = false}) async {
// // // //     if (!mounted) return;
// // // //     setState(() {
// // // //       if (pullRefresh) {
// // // //         _refreshing = true;
// // // //       } else {
// // // //         _loading = true;
// // // //       }
// // // //       _error = null;
// // // //     });
// // // //     try {
// // // //       final items = await InAppNotificationService.fetchMine();
// // // //       if (!mounted) return;
// // // //       setState(() {
// // // //         _items = items;
// // // //         _loading = false;
// // // //         _refreshing = false;
// // // //       });
// // // //       await NotificationCountStore.refresh();
// // // //     } catch (error) {
// // // //       if (!mounted) return;
// // // //       setState(() {
// // // //         _loading = false;
// // // //         _refreshing = false;
// // // //         _error = error.toString().replaceFirst('Exception: ', '');
// // // //       });
// // // //     }
// // // //   }

// // // //   Future<void> _markAllRead() async {
// // // //     if (_markingAll || !_items.any((item) => !item.isRead)) return;
// // // //     setState(() => _markingAll = true);
// // // //     try {
// // // //       await InAppNotificationService.markAllRead();
// // // //       final now = DateTime.now();
// // // //       if (!mounted) return;
// // // //       setState(() {
// // // //         _items = _items.map((item) => item.copyWith(isRead: true, readAt: now)).toList();
// // // //         _markingAll = false;
// // // //       });
// // // //       NotificationCountStore.clear();
// // // //       _message('All notifications marked as read.');
// // // //     } catch (error) {
// // // //       if (!mounted) return;
// // // //       setState(() => _markingAll = false);
// // // //       _message(error.toString().replaceFirst('Exception: ', ''), error: true);
// // // //     }
// // // //   }

// // // //   Future<void> _openItem(InAppNotification item) async {
// // // //     if (_busyId != null) return;
// // // //     setState(() => _busyId = item.notificationId);
// // // //     try {
// // // //       if (!item.isRead) {
// // // //         await InAppNotificationService.markRead(item.notificationId);
// // // //         if (!mounted) return;
// // // //         setState(() {
// // // //           _items = _items
// // // //               .map((row) => row.notificationId == item.notificationId
// // // //                   ? row.copyWith(isRead: true, readAt: DateTime.now())
// // // //                   : row)
// // // //               .toList();
// // // //         });
// // // //         await NotificationCountStore.refresh();
// // // //       }

// // // //       final Widget? destination = _destinationFor(item);
// // // //       if (destination != null && mounted) {
// // // //         await Navigator.of(context).push<void>(
// // // //           MaterialPageRoute(builder: (_) => destination),
// // // //         );
// // // //         await NotificationCountStore.refresh();
// // // //       }
// // // //     } catch (error) {
// // // //       if (mounted) {
// // // //         _message(error.toString().replaceFirst('Exception: ', ''), error: true);
// // // //       }
// // // //     } finally {
// // // //       if (mounted) setState(() => _busyId = null);
// // // //     }
// // // //   }

// // // //   Widget? _destinationFor(InAppNotification item) {
// // // //     final role = _role.toLowerCase();
// // // //     final route = (item.actionRoute ?? '').toLowerCase();
// // // //     final type = item.notificationType.toLowerCase();

// // // //     if (route == 'tutorstudentrequest' && role == 'tutor') {
// // // //       return const TutorStudentRequest();
// // // //     }
// // // //     if (route == 'studentallclasses' && role == 'student') {
// // // //       return const StudentAllClasses();
// // // //     }
// // // //     if (route == 'tutorallclasses' && role == 'tutor') {
// // // //       return const TutorAllClasses();
// // // //     }
// // // //     if ((route == 'paymentScreen'.toLowerCase() || route == 'tutorpayment') &&
// // // //         role == 'tutor') {
// // // //       return const TutorPayment();
// // // //     }
// // // //     if (route == 'studentfee' && role == 'student') {
// // // //       return const StudentMyFee();
// // // //     }
// // // //     if (route == 'parentchildfee' && role == 'parent') {
// // // //       return const ParentChildFee();
// // // //     }

// // // //     // Fallback routing for older notification rows without an ActionRoute.
// // // //     if (type == 'newtutorrequest' && role == 'tutor') {
// // // //       return const TutorStudentRequest();
// // // //     }
// // // //     if ((type == 'requestaccepted' || type == 'requestrejected' ||
// // // //             type == 'classrescheduled') &&
// // // //         role == 'student') {
// // // //       return const StudentAllClasses();
// // // //     }
// // // //     if (type == 'classrescheduled' && role == 'tutor') {
// // // //       return const TutorAllClasses();
// // // //     }
// // // //     if (type.startsWith('payment') && role == 'tutor') {
// // // //       return const TutorPayment();
// // // //     }
// // // //     if (type.startsWith('payment') && role == 'student') {
// // // //       return const StudentMyFee();
// // // //     }
// // // //     if (type.startsWith('payment') && role == 'parent') {
// // // //       return const ParentChildFee();
// // // //     }
// // // //     return null;
// // // //   }

// // // //   void _message(String text, {bool error = false}) {
// // // //     ScaffoldMessenger.of(context)
// // // //       ..hideCurrentSnackBar()
// // // //       ..showSnackBar(
// // // //         SnackBar(
// // // //           content: Text(text),
// // // //           backgroundColor: error ? const Color(0xFFB91C1C) : _primary,
// // // //           behavior: SnackBarBehavior.floating,
// // // //         ),
// // // //       );
// // // //   }

// // // //   String _category(String type) {
// // // //     switch (type.toLowerCase()) {
// // // //       case 'newtutorrequest':
// // // //         return 'Tutor request';
// // // //       case 'requestaccepted':
// // // //       case 'requestrejected':
// // // //         return 'Class request';
// // // //       case 'upcomingclassreminder':
// // // //       case 'classrescheduled':
// // // //         return 'Class update';
// // // //       case 'paymentrecorded':
// // // //       case 'paymentconfirmed':
// // // //       case 'paymentrejected':
// // // //         return 'Payment';
// // // //       default:
// // // //         return 'Notification';
// // // //     }
// // // //   }

// // // //   IconData _icon(String type) {
// // // //     switch (type.toLowerCase()) {
// // // //       case 'newtutorrequest':
// // // //         return Icons.school_outlined;
// // // //       case 'requestaccepted':
// // // //       case 'paymentconfirmed':
// // // //         return Icons.check_circle_outline_rounded;
// // // //       case 'requestrejected':
// // // //       case 'paymentrejected':
// // // //         return Icons.highlight_off_rounded;
// // // //       case 'classrescheduled':
// // // //         return Icons.update_rounded;
// // // //       case 'paymentrecorded':
// // // //         return Icons.payments_outlined;
// // // //       case 'upcomingclassreminder':
// // // //         return Icons.event_outlined;
// // // //       default:
// // // //         return Icons.notifications_none_rounded;
// // // //     }
// // // //   }

// // // //   String _date(DateTime? value) {
// // // //     if (value == null) return '';
// // // //     final local = value.toLocal();
// // // //     return '${local.day.toString().padLeft(2, '0')}/'
// // // //         '${local.month.toString().padLeft(2, '0')}/${local.year} '
// // // //         '${local.hour.toString().padLeft(2, '0')}:'
// // // //         '${local.minute.toString().padLeft(2, '0')}';
// // // //   }

// // // //   @override
// // // //   Widget build(BuildContext context) {
// // // //     final hasUnread = _items.any((item) => !item.isRead);
// // // //     return Scaffold(
// // // //       backgroundColor: const Color(0xFFF7F9FC),
// // // //       appBar: AppBar(
// // // //         title: const Column(
// // // //           crossAxisAlignment: CrossAxisAlignment.start,
// // // //           children: [
// // // //             Text('Notifications',
// // // //                 style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
// // // //             Text('Updates for your House of Tutor account',
// // // //                 style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
// // // //           ],
// // // //         ),
// // // //         backgroundColor: Colors.white,
// // // //         foregroundColor: const Color(0xFF172033),
// // // //         elevation: 0,
// // // //         actions: [
// // // //           TextButton(
// // // //             onPressed: hasUnread && !_markingAll ? _markAllRead : null,
// // // //             child: _markingAll
// // // //                 ? const SizedBox(
// // // //                     width: 17,
// // // //                     height: 17,
// // // //                     child: CircularProgressIndicator(strokeWidth: 2),
// // // //                   )
// // // //                 : const Text('Mark all read'),
// // // //           ),
// // // //         ],
// // // //       ),
// // // //       body: RefreshIndicator(
// // // //         color: _primary,
// // // //         onRefresh: () => _load(pullRefresh: true),
// // // //         child: ListView(
// // // //           physics: const AlwaysScrollableScrollPhysics(),
// // // //           padding: const EdgeInsets.all(14),
// // // //           children: [
// // // //             if (_loading)
// // // //               const Padding(
// // // //                 padding: EdgeInsets.symmetric(vertical: 42),
// // // //                 child: Center(child: CircularProgressIndicator(color: _primary)),
// // // //               )
// // // //             else if (_error != null && _items.isEmpty)
// // // //               _stateCard(
// // // //                 icon: Icons.cloud_off_outlined,
// // // //                 title: 'Could not load notifications',
// // // //                 message: _error!,
// // // //                 action: TextButton.icon(
// // // //                   onPressed: () => _load(),
// // // //                   icon: const Icon(Icons.refresh),
// // // //                   label: const Text('Try again'),
// // // //                 ),
// // // //               )
// // // //             else if (_items.isEmpty)
// // // //               _stateCard(
// // // //                 icon: Icons.notifications_none_rounded,
// // // //                 title: 'You’re all caught up',
// // // //                 message: 'New requests, class updates and payments will appear here.',
// // // //               )
// // // //             else ..._items.map(_notificationCard),
// // // //           ],
// // // //         ),
// // // //       ),
// // // //     );
// // // //   }

// // // //   Widget _stateCard({
// // // //     required IconData icon,
// // // //     required String title,
// // // //     required String message,
// // // //     Widget? action,
// // // //   }) => Container(
// // // //         margin: const EdgeInsets.only(top: 42),
// // // //         padding: const EdgeInsets.all(25),
// // // //         decoration: BoxDecoration(
// // // //           color: Colors.white,
// // // //           borderRadius: BorderRadius.circular(16),
// // // //           border: Border.all(color: const Color(0xFFE2E8F0)),
// // // //         ),
// // // //         child: Column(
// // // //           children: [
// // // //             Icon(icon, size: 46, color: const Color(0xFF94A3B8)),
// // // //             const SizedBox(height: 13),
// // // //             Text(title,
// // // //                 textAlign: TextAlign.center,
// // // //                 style: const TextStyle(
// // // //                     color: Color(0xFF243044),
// // // //                     fontSize: 17,
// // // //                     fontWeight: FontWeight.w800)),
// // // //             const SizedBox(height: 7),
// // // //             Text(message,
// // // //                 textAlign: TextAlign.center,
// // // //                 style: const TextStyle(
// // // //                     color: Color(0xFF64748B), fontSize: 12, height: 1.5)),
// // // //             if (action != null) ...[const SizedBox(height: 10), action],
// // // //           ],
// // // //         ),
// // // //       );

// // // //   Widget _notificationCard(InAppNotification item) {
// // // //     final unread = !item.isRead;
// // // //     final busy = _busyId == item.notificationId;
// // // //     final date = _date(item.createdAt);
// // // //     return Material(
// // // //       color: Colors.transparent,
// // // //       child: InkWell(
// // // //         borderRadius: BorderRadius.circular(15),
// // // //         onTap: busy ? null : () => _openItem(item),
// // // //         child: Container(
// // // //           margin: const EdgeInsets.only(bottom: 10),
// // // //           padding: const EdgeInsets.all(14),
// // // //           decoration: BoxDecoration(
// // // //             color: unread ? const Color(0xFFFCFFFE) : Colors.white,
// // // //             borderRadius: BorderRadius.circular(15),
// // // //             border: Border.all(
// // // //                 color: unread ? const Color(0xFFBFE7DE) : const Color(0xFFE9EEF4)),
// // // //             boxShadow: const [
// // // //               BoxShadow(
// // // //                   color: Color(0x080F172A), blurRadius: 6, offset: Offset(0, 2)),
// // // //             ],
// // // //           ),
// // // //           child: Row(
// // // //             crossAxisAlignment: CrossAxisAlignment.start,
// // // //             children: [
// // // //               Container(
// // // //                 width: 42,
// // // //                 height: 42,
// // // //                 decoration: BoxDecoration(
// // // //                   color: unread
// // // //                       ? const Color(0xFFE2F5F0)
// // // //                       : const Color(0xFFF0F4F7),
// // // //                   borderRadius: BorderRadius.circular(13),
// // // //                 ),
// // // //                 child: Icon(_icon(item.notificationType),
// // // //                     size: 21, color: _primary),
// // // //               ),
// // // //               const SizedBox(width: 12),
// // // //               Expanded(
// // // //                 child: Column(
// // // //                   crossAxisAlignment: CrossAxisAlignment.start,
// // // //                   children: [
// // // //                     Row(
// // // //                       children: [
// // // //                         Expanded(
// // // //                           child: Text(item.title,
// // // //                               maxLines: 2,
// // // //                               overflow: TextOverflow.ellipsis,
// // // //                               style: const TextStyle(
// // // //                                   color: Color(0xFF1F2937),
// // // //                                   fontWeight: FontWeight.w700,
// // // //                                   fontSize: 14)),
// // // //                         ),
// // // //                         if (unread)
// // // //                           Container(
// // // //                             width: 8,
// // // //                             height: 8,
// // // //                             margin: const EdgeInsets.only(left: 7),
// // // //                             decoration: const BoxDecoration(
// // // //                                 color: _primary, shape: BoxShape.circle),
// // // //                           ),
// // // //                       ],
// // // //                     ),
// // // //                     const SizedBox(height: 4),
// // // //                     Text(item.message,
// // // //                         style: const TextStyle(
// // // //                             color: Color(0xFF526071), fontSize: 12, height: 1.5)),
// // // //                     const SizedBox(height: 9),
// // // //                     Row(
// // // //                       children: [
// // // //                         Text(_category(item.notificationType),
// // // //                             style: const TextStyle(
// // // //                                 color: _primary,
// // // //                                 fontWeight: FontWeight.w700,
// // // //                                 fontSize: 10)),
// // // //                         const Spacer(),
// // // //                         if (date.isNotEmpty)
// // // //                           Flexible(
// // // //                             child: Text(date,
// // // //                                 maxLines: 1,
// // // //                                 overflow: TextOverflow.ellipsis,
// // // //                                 textAlign: TextAlign.right,
// // // //                                 style: const TextStyle(
// // // //                                     color: Color(0xFF8792A1), fontSize: 10)),
// // // //                           ),
// // // //                       ],
// // // //                     ),
// // // //                   ],
// // // //                 ),
// // // //               ),
// // // //               const SizedBox(width: 4),
// // // //               busy
// // // //                   ? const Padding(
// // // //                       padding: EdgeInsets.only(top: 10),
// // // //                       child: SizedBox(
// // // //                           width: 18,
// // // //                           height: 18,
// // // //                           child: CircularProgressIndicator(strokeWidth: 2)),
// // // //                     )
// // // //                   : const Padding(
// // // //                       padding: EdgeInsets.only(top: 10),
// // // //                       child: Icon(Icons.chevron_right_rounded,
// // // //                           size: 20, color: Color(0xFF94A3B8)),
// // // //                     ),
// // // //             ],
// // // //           ),
// // // //         ),
// // // //       ),
// // // //     );
// // // //   }
// // // // }