import 'package:house_of_tutor/services/limits.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/services/academic_service.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart' show attendanceDanger, openAttendancePage;
import 'package:house_of_tutor/GroupClassList.dart';
import 'package:house_of_tutor/services/format_slot.dart';
import 'package:house_of_tutor/StudentDrawer.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/TutorLeaveInfo.dart';

// ====================================================================
// SHARED VALUES AND HELPERS
// ====================================================================

const Color _primary = Color(0xff009688);
const Color _background = Color(0xfff6f8f9);
const Color _dark = Color(0xff2d2d2d);
const Color _tint = Color(0xffe6f4f1);

// Logo path (change if your asset path is different)
const String _logoPath = 'assets/images/logo.png';

int _toInt(dynamic v) {
  if (v == null) return 0;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString().trim()) ?? 0;
}

String _str(dynamic v, String fallback) {
  if (v == null) return fallback;
  final String t = v.toString().trim();
  if (t.isEmpty || t.toLowerCase() == 'null') return fallback;
  return t;
}

// Returns the first non-null value from a list of possible keys.
dynamic _pick(Map m, List<String> keys) {
  for (final k in keys) {
    if (m[k] != null) return m[k];
  }
  return null;
}

String _errorText(dynamic response, String fallback) {
  final String? msg = ApiClient.messageFromBody(response.body);
  if (msg != null && msg.trim().isNotEmpty) return msg;
  return fallback;
}

void _showSnack(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(text),
      backgroundColor: error ? Colors.red : _primary,
    ),
  );
}

// Formats an ISO date string as M/D/YYYY (e.g. 10/30/2026).
String _formatDate(String raw) {
  final DateTime? d = DateTime.tryParse(raw);
  if (d == null) return raw.isEmpty ? 'N/A' : raw;
  return '${d.month}/${d.day}/${d.year}';
}

// Same app bar on all screens: menu (opens drawer) + logo + title.
AppBar _buildAppBar(
  BuildContext context,
  GlobalKey<ScaffoldState> scaffoldKey,
) {
  final bool canGoBack = Navigator.canPop(context);

  final Widget menu = IconButton(
    icon: const Icon(Icons.menu, color: Colors.black87),
    onPressed: () {
      scaffoldKey.currentState?.openDrawer();
    },
  );

  return AppBar(
    backgroundColor: Colors.white,
    elevation: 1,
    // Back arrow when there is a previous screen; the menu moves right.
    leading: canGoBack ? const BackButton(color: Colors.black87) : menu,
    actions: [if (canGoBack) menu],
    title: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          _logoPath,
          height: 32,
          width: 32,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.teal.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.school, color: _primary, size: 20),
            );
          },
        ),
        const SizedBox(width: 8),
        const Flexible(
          child: Text(
            'House of Tutor',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.bold,
            fontSize: 18,
            ),
          ),
        ),
      ],
    ),
    centerTitle: true,
  );
}

// ====================================================================
// SHARED LOOK
// ====================================================================

const Color _muted = Color(0xff78868b);
const Color _line = Color(0xffe7edef);

BoxDecoration _cardDecoration() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line),
      boxShadow: const [
        BoxShadow(
            color: Color(0x0A000000), blurRadius: 12, offset: Offset(0, 4)),
      ],
    );

Widget _sectionHeader(String title, String subtitle, {Widget? action}) => Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: _dark)),
              const SizedBox(height: 3),
              Text(subtitle,
                  style: const TextStyle(
                      fontSize: 12.5, color: _muted, height: 1.4)),
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 12), action],
      ],
    );

Widget _emptyState(IconData icon, String title, String text) => Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
        decoration: _cardDecoration(),
        child: Column(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: _tint,
              child: Icon(icon, size: 30, color: _primary),
            ),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _dark)),
            const SizedBox(height: 5),
            Text(text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12.5, color: _muted, height: 1.4)),
          ],
        ),
      ),
    );

Widget _detailLine(IconData icon, String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: _muted),
          const SizedBox(width: 8),
          SizedBox(
            width: 68,
            child: Text(label,
                style: const TextStyle(fontSize: 12.5, color: _muted)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _dark)),
          ),
        ],
      ),
    );

Widget _pill(String text, Color foreground, Color background) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(
              color: foreground,
              fontSize: 11.5,
              fontWeight: FontWeight.w700)),
    );

ButtonStyle _filledStyle() => FilledButton.styleFrom(
      backgroundColor: _primary,
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );

ButtonStyle _outlinedStyle([Color color = _primary]) =>
    OutlinedButton.styleFrom(
      foregroundColor: color,
      side: BorderSide(color: color.withValues(alpha: 0.45)),
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );

// ====================================================================
// MODELS
// ====================================================================

class _Option {
  final int id;
  final String label;

  const _Option(this.id, this.label);
}

class StudyGroupItem {
  final int id;
  final String name;
  final String tutorName;
  final String courseName;
  final int tutorId;
  final int courseId;
  final int totalMembers;
  final int maxStudents;
  final int remainingSlots;
  final String status;
  final bool isCreator;

  const StudyGroupItem({
    required this.id,
    required this.name,
    required this.tutorName,
    required this.courseName,
    required this.tutorId,
    required this.courseId,
    required this.totalMembers,
    required this.maxStudents,
    required this.remainingSlots,
    required this.status,
    required this.isCreator,
  });

  // Supports camelCase, PascalCase and snake_case keys.
  factory StudyGroupItem.fromJson(Map<String, dynamic> json) {
    final int maxRaw =
        _toInt(_pick(json, ['maxStudents', 'MaxStudents', 'max_students']));
    final int max =
        maxRaw == 0 ? limitOf('studentsPerGroup').toInt() : maxRaw;

    final int total = _toInt(_pick(json, [
      'totalMembers',
      'total_members',
      'membersCount',
      'memberCount',
      'members',
    ]));

    final dynamic remainingRaw =
        _pick(json, ['remainingSlots', 'remaining_slots']);

    final int remaining = remainingRaw == null
        ? (max - total).clamp(0, max)
        : _toInt(remainingRaw);

    final dynamic creatorRaw = _pick(json, ['isCreator', 'is_creator']);

    return StudyGroupItem(
      id: _toInt(
          _pick(json, ['studyGroupId', 'StudyGroupId', 'study_group_id', 'id'])),
      name: _str(
          _pick(json, ['groupName', 'GroupName', 'group_name', 'name']),
          'Group'),
      tutorName:
          _str(_pick(json, ['tutorName', 'tutor_name']), 'Not available'),
      courseName: _str(
        _pick(json, [
          'courseTitle',
          'course_title',
          'courseName',
          'course_name',
        ]),
        'Not available',
      ),
      tutorId: _toInt(_pick(json, ['tutorId', 'TutorId', 'tutor_id'])),
      courseId: _toInt(_pick(json, ['courseId', 'CourseId', 'course_id'])),
      totalMembers: total,
      maxStudents: max,
      remainingSlots: remaining,
      status: _str(_pick(json, ['status', 'Status']), 'Open'),
      isCreator: creatorRaw == null ? true : creatorRaw == true,
    );
  }
}

class GroupInvitationItem {
  final int invitationId;
  final int studyGroupId;
  final String groupName;
  final String courseTitle;
  final String tutorName;
  final String invitedByName;
  final String invitationDate;
  final String status;
  final int totalMembers;
  final int maxStudents;

  /// Every class of the week (1 on Normal, 2 or 4 on fast track), each with
  /// the LT room held for the group.
  final List<({String day, String time, String room})> weeklyClasses;

  /// Room of the group when the server sends no class list.
  final String ltRoomName;

  const GroupInvitationItem({
    required this.invitationId,
    required this.studyGroupId,
    required this.groupName,
    required this.courseTitle,
    required this.tutorName,
    required this.invitedByName,
    required this.invitationDate,
    required this.status,
    required this.totalMembers,
    required this.maxStudents,
    this.weeklyClasses = const [],
    this.ltRoomName = '',
  });

  factory GroupInvitationItem.fromJson(Map<String, dynamic> json) {
    final int maxRaw = _toInt(json['maxStudents']);
    ({String day, String time, String room}) slot(Map item) => (
          day: _str(item['classDay'], ''),
          time: _str(item['classTime'], ''),
          room: _str(item['ltRoomName'], ''),
        );
    final list = json['weeklyClasses'];

    return GroupInvitationItem(
      invitationId: _toInt(json['invitationId']),
      studyGroupId: _toInt(json['studyGroupId']),
      groupName: _str(json['groupName'], 'Study Group'),
      courseTitle: _str(json['courseTitle'], 'Not available'),
      tutorName: _str(json['tutorName'], 'Not available'),
      invitedByName: _str(json['invitedByStudentName'], 'A classmate'),
      invitationDate: _str(json['invitationDate'], ''),
      status: _str(json['invitationStatus'], 'Pending'),
      totalMembers: _toInt(json['totalMembers']),
      maxStudents: maxRaw == 0 ? limitOf('studentsPerGroup').toInt() : maxRaw,
      weeklyClasses: list is List
          ? [for (final item in list) if (item is Map) slot(item)]
          : [
              if (json['classDay'] != null || json['classTime'] != null)
                slot(json),
            ],
      ltRoomName: _str(json['ltRoomName'], ''),
    );
  }
}

// ====================================================================
// STUDENT GROUP SCREEN  (My Groups + Invitations + Create)
// ====================================================================

class StudentGroup extends StatefulWidget {
  const StudentGroup({super.key});

  @override
  State<StudentGroup> createState() => _StudentGroupState();
}

class _StudentGroupState extends State<StudentGroup> {
  // Drawer control
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // 0 = My Groups, 1 = Invitations, 2 = Create
  int tabIndex = 0;

  // ---------------- My Groups ----------------
  bool groupsLoading = true;
  String groupsError = '';
  List<StudyGroupItem> groups = [];

  // ---------------- Invitations ----------------
  bool invitationsLoading = true;
  String invitationsError = '';
  List<GroupInvitationItem> invitations = [];

  // Invitation currently being answered + which button was pressed
  int? respondingId;
  String respondingAction = '';

  // ---------------- Create Group ----------------
  final TextEditingController nameController = TextEditingController();

  bool tutorsLoading = true;
  String tutorsError = '';
  List<_Option> tutors = [];
  int? selectedTutorId;

  bool coursesLoading = false;
  List<_Option> courses = [];
  int? selectedCourseId;

  bool creating = false;

  @override
  void initState() {
    super.initState();
    loadLimits().then((_) {
      if (mounted) setState(() {});
    });
    fetchMyGroups();
    fetchInvitations();
    fetchTutors();
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  // ============================================================
  // GET MY STUDY GROUPS
  // ============================================================

  Future<void> fetchMyGroups({bool silent = false}) async {
    if (!mounted) return;

    if (!silent) {
      setState(() {
        groupsLoading = true;
        groupsError = '';
      });
    }

    try {
      final response = await ApiClient.get('/api/Student/my-study-groups');

      debugPrint('My Groups Status: ${response.statusCode}');
      debugPrint('My Groups Body: ${response.body}');

      if (!mounted) return;

      if (response.statusCode == 200) {
        final dynamic data = await ApiClient.decodeJson(response);

        if (!mounted) return;

        List list = [];

        if (data is List) {
          list = data;
        } else if (data is Map) {
          for (final key in ['groups', 'studyGroups', 'data']) {
            if (data[key] is List) {
              list = data[key];
              break;
            }
          }
        }

        setState(() {
          groups = list
              .whereType<Map>()
              .map((e) => StudyGroupItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          groupsLoading = false;
          groupsError = '';
        });
      } else {
        setState(() {
          groupsError = _errorText(response, 'Failed to load study groups.');
          groupsLoading = false;
        });
      }
    } catch (e) {
      debugPrint('My Groups Error: $e');

      if (!mounted) return;

      setState(() {
        groupsError = 'An error occurred: $e';
        groupsLoading = false;
      });
    }
  }

  // ============================================================
  // GET MY GROUP INVITATIONS
  // ============================================================

  Future<void> fetchInvitations({bool silent = false}) async {
    if (!mounted) return;

    if (!silent) {
      setState(() {
        invitationsLoading = true;
        invitationsError = '';
      });
    }

    try {
      final response =
          await ApiClient.get('/api/Student/my-group-invitations');

      debugPrint('Invitations Status: ${response.statusCode}');
      debugPrint('Invitations Body: ${response.body}');

      if (!mounted) return;

      if (response.statusCode == 200) {
        final dynamic data = await ApiClient.decodeJson(response);

        if (!mounted) return;

        List list = [];

        if (data is Map && data['invitations'] is List) {
          list = data['invitations'];
        } else if (data is List) {
          list = data;
        }

        setState(() {
          invitations = list
              .whereType<Map>()
              .map((e) =>
                  GroupInvitationItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          invitationsLoading = false;
          invitationsError = '';
        });
      } else {
        setState(() {
          invitationsError =
              _errorText(response, 'Failed to load invitations.');
          invitationsLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Invitations Error: $e');

      if (!mounted) return;

      setState(() {
        invitationsError = 'An error occurred: $e';
        invitationsLoading = false;
      });
    }
  }

  // ============================================================
  // ACCEPT / REJECT INVITATION
  // ============================================================

  Future<void> _confirmResponse(
      GroupInvitationItem inv, bool accept) async {
    final yes = await confirmAcademic(
        context,
        accept ? 'Accept Invitation' : 'Reject Invitation',
        accept
            ? 'Do you want to join "${inv.groupName}"?'
            : 'Do you want to reject the invitation for "${inv.groupName}"?');
    if (yes && mounted) await respondToInvitation(inv, accept);
  }

  Future<void> respondToInvitation(
    GroupInvitationItem inv,
    bool accept,
  ) async {
    if (respondingId != null) return;

    setState(() {
      respondingId = inv.invitationId;
      respondingAction = accept ? 'Accept' : 'Reject';
    });

    try {
      final response = await ApiClient.post(
        '/api/Student/respond-group-invitation',
        {
          'invitationId': inv.invitationId,
          'response': accept ? 'Accept' : 'Reject',
        },
      );

      final dynamic resData = await ApiClient.decodeJson(response);

      if (!mounted) return;

      setState(() {
        respondingId = null;
        respondingAction = '';
      });

      if (response.statusCode == 200) {
        _showSnack(
          context,
          resData is Map
              ? _str(
                  resData['message'],
                  accept ? 'Invitation accepted.' : 'Invitation rejected.',
                )
              : (accept ? 'Invitation accepted.' : 'Invitation rejected.'),
        );

        // Refresh both lists
        fetchInvitations(silent: true);
        fetchMyGroups(silent: true);

        // After accepting, show the group in My Groups
        if (accept) {
          setState(() => tabIndex = 0);
        }
      } else {
        _showSnack(
          context,
          resData is Map
              ? _str(resData['message'], 'Failed to respond to invitation.')
              : 'Failed to respond to invitation.',
          error: true,
        );

        // The invitation may be outdated (group full etc.), refresh it
        fetchInvitations(silent: true);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        respondingId = null;
        respondingAction = '';
      });
      _showSnack(context, 'Error: $e', error: true);
    }
  }

  // ============================================================
  // GET TUTORS (dropdown 1)
  // ============================================================

  Future<void> fetchTutors() async {
    if (!mounted) return;

    setState(() {
      tutorsLoading = true;
      tutorsError = '';
    });

    try {
      final response =
          await ApiClient.get('/api/Student/non-visiting-group-tutors');

      debugPrint('Group Tutors Status: ${response.statusCode}');

      if (!mounted) return;

      if (response.statusCode == 200) {
        final dynamic data = await ApiClient.decodeJson(response);

        if (!mounted) return;

        List list = [];

        if (data is Map && data['tutors'] is List) {
          list = data['tutors'];
        } else if (data is List) {
          list = data;
        }

        setState(() {
          tutors = list
              .whereType<Map>()
              .map((t) => _Option(
                    _toInt(t['tutorId']),
                    _str(t['tutorName'], 'Tutor'),
                  ))
              .where((o) => o.id != 0)
              .toList();
          tutorsLoading = false;
        });
      } else {
        setState(() {
          tutorsError = _errorText(response, 'Failed to load tutors.');
          tutorsLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Group Tutors Error: $e');

      if (!mounted) return;

      setState(() {
        tutorsError = 'An error occurred: $e';
        tutorsLoading = false;
      });
    }
  }

  // ============================================================
  // TUTOR SELECTED -> GET COURSES (dropdown 2)
  // ============================================================

  Future<void> onTutorChanged(int? tutorId) async {
    setState(() {
      selectedTutorId = tutorId;
      selectedCourseId = null;
      courses = [];
      coursesLoading = tutorId != null;
    });

    if (tutorId == null) return;

    try {
      final response = await ApiClient.get(
        '/api/Student/non-visiting-group-tutor-courses?tutorId=$tutorId',
      );

      debugPrint('Group Courses Status: ${response.statusCode}');

      if (!mounted) return;

      // User selected another tutor while this was loading
      if (selectedTutorId != tutorId) return;

      if (response.statusCode == 200) {
        final dynamic data = await ApiClient.decodeJson(response);

        if (!mounted) return;

        List list = [];

        if (data is Map && data['courses'] is List) {
          list = data['courses'];
        } else if (data is List) {
          list = data;
        }

        setState(() {
          courses = list
              .whereType<Map>()
              .map((c) => _Option(
                    _toInt(c['courseId']),
                    _str(c['courseTitle'], 'Course'),
                  ))
              .where((o) => o.id != 0)
              .toList();
          coursesLoading = false;
        });
      } else {
        setState(() => coursesLoading = false);
        _showSnack(
          context,
          _errorText(response, 'Failed to load courses.'),
          error: true,
        );
      }
    } catch (e) {
      debugPrint('Group Courses Error: $e');

      if (!mounted) return;

      setState(() => coursesLoading = false);
      _showSnack(context, 'Error: $e', error: true);
    }
  }

  // ============================================================
  // CREATE STUDY GROUP
  // ============================================================

  Future<void> createGroup() async {
    final String name = nameController.text.trim();

    if (name.isEmpty) {
      _showSnack(context, 'Please enter a group name.', error: true);
      return;
    }

    if (selectedTutorId == null) {
      _showSnack(context, 'Please select a tutor.', error: true);
      return;
    }

    if (selectedCourseId == null) {
      _showSnack(context, 'Please select a course.', error: true);
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() => creating = true);

    try {
      final response = await ApiClient.post(
        '/api/Student/create-study-group',
        {
          'groupName': name,
          'tutorId': selectedTutorId,
          'courseId': selectedCourseId,
        },
      );

      final dynamic resData = await ApiClient.decodeJson(response);

      if (!mounted) return;

      setState(() => creating = false);

      if (response.statusCode == 200) {
        _showSnack(
          context,
          resData is Map
              ? _str(resData['message'], 'Study group created successfully.')
              : 'Study group created successfully.',
        );

        // Clear the form
        nameController.clear();
        setState(() {
          selectedTutorId = null;
          selectedCourseId = null;
          courses = [];
          tabIndex = 0;
        });

        // Refresh lists (the tutor list may change)
        fetchMyGroups();
        fetchTutors();
      } else {
        _showSnack(
          context,
          resData is Map
              ? _str(resData['message'], 'Failed to create group.')
              : 'Failed to create group.',
          error: true,
        );
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => creating = false);
      _showSnack(context, 'Error: $e', error: true);
    }
  }

  // ============================================================
  // OPEN MANAGE CLASSMATES
  // ============================================================

  Future<void> openClassmates(StudyGroupItem group) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StudentGroupClassmates(group: group),
      ),
    );

    // Member count may have changed
    if (mounted) fetchMyGroups(silent: true);
  }

  // ============================================================
  // TABS
  // ============================================================

  Widget _buildTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xffe9eef0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _tabButton('My Groups', Icons.groups_outlined, 0),
          _tabButton(
            'Invitations',
            Icons.mail_outline,
            1,
            badge: invitations.length,
          ),
          _tabButton('Create', Icons.add_circle_outline, 2),
        ],
      ),
    );
  }

  Widget _tabButton(String label, IconData icon, int index, {int badge = 0}) {
    final bool selected = tabIndex == index;
    final Color color = selected ? _primary : _muted;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => tabIndex = index);
          // Keep the invitations fresh whenever the tab is opened
          if (index == 1) fetchInvitations(silent: true);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: selected
                ? const [
                    BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 6,
                        offset: Offset(0, 2))
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
              if (badge > 0) ...[
                const SizedBox(width: 5),
                _pill('$badge', Colors.white, _primary),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // MY GROUPS TAB
  // ============================================================

  Widget _buildMyGroups() {
    return RefreshIndicator(
      color: _primary,
      onRefresh: fetchMyGroups,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        children: [
          _sectionHeader(
            'My Study Groups',
            'View your Non-Visiting tutor study groups.',
            action: IconButton.filled(
              tooltip: 'Create a group',
              style: IconButton.styleFrom(backgroundColor: _primary),
              onPressed: () => setState(() => tabIndex = 2),
              icon: const Icon(Icons.add, color: Colors.white),
            ),
          ),
          const SizedBox(height: 16),
          if (groupsLoading)
            const Padding(
              padding: EdgeInsets.only(top: 80),
              child: Center(
                child: CircularProgressIndicator(color: _primary),
              ),
            )
          else if (groupsError.isNotEmpty && groups.isEmpty)
            _emptyState(
                Icons.error_outline, 'Could not load groups', groupsError)
          else if (groups.isEmpty)
            _emptyState(Icons.groups_outlined, 'No study groups yet',
                'Tap + to create your first group.')
          else
            ...groups.map(_buildGroupCard),
        ],
      ),
    );
  }

  Future<void> _leaveGroup(StudyGroupItem g) async {
    if (!await confirmAcademic(context, 'Leave group',
            'Leave "${g.name}"? The group classes you attended will be charged now, and your coming classes of this group will be cancelled.') ||
        !mounted) {
      return;
    }
    final ok = await academicAction(
        context, () => AcademicService.post('/api/Student/leave-study-group?studyGroupId=${g.id}'));
    if (ok && mounted) await fetchMyGroups();
  }

  Widget _buildGroupCard(StudyGroupItem g) {
    final double progress =
        g.maxStudents == 0 ? 0 : (g.totalMembers / g.maxStudents).clamp(0, 1);
    // Every member, including the creator, may leave.
    final bool canLeave = g.status.toLowerCase() != 'completed';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _tint,
                child: Text(
                  g.name.isEmpty ? 'G' : g.name[0].toUpperCase(),
                  style: const TextStyle(
                      color: _primary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      g.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: _dark),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      g.isCreator ? 'Created by you' : 'You are a member',
                      style: const TextStyle(fontSize: 12, color: _muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _statusBadge(g.status),
            ],
          ),
          const Divider(height: 26, color: _line),
          _detailLine(Icons.person_outline, 'Tutor', g.tutorName),
          _detailLine(Icons.menu_book_outlined, 'Course', g.courseName),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${g.totalMembers} of ${g.maxStudents} members',
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _dark),
                ),
              ),
              Text(
                '${g.remainingSlots} slots left',
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress.toDouble(),
              minHeight: 6,
              backgroundColor: _tint,
              valueColor: const AlwaysStoppedAnimation<Color>(_primary),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: _outlinedStyle(),
                  onPressed: () => openAttendancePage(
                    context,
                    GroupClassList(studyGroupId: g.id, groupName: g.name),
                  ),
                  icon: const Icon(Icons.event_note_outlined, size: 17),
                  label: const FittedBox(child: Text('View Classes')),
                ),
              ),
              // Only the creator manages classmates.
              if (g.isCreator) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: _filledStyle(),
                    onPressed: () => openClassmates(g),
                    icon: const Icon(Icons.group_add_outlined, size: 17),
                    label: const FittedBox(child: Text('Manage Classmates')),
                  ),
                ),
              ],
              if (canLeave) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: _outlinedStyle(attendanceDanger),
                    onPressed: () => _leaveGroup(g),
                    icon: const Icon(Icons.logout, size: 17),
                    label: const FittedBox(child: Text('Leave Group')),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(String status) {
    final String s = status.toLowerCase();

    if (s == 'full') {
      return _pill(status, Colors.orange.shade800, Colors.orange.shade50);
    }
    if (s != 'open') {
      return _pill(status, Colors.grey.shade700, Colors.grey.shade200);
    }
    return _pill(status, _primary, _tint);
  }

  // ============================================================
  // INVITATIONS TAB
  // ============================================================

  Widget _buildInvitations() {
    return RefreshIndicator(
      color: _primary,
      onRefresh: fetchInvitations,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        children: [
          _sectionHeader(
            'Group Invitations',
            'Review invitations received from other students.',
            action: IconButton.filledTonal(
              tooltip: 'Refresh',
              style: IconButton.styleFrom(backgroundColor: _tint),
              onPressed: () => fetchInvitations(),
              icon: const Icon(Icons.refresh, color: _primary),
            ),
          ),
          const SizedBox(height: 16),
          if (invitationsLoading)
            const Padding(
              padding: EdgeInsets.only(top: 80),
              child: Center(
                child: CircularProgressIndicator(color: _primary),
              ),
            )
          else if (invitationsError.isNotEmpty && invitations.isEmpty)
            _emptyState(Icons.error_outline, 'Could not load invitations',
                invitationsError)
          else if (invitations.isEmpty)
            _emptyState(Icons.mail_outline, 'No pending invitations',
                'Invitations from classmates will appear here.')
          else
            ...invitations.map(_buildInvitationCard),
        ],
      ),
    );
  }

  Widget _ltRoomLine(String room) => _detailLine(Icons.meeting_room_outlined,
      'LT Room', room.isEmpty ? 'Not assigned yet' : room);

  Widget _buildInvitationCard(GroupInvitationItem inv) {
    final bool busy = respondingId == inv.invitationId;
    final bool anyBusy = respondingId != null;
    final bool accepting = busy && respondingAction == 'Accept';
    final bool rejecting = busy && respondingAction == 'Reject';

    Widget spinner(Color color) => SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2, color: color),
        );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 22,
                backgroundColor: _tint,
                child: Icon(Icons.mail_outline, color: _primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      inv.groupName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: _dark),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Invited by ${inv.invitedByName}',
                      style: const TextStyle(fontSize: 12, color: _muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _pill(inv.status, Colors.orange.shade800, Colors.orange.shade50),
            ],
          ),
          const Divider(height: 26, color: _line),
          _detailLine(Icons.person_outline, 'Tutor', inv.tutorName),
          _detailLine(Icons.menu_book_outlined, 'Course', inv.courseTitle),
          _detailLine(Icons.groups_outlined, 'Members',
              '${inv.totalMembers} of ${inv.maxStudents}'),
          for (final (i, slot) in inv.weeklyClasses.indexed) ...[
            _detailLine(
                Icons.schedule,
                inv.weeklyClasses.length > 1 ? 'Class ${i + 1}' : 'Class',
                formatSlot(slot.day, slot.time)),
            _ltRoomLine(slot.room),
          ],
          if (inv.weeklyClasses.isEmpty) _ltRoomLine(inv.ltRoomName),
          _detailLine(Icons.calendar_today_outlined, 'Received',
              _formatDate(inv.invitationDate)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: _outlinedStyle(Colors.red.shade700),
                  onPressed:
                      anyBusy ? null : () => _confirmResponse(inv, false),
                  child: rejecting
                      ? spinner(Colors.red.shade700)
                      : const Text('Reject'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: _filledStyle(),
                  onPressed:
                      anyBusy ? null : () => _confirmResponse(inv, true),
                  child: accepting
                      ? spinner(Colors.white)
                      : const Text('Accept'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CREATE GROUP TAB
  // ============================================================

  Widget _buildCreateGroup() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
      children: [
        _sectionHeader(
          'Create Study Group',
          'Choose a Non-Visiting tutor and a course you study with that tutor.',
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _tint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, color: _primary, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Only your approved Non-Visiting tutors and courses with '
                  'accepted requests are available. You will automatically '
                  'be the first member. Each group can contain up to '
                  '${limitOf('studentsPerGroup')} active students.',
                  style:
                      TextStyle(fontSize: 12.5, height: 1.5, color: _dark),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('Group Name *'),
              TextField(
                controller: nameController,
                maxLength: 100,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(fontSize: 14, color: _dark),
                decoration: InputDecoration(
                  counterText: '',
                  isDense: true,
                  hintText: 'e.g. Programming Study Group',
                  hintStyle: const TextStyle(fontSize: 14, color: _muted),
                  prefixIcon: const Icon(Icons.groups_outlined,
                      size: 20, color: _muted),
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: _inputBorder(_line),
                  enabledBorder: _inputBorder(_line),
                  focusedBorder: _inputBorder(_primary),
                ),
              ),
              const SizedBox(height: 16),
              _label('Non-Visiting Tutor *'),
              _dropdown(
                hint: tutorsLoading
                    ? 'Loading tutors...'
                    : (tutors.isEmpty
                        ? (tutorsError.isNotEmpty
                            ? 'Failed to load tutors'
                            : 'No tutors available')
                        : 'Select your tutor'),
                value: selectedTutorId,
                options: tutors,
                loading: tutorsLoading,
                enabled: !tutorsLoading && tutors.isNotEmpty,
                onChanged: onTutorChanged,
              ),
              if (selectedTutorId != null)
                TutorLeaveInfo(tutorId: selectedTutorId),
              const SizedBox(height: 16),
              _label('Course *'),
              _dropdown(
                hint: selectedTutorId == null
                    ? 'Select a tutor first'
                    : (coursesLoading
                        ? 'Loading courses...'
                        : (courses.isEmpty
                            ? 'No courses available'
                            : 'Select a course')),
                value: selectedCourseId,
                options: courses,
                loading: coursesLoading,
                enabled: selectedTutorId != null &&
                    !coursesLoading &&
                    courses.isNotEmpty,
                onChanged: (id) => setState(() => selectedCourseId = id),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: _filledStyle(),
                  onPressed: creating ? null : createGroup,
                  icon: creating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.add_circle_outline, size: 19),
                  label: const Text('Create Study Group'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
            fontSize: 12.5, fontWeight: FontWeight.w700, color: _dark),
      ),
    );
  }

  OutlineInputBorder _inputBorder(Color color) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: 1.2),
    );
  }

  Widget _dropdown({
    required String hint,
    required int? value,
    required List<_Option> options,
    required bool loading,
    required bool enabled,
    required ValueChanged<int?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      height: 48,
      decoration: BoxDecoration(
        color: enabled ? Colors.white : const Color(0xfff4f7f9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line, width: 1.2),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          isExpanded: true,
          value: value,
          dropdownColor: Colors.white,
          borderRadius: BorderRadius.circular(12),
          icon: loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: _primary),
                )
              : const Icon(Icons.keyboard_arrow_down, color: _muted),
          hint: Text(
            hint,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, color: _muted),
          ),
          style: const TextStyle(fontSize: 14, color: _dark),
          items: options
              .map(
                (o) => DropdownMenuItem<int>(
                  value: o.id,
                  child: Text(o.label, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: enabled ? onChanged : null,
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  Widget _currentTab() {
    switch (tabIndex) {
      case 1:
        return _buildInvitations();
      case 2:
        return _buildCreateGroup();
      default:
        return _buildMyGroups();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: _background,

      // DRAWER
      drawer: const StudentDrawer(),

      appBar: _buildAppBar(context, _scaffoldKey),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: _buildTabs(),
          ),
          Expanded(child: _currentTab()),
        ],
      ),
    );
  }
}

// ====================================================================
// MANAGE CLASSMATES SCREEN
// ====================================================================
//
// Shows the group summary and the students who can be invited
// (accepted request for the same tutor and course).
// Inviting a student only creates a PENDING invitation. The student
// becomes a member after accepting it in their Invitations tab.
// ====================================================================

class StudentGroupClassmates extends StatefulWidget {
  final StudyGroupItem group;

  const StudentGroupClassmates({super.key, required this.group});

  @override
  State<StudentGroupClassmates> createState() =>
      _StudentGroupClassmatesState();
}

class _StudentGroupClassmatesState extends State<StudentGroupClassmates> {
  // Drawer control
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool isLoading = true;
  String errorMessage = '';

  List<Map<String, dynamic>> students = [];

  late int totalMembers;
  late int maxStudents;
  late int remainingSlots;
  late String status;

  // Student who is being invited right now
  int? addingStudentId;

  @override
  void initState() {
    super.initState();

    totalMembers = widget.group.totalMembers;
    maxStudents = widget.group.maxStudents;
    remainingSlots = widget.group.remainingSlots;
    status = widget.group.status;

    fetchEligibleStudents();
  }

  // ============================================================
  // GET ELIGIBLE STUDENTS
  // ============================================================

  Future<void> fetchEligibleStudents({bool silent = false}) async {
    if (!mounted) return;

    final StudyGroupItem g = widget.group;

    if (g.id == 0 || g.tutorId == 0 || g.courseId == 0) {
      setState(() {
        errorMessage = 'Group details are missing (group, tutor or course id).';
        isLoading = false;
      });
      return;
    }

    if (!silent) {
      setState(() {
        isLoading = true;
        errorMessage = '';
      });
    }

    try {
      final response = await ApiClient.get(
        '/api/Student/eligible-group-students'
        '?tutorId=${g.tutorId}&courseId=${g.courseId}&studyGroupId=${g.id}',
      );

      debugPrint('Eligible Status: ${response.statusCode}');
      debugPrint('Eligible Body: ${response.body}');

      if (!mounted) return;

      if (response.statusCode == 200) {
        final dynamic data = await ApiClient.decodeJson(response);

        if (!mounted) return;

        List list = [];

        if (data is Map && data['students'] is List) {
          list = data['students'];
        }

        setState(() {
          if (data is Map) {
            totalMembers = _toInt(data['totalMembers']);
            maxStudents = _toInt(data['maxStudents']) == 0
                ? maxStudents
                : _toInt(data['maxStudents']);
            remainingSlots = _toInt(data['remainingSlots']);
          }

          students = list
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();

          isLoading = false;
          errorMessage = '';
        });
      } else {
        setState(() {
          errorMessage = _errorText(response, 'Failed to load classmates.');
          isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Eligible Error: $e');

      if (!mounted) return;

      setState(() {
        errorMessage = 'An error occurred: $e';
        isLoading = false;
      });
    }
  }

  // ============================================================
  // INVITE MEMBER  (creates a pending invitation)
  // ============================================================

  Future<void> addMember(int studentId) async {
    setState(() => addingStudentId = studentId);

    try {
      final response = await ApiClient.post(
        '/api/Student/add-study-group-member',
        {
          'studyGroupId': widget.group.id,
          'studentId': studentId,
        },
      );

      final dynamic resData = await ApiClient.decodeJson(response);

      if (!mounted) return;

      setState(() => addingStudentId = null);

      if (response.statusCode == 200 && resData is Map) {
        _showSnack(
          context,
          _str(
            resData['message'],
            'Invitation sent. Waiting for the student to respond.',
          ),
        );

        // The invited student disappears from the list
        fetchEligibleStudents(silent: true);
      } else {
        _showSnack(
          context,
          resData is Map
              ? _str(resData['message'], 'Failed to send invitation.')
              : 'Failed to send invitation.',
          error: true,
        );

        // Group may be full now, refresh the numbers
        fetchEligibleStudents(silent: true);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => addingStudentId = null);
      _showSnack(context, 'Error: $e', error: true);
    }
  }

  // ============================================================
  // SUMMARY CARD
  // ============================================================

  Widget _buildSummaryCard() {
    final double progress =
        maxStudents == 0 ? 0 : (totalMembers / maxStudents).clamp(0, 1);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.group.name,
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.w800, color: _dark),
          ),
          const SizedBox(height: 12),
          _detailLine(Icons.person_outline, 'Tutor', widget.group.tutorName),
          _detailLine(
              Icons.menu_book_outlined, 'Course', widget.group.courseName),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text('$totalMembers of $maxStudents members',
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _dark)),
              ),
              Text('$remainingSlots slots left',
                  style: const TextStyle(fontSize: 12, color: _muted)),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress.toDouble(),
              minHeight: 6,
              backgroundColor: _tint,
              valueColor: const AlwaysStoppedAnimation<Color>(_primary),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // STUDENT CARD
  // ============================================================

  Widget _buildStudentCard(Map<String, dynamic> s) {
    final int studentId = _toInt(s['studentId']);
    final String name = _str(s['fullName'], 'Student');
    final bool adding = addingStudentId == studentId;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: _tint,
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: const TextStyle(
                  color: _primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 16),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: _dark),
                ),
                const SizedBox(height: 2),
                const Text('Same tutor and course',
                    style: TextStyle(fontSize: 12, color: _muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: _filledStyle(),
            onPressed: (adding || remainingSlots <= 0 || studentId == 0)
                ? null
                : () async {
                    if (await confirmAcademic(context, 'Send Group Invitation',
                            'Do you want to send a group invitation to $name?') &&
                        mounted) {
                      await addMember(studentId);
                    }
                  },
            icon: adding
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.person_add_alt_1, size: 16),
            label: const Text('Invite'),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EMPTY / ERROR STATE
  // ============================================================

  Widget _buildMessageState(IconData icon, String title, String text) =>
      _emptyState(icon, title, text);

  Widget _buildStudentsSection() {
    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 60),
        child: Center(child: CircularProgressIndicator(color: _primary)),
      );
    }

    if (errorMessage.isNotEmpty && students.isEmpty) {
      return _buildMessageState(
        Icons.error_outline,
        'Something went wrong',
        errorMessage,
      );
    }

    if (students.isEmpty) {
      if (remainingSlots <= 0 || status.toLowerCase() == 'full') {
        return _buildMessageState(
          Icons.group,
          'Group is Full',
          'This group already has the maximum number of members.',
        );
      }

      return _buildMessageState(
        Icons.person_search,
        'No Eligible Classmates',
        'No other eligible students are available for this tutor and '
            'course right now.',
      );
    }

    return Column(
      children: students.map(_buildStudentCard).toList(),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: _background,

      // DRAWER
      drawer: const StudentDrawer(),

      appBar: _buildAppBar(context, _scaffoldKey),
      body: RefreshIndicator(
        color: _primary,
        onRefresh: fetchEligibleStudents,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
          children: [
            _buildSummaryCard(),

            const SizedBox(height: 22),

            _sectionHeader(
              'Eligible Classmates',
              'Students with an accepted request for this same tutor and '
                  'course. They join after accepting your invitation.',
              action: IconButton.filledTonal(
                tooltip: 'Refresh',
                style: IconButton.styleFrom(backgroundColor: _tint),
                onPressed: () => fetchEligibleStudents(),
                icon: const Icon(Icons.refresh, color: _primary),
              ),
            ),

            const SizedBox(height: 14),

            _buildStudentsSection(),
          ],
        ),
      ),
    );
  }
}
