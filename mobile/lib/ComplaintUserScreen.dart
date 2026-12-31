
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/auth_store.dart';

const Color _primary = Color(0xFF1E8E7E);
const Color _background = Color(0xFFF4F4F4);

const List<String> complaintReasons = [
  'Misbehavior / Misconduct',
  'Unprofessional Behavior',
  'Payment Issues',
  'Attendance Issues',
  'Harassment / Inappropriate Behavior',
  'Violation of Terms and Conditions',
  'Communication Issues',
  'Other',
];

const List<String> _statuses = ['Pending', 'UnderReview', 'Resolved', 'Rejected'];
const List<String> _roles = ['Student', 'Tutor', 'Parent'];

// ============================================================
// SHARED HELPERS
// ============================================================

Map<String, dynamic> _decode(String body) {
  try {
    return Map<String, dynamic>.from(jsonDecode(body));
  } catch (_) {
    return {};
  }
}

void _showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: error ? Colors.red : _primary,
    ),
  );
}

String _statusLabel(String status) =>
    status == 'UnderReview' ? 'Under Review' : status;

Color _statusColor(String status) {
  switch (status.toLowerCase()) {
    case 'resolved':
      return Colors.green;
    case 'rejected':
      return Colors.red;
    case 'underreview':
      return Colors.orange;
    default:
      return Colors.blue;
  }
}

Widget _statusBadge(String status) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: _statusColor(status).withOpacity(0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      _statusLabel(status),
      style: TextStyle(
        color: _statusColor(status),
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
    ),
  );
}

/// The API sends UTC times without a zone.
String _formatDateTime(dynamic value) {
  var text = value?.toString() ?? '';
  if (text.contains('T') && !RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(text)) {
    text = '${text}Z';
  }
  final date = DateTime.tryParse(text)?.toLocal();
  if (date == null) return 'N/A';
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  return '${date.day}/${date.month}/${date.year}, '
      '$hour:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
}

/// A class date has no time, so it is not moved between zones.
String _formatClassDate(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  return date == null ? 'No fixed date' : '${date.day}/${date.month}/${date.year}';
}

/// [side] is "complainant" or "accused". A parent account is only named
/// "Parent", so it is shown by the child.
String _partyName(Map complaint, String side) {
  if (complaint['${side}_user_id'] == null) return 'Admin';
  final student = complaint['student_name'];
  if (complaint['${side}_role'] == 'Parent' && student != null) {
    return 'Parent of $student';
  }
  return '${complaint['${side}_name'] ?? 'N/A'}';
}

bool _involvesParent(Map complaint) =>
    complaint['complainant_role'] == 'Parent' ||
    complaint['accused_role'] == 'Parent';

InputDecoration _inputDecoration(String label, {String? hint}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: _primary, width: 1.5),
    ),
  );
}

Widget _sectionTitle(String title) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10, top: 16),
    child: Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.bold,
        color: Color(0xFF333333),
      ),
    ),
  );
}

/// Keeps the content readable on wide screens.
Widget _limitWidth(Widget child) => Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: child,
      ),
    );

/// The related class choice. [required] removes the "no class" option.
Widget _classDropdown({
  required List<dynamic> requests,
  required int? value,
  required bool required,
  required ValueChanged<int?> onChanged,
}) {
  return DropdownButtonFormField<int?>(
    value: value,
    isExpanded: true,
    decoration: _inputDecoration(
      required ? 'Select Related Class' : 'Select Related Class (Optional)',
    ),
    items: [
      if (!required)
        const DropdownMenuItem<int?>(
          value: null,
          child: Text('General Complaint / No Specific Class'),
        ),
      ...requests.map((request) {
        final course = request['course_name'] ?? 'Course';
        return DropdownMenuItem<int?>(
          value: request['request_id'] as int,
          child: Text(
            '$course - ${_formatClassDate(request['class_date'])}',
            overflow: TextOverflow.ellipsis,
          ),
        );
      }),
    ],
    onChanged: onChanged,
  );
}

/// Asks first, then deletes. True when the complaint was removed.
Future<bool> _confirmDelete(BuildContext context, int complaintId) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Delete complaint?'),
      content: Text(
        'Complaint #$complaintId will be removed from your list and from the '
        'other person. Admin keeps a record of it. This cannot be undone.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;

  final response = await ApiClient.delete('/api/Complaint/$complaintId');
  if (!context.mounted) return false;

  final body = _decode(response.body);
  final ok = response.statusCode == 200;
  _showMessage(
    context,
    body['message'] ?? (ok ? 'Complaint deleted.' : 'Unable to delete.'),
    error: !ok,
  );
  return ok;
}

// ============================================================
// COMPLAINT DASHBOARD
// ============================================================

class ComplaintUserScreen extends StatefulWidget {
  const ComplaintUserScreen({super.key, this.isParent = false});

  /// Changes the wording for a parent, who complains about a child's tutor.
  final bool isParent;

  @override
  State<ComplaintUserScreen> createState() =>
      _ComplaintUserScreenState();
}

class _ComplaintUserScreenState extends State<ComplaintUserScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  bool loading = true;
  bool submitting = false;

  List<dynamic> submitted = [];
  List<dynamic> received = [];
  List<dynamic> children = [];
  List<dynamic> eligiblePeople = [];

  int? selectedUserId;
  int? selectedRequestId;

  String? selectedReason;

  final TextEditingController otherReasonController =
      TextEditingController();

  final TextEditingController descriptionController =
      TextEditingController();

  String get _otherRole => AuthStore.instance.role?.toLowerCase() == 'tutor'
      ? 'student or parent'
      : 'tutor';

  Map<String, dynamic>? get _selectedPerson {
    for (final person in eligiblePeople) {
      if (person['user_id'] == selectedUserId) {
        return Map<String, dynamic>.from(person);
      }
    }
    return null;
  }

  /// A parent has no class of their own, so the class says which child is meant.
  bool get _classRequired =>
      widget.isParent || _selectedPerson?['role'] == 'Parent';

  @override
  void initState() {
    super.initState();

    _tabController =
        TabController(length: widget.isParent ? 4 : 3, vsync: this);
    loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    otherReasonController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  void showMessage(String message, {bool error = false}) {
    if (mounted) _showMessage(context, message, error: error);
  }

  Future<void> loadData() async {
    if (mounted) setState(() => loading = true);

    try {
      await Future.wait([
        loadEligiblePeople(),
        loadLists(),
      ]);
    } catch (e) {
      showMessage('Unable to load complaints: $e', error: true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<List<dynamic>> _load(String path) async {
    final response = await ApiClient.get(path);
    final body = _decode(response.body);

    if (response.statusCode == 200 && body['success'] == true) {
      return List<dynamic>.from(body['data'] ?? []);
    }
    throw Exception(body['message'] ?? 'Unable to load complaints');
  }

  Future<void> loadEligiblePeople() async {
    eligiblePeople = await _load('/api/Complaint/eligible-people');
  }

  Future<void> loadLists() async {
    final results = await Future.wait([
      _load('/api/Complaint/my'),
      _load('/api/Complaint/received'),
      if (widget.isParent) _load('/api/Complaint/children'),
    ]);
    submitted = results[0];
    received = results[1];
    if (widget.isParent) children = results[2];
  }

  /// Reloads the lists after a change, without blanking the screen.
  Future<void> refreshLists() async {
    try {
      await loadLists();
      if (mounted) setState(() {});
    } catch (e) {
      showMessage('Unable to load complaints: $e', error: true);
    }
  }

  Future<void> submitComplaint() async {
    if (selectedUserId == null) {
      showMessage('Please select who the complaint is about.', error: true);
      return;
    }

    if (_classRequired && selectedRequestId == null) {
      showMessage('Please select the class this complaint is about.', error: true);
      return;
    }

    if (selectedReason == null) {
      showMessage('Choose a complaint reason to continue.', error: true);
      return;
    }

    if (selectedReason == 'Other' &&
        otherReasonController.text.trim().isEmpty) {
      showMessage('Please specify the complaint reason.', error: true);
      return;
    }

    if (descriptionController.text.trim().length < 10) {
      showMessage(
        'Description must contain at least 10 characters.',
        error: true,
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Submit complaint?'),
        content: const Text(
          'Admin will review your complaint. The person it is about can also '
          'see it, including your name and description. Submitting does not '
          'automatically penalize them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Review'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || submitting) return;

    setState(() => submitting = true);

    try {
      final response = await ApiClient.post('/api/Complaint', {
        'accused_user_id': selectedUserId,
        'related_request_id': selectedRequestId,
        'complaint_reason': selectedReason,
        'other_reason': selectedReason == 'Other'
            ? otherReasonController.text.trim()
            : null,
        'complaint_description': descriptionController.text.trim(),
      });

      final body = _decode(response.body);
      final ok = (response.statusCode == 200 || response.statusCode == 201) &&
          body['success'] == true;

      if (!ok) {
        showMessage(
          body['message'] ?? 'Failed to submit complaint.',
          error: true,
        );
        return;
      }

      descriptionController.clear();
      otherReasonController.clear();
      selectedUserId = null;
      selectedRequestId = null;
      selectedReason = null;

      await refreshLists();
      if (!mounted) return;

      _tabController.animateTo(1);
      showMessage(body['message'] ?? 'Complaint submitted successfully.');
    } catch (e) {
      showMessage('Error submitting complaint: $e', error: true);
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Widget buildSubmitForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Icon(Icons.report_problem_outlined,
                    color: _primary, size: 30),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Submit a Complaint',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _primary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          Text(
            'Submit a complaint about a $_otherRole '
            '${widget.isParent ? 'who has taught your child' : 'you have studied or worked with'}. '
            'Admin will review it; submitting does not automatically penalize anyone.',
            style: const TextStyle(color: Colors.black54),
          ),
          _sectionTitle('Who is it about?'),

          DropdownButtonFormField<int>(
            value: selectedUserId,
            isExpanded: true,
            decoration: _inputDecoration('Select Person'),
            items: eligiblePeople.map<DropdownMenuItem<int>>((person) {
              final name = person['full_name'] ?? 'Unknown';
              final role = person['role'] ?? '';

              return DropdownMenuItem<int>(
                value: person['user_id'] as int,
                child: Text('$name ($role)', overflow: TextOverflow.ellipsis),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                selectedUserId = value;
                selectedRequestId = null;
              });
            },
          ),
          if (eligiblePeople.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'No eligible ${_otherRole.toLowerCase()} was found from your existing or previous classes.',
                style: const TextStyle(color: Colors.black54),
              ),
            ),

          if (_selectedPerson != null) ...[
            _sectionTitle('Related Class / Course'),
            _classDropdown(
              requests:
                  List<dynamic>.from(_selectedPerson!['requests'] ?? []),
              value: selectedRequestId,
              required: _classRequired,
              onChanged: (value) => setState(() => selectedRequestId = value),
            ),
          ],

          _sectionTitle('Complaint Reason'),

          DropdownButtonFormField<String>(
            value: selectedReason,
            isExpanded: true,
            decoration: _inputDecoration('Select Reason'),
            hint: const Text('Choose a reason...'),
            items: complaintReasons.map((reason) {
              return DropdownMenuItem(
                value: reason,
                child: Text(reason),
              );
            }).toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  selectedReason = value;
                  if (value != 'Other') {
                    otherReasonController.clear();
                  }
                });
              }
            },
          ),

          if (selectedReason == 'Other') ...[
            _sectionTitle('Specify Other Reason'),
            TextField(
              controller: otherReasonController,
              maxLength: 200,
              decoration: _inputDecoration(
                'Other Reason',
                hint: 'Enter your complaint reason',
              ),
            ),
          ],

          _sectionTitle('Complaint Description'),

          TextField(
            controller: descriptionController,
            maxLines: 5,
            maxLength: 4000,
            decoration: _inputDecoration(
              'Description',
              hint: 'Explain your complaint in detail...',
            ).copyWith(helperText: 'At least 10 characters'),
          ),

          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: submitting ? null : submitComplaint,
              icon: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send),
              label: Text(
                submitting ? 'Submitting...' : 'Submit Complaint',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          const SizedBox(height: 25),
        ],
      ),
    );
  }

  Widget _list(
    String name,
    List<dynamic> complaints,
    List<String> roleSides,
    String emptyMessage,
  ) {
    return _ComplaintList(
      key: PageStorageKey(name),
      complaints: complaints,
      roleSides: roleSides,
      emptyMessage: emptyMessage,
      onChanged: refreshLists,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text(
          'Complaint Management',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: _primary,
        iconTheme: const IconThemeData(color: Colors.white),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          tabs: [
            const Tab(text: 'Submit'),
            const Tab(text: 'Submitted'),
            const Tab(text: 'Received'),
            if (widget.isParent) const Tab(text: 'Children'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: loadData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: _primary))
          : TabBarView(
              controller: _tabController,
              children: [
                _limitWidth(buildSubmitForm()),
                // The role filter looks at the other person in each list.
                _list('submitted', submitted, const ['accused'],
                    'You have not submitted any complaints yet.'),
                _list('received', received, const ['complainant'],
                    'No complaints have been submitted against you.'),
                if (widget.isParent)
                  _list('children', children,
                      const ['complainant', 'accused'],
                      'No complaints involve your children.'),
              ],
            ),
    );
  }
}

// ============================================================
// COMPLAINT LIST WITH FILTERS
// ============================================================

class _ComplaintList extends StatefulWidget {
  const _ComplaintList({
    super.key,
    required this.complaints,
    required this.roleSides,
    required this.emptyMessage,
    required this.onChanged,
  });

  final List<dynamic> complaints;
  final List<String> roleSides;
  final String emptyMessage;
  final Future<void> Function() onChanged;

  @override
  State<_ComplaintList> createState() => _ComplaintListState();
}

class _ComplaintListState extends State<_ComplaintList>
    with AutomaticKeepAliveClientMixin {
  String? status;
  String? role;

  @override
  bool get wantKeepAlive => true;

  Widget _filter(
    String label,
    String? value,
    List<String> options,
    ValueChanged<String?> onChanged,
  ) {
    return Expanded(
      child: DropdownButtonFormField<String?>(
        value: value,
        isExpanded: true,
        decoration: _inputDecoration(label),
        items: [
          const DropdownMenuItem<String?>(value: null, child: Text('All')),
          ...options.map((o) => DropdownMenuItem<String?>(
                value: o,
                child: Text(_statusLabel(o), overflow: TextOverflow.ellipsis),
              )),
        ],
        onChanged: onChanged,
      ),
    );
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    await widget.onChanged();
  }

  /// How many complaints of this list are in each status.
  Widget _summary() => Row(
        children: [
          for (final s in _statuses)
            Expanded(
              child: Column(
                key: ValueKey('count-$s'),
                children: [
                  Text(
                    '${widget.complaints.where((c) => c['status'] == s).length}',
                    style: TextStyle(
                      color: _statusColor(s),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    s == 'UnderReview' ? 'Review' : s,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
        ],
      );

  Widget _card(Map<String, dynamic> c) {
    final id = c['complaint_id'] as int;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Complaint #$id',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                _statusBadge(c['status'] ?? 'Pending'),
              ],
            ),
            const SizedBox(height: 12),
            Text('By: ${_partyName(c, 'complainant')} '
                '(${c['complainant_role'] ?? ''})'),
            const SizedBox(height: 4),
            Text('Against: ${_partyName(c, 'accused')} '
                '(${c['accused_role'] ?? 'Admin'})'),
            if (_involvesParent(c) && c['student_name'] != null) ...[
              const SizedBox(height: 4),
              Text('Student: ${c['student_name']}'),
            ],
            const SizedBox(height: 4),
            Text('Reason: ${c['other_reason'] ?? c['complaint_reason'] ?? 'N/A'}'),
            const SizedBox(height: 4),
            Text(
              '${c['complaint_description'] ?? ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 6),
            Text(
              'Date: ${_formatDateTime(c['created_at'])}',
              style: const TextStyle(color: Colors.grey),
            ),
            const Divider(),
            Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () =>
                      _open(UserComplaintDetailsScreen(complaintId: id)),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('View Details'),
                ),
                if (c['can_edit'] == true)
                  TextButton.icon(
                    onPressed: () => _open(EditComplaintScreen(complaint: c)),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit'),
                  ),
                if (c['can_delete'] == true)
                  TextButton.icon(
                    onPressed: () async {
                      if (await _confirmDelete(context, id)) {
                        await widget.onChanged();
                      }
                    },
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Delete'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final visible = widget.complaints
        .map((c) => Map<String, dynamic>.from(c))
        .where((c) =>
            (status == null || c['status'] == status) &&
            (role == null ||
                widget.roleSides.any((side) => c['${side}_role'] == role)))
        .toList();

    return _limitWidth(
      RefreshIndicator(
        color: _primary,
        onRefresh: widget.onChanged,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            _summary(),
            const SizedBox(height: 10),
            Row(
              children: [
                _filter('Status', status, _statuses,
                    (v) => setState(() => status = v)),
                const SizedBox(width: 10),
                _filter(
                    'Role', role, _roles, (v) => setState(() => role = v)),
              ],
            ),
            const SizedBox(height: 14),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Column(
                  children: [
                    const Icon(Icons.inbox_outlined,
                        size: 65, color: Colors.grey),
                    const SizedBox(height: 12),
                    Text(
                      widget.complaints.isEmpty
                          ? widget.emptyMessage
                          : 'No complaints match these filters.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ...visible.map(_card),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// EDIT COMPLAINT
// ============================================================

class EditComplaintScreen extends StatefulWidget {
  const EditComplaintScreen({super.key, required this.complaint});

  final Map<String, dynamic> complaint;

  @override
  State<EditComplaintScreen> createState() => _EditComplaintScreenState();
}

class _EditComplaintScreenState extends State<EditComplaintScreen> {
  late String? reason = widget.complaint['complaint_reason'];
  late int? requestId = widget.complaint['related_request_id'];
  late final otherReason = TextEditingController(
      text: widget.complaint['other_reason']?.toString() ?? '');
  late final description = TextEditingController(
      text: widget.complaint['complaint_description']?.toString() ?? '');

  List<dynamic> requests = [];
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  @override
  void dispose() {
    otherReason.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> _loadClasses() async {
    final response = await ApiClient.get('/api/Complaint/eligible-people');
    if (!mounted) return;

    final body = _decode(response.body);
    for (final person in List<dynamic>.from(body['data'] ?? [])) {
      if (person['user_id'] == widget.complaint['accused_user_id']) {
        requests = List<dynamic>.from(person['requests'] ?? []);
      }
    }
    // A class that can no longer be chosen has to be picked again.
    if (!requests.any((r) => r['request_id'] == requestId)) requestId = null;

    setState(() => loading = false);
    if (response.statusCode != 200) {
      _showMessage(context, body['message'] ?? 'Unable to load classes.',
          error: true);
    }
  }

  Future<void> _save() async {
    String? problem;
    if (_involvesParent(widget.complaint) && requestId == null) {
      problem = 'Please select the class this complaint is about.';
    } else if (reason == 'Other' && otherReason.text.trim().isEmpty) {
      problem = 'Please specify the complaint reason.';
    } else if (description.text.trim().length < 10) {
      problem = 'Description must contain at least 10 characters.';
    }
    if (problem != null) {
      _showMessage(context, problem, error: true);
      return;
    }

    setState(() => saving = true);
    final response = await ApiClient.put(
      '/api/Complaint/${widget.complaint['complaint_id']}',
      {
        'related_request_id': requestId,
        'complaint_reason': reason,
        'other_reason': reason == 'Other' ? otherReason.text.trim() : null,
        'complaint_description': description.text.trim(),
      },
    );
    if (!mounted) return;
    setState(() => saving = false);

    final body = _decode(response.body);
    if (response.statusCode != 200) {
      _showMessage(context, body['message'] ?? 'Unable to update complaint.',
          error: true);
      return;
    }
    _showMessage(context, body['message'] ?? 'Complaint updated.');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Edit Complaint',
            style: TextStyle(color: Colors.white)),
        backgroundColor: _primary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: _primary))
          : _limitWidth(
              SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Complaint #${widget.complaint['complaint_id']} against '
                      '${_partyName(widget.complaint, 'accused')}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    _sectionTitle('Related Class / Course'),
                    _classDropdown(
                      requests: requests,
                      value: requestId,
                      required: _involvesParent(widget.complaint),
                      onChanged: (v) => setState(() => requestId = v),
                    ),
                    _sectionTitle('Complaint Reason'),
                    DropdownButtonFormField<String>(
                      value: reason,
                      isExpanded: true,
                      decoration: _inputDecoration('Select Reason'),
                      items: complaintReasons
                          .map((r) =>
                              DropdownMenuItem(value: r, child: Text(r)))
                          .toList(),
                      onChanged: (v) => setState(() => reason = v),
                    ),
                    if (reason == 'Other') ...[
                      _sectionTitle('Specify Other Reason'),
                      TextField(
                        controller: otherReason,
                        maxLength: 200,
                        decoration: _inputDecoration('Other Reason'),
                      ),
                    ],
                    _sectionTitle('Complaint Description'),
                    TextField(
                      controller: description,
                      maxLines: 5,
                      maxLength: 4000,
                      decoration: _inputDecoration('Description'),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: saving ? null : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primary,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(saving ? 'Saving...' : 'Save Changes'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

// ============================================================
// USER COMPLAINT DETAILS
// ============================================================

class UserComplaintDetailsScreen extends StatefulWidget {
  final int complaintId;

  const UserComplaintDetailsScreen({
    super.key,
    required this.complaintId,
  });

  @override
  State<UserComplaintDetailsScreen> createState() =>
      _UserComplaintDetailsScreenState();
}

class _UserComplaintDetailsScreenState
    extends State<UserComplaintDetailsScreen> {
  bool loading = true;

  Map<String, dynamic> complaint = {};
  List<dynamic> history = [];

  @override
  void initState() {
    super.initState();
    loadDetails();
  }

  Future<void> loadDetails() async {
    final response = await ApiClient.get(
      '/api/Complaint/my/${widget.complaintId}',
    );
    if (!mounted) return;

    final body = _decode(response.body);
    if (response.statusCode == 200 && body['success'] == true) {
      complaint = Map<String, dynamic>.from(body['complaint'] ?? {});
      history = List<dynamic>.from(body['history'] ?? []);
    } else {
      _showMessage(context, body['message'] ?? 'Unable to load details',
          error: true);
    }
    setState(() => loading = false);
  }

  Widget infoTile(String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ],
      ),
    );
  }

  Widget _section(List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          text,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
      );

  Widget _actions() {
    return Wrap(
      spacing: 10,
      children: [
        if (complaint['can_edit'] == true)
          OutlinedButton.icon(
            onPressed: () async {
              final saved = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => EditComplaintScreen(complaint: complaint),
                ),
              );
              if (saved == true) await loadDetails();
            },
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit Complaint'),
          ),
        if (complaint['can_delete'] == true)
          OutlinedButton.icon(
            onPressed: () async {
              if (await _confirmDelete(context, widget.complaintId) &&
                  mounted) {
                Navigator.pop(context);
              }
            },
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete Complaint'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = complaint['status']?.toString() ?? 'Pending';

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text(
          'Complaint Details',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: _primary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: _primary))
          : complaint.isEmpty
              ? const Center(child: Text('Complaint not found'))
              : _limitWidth(
                  RefreshIndicator(
                    onRefresh: loadDetails,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _section([
                          Row(
                            children: [
                              Expanded(
                                child: _heading(
                                    'Complaint #${complaint['complaint_id']}'),
                              ),
                              _statusBadge(status),
                            ],
                          ),
                          const Divider(height: 25),
                          infoTile('Complainant',
                              _partyName(complaint, 'complainant')),
                          infoTile('Complainant Role',
                              '${complaint['complainant_role'] ?? 'N/A'}'),
                          infoTile(
                            'Against',
                            '${_partyName(complaint, 'accused')} '
                                '(${complaint['accused_role'] ?? 'Admin'})',
                          ),
                          if (_involvesParent(complaint))
                            infoTile('Related Student',
                                '${complaint['student_name'] ?? 'Not recorded'}'),
                          infoTile('Complaint Reason',
                              '${complaint['complaint_reason'] ?? 'N/A'}'),
                          if (complaint['other_reason'] != null)
                            infoTile(
                                'Other Reason', '${complaint['other_reason']}'),
                          infoTile('Description',
                              '${complaint['complaint_description'] ?? 'N/A'}'),
                          infoTile('Related Course',
                              '${complaint['course_name'] ?? 'General Complaint'}'),
                          if (complaint['related_request_id'] != null)
                            infoTile(
                              'Related Class',
                              [
                                _formatClassDate(complaint['class_date']),
                                complaint['class_day'],
                                complaint['class_time'],
                              ].where((v) => v != null).join(' · '),
                            ),
                          infoTile('Submitted On',
                              _formatDateTime(complaint['created_at'])),
                          infoTile('Last Updated',
                              _formatDateTime(complaint['updated_at'])),
                          if (complaint['resolved_at'] != null)
                            infoTile('Resolved On',
                                _formatDateTime(complaint['resolved_at'])),
                          _actions(),
                        ]),
                        _section([
                          _heading('Admin Response'),
                          Text(
                            complaint['admin_response'] ??
                                'Admin has not responded yet.',
                            style: const TextStyle(fontSize: 14),
                          ),
                          if (complaint['reviewed_by_name'] != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              'Reviewed by: ${complaint['reviewed_by_name']}',
                              style: const TextStyle(color: Colors.grey),
                            ),
                          ],
                        ]),
                        _section([
                          _heading('Complaint History'),
                          if (history.isEmpty)
                            const Text('No history available.'),
                          ...history.map((item) {
                            final step =
                                item['new_status']?.toString() ?? 'Pending';
                            final edited = item['previous_status'] == step &&
                                item['changed_by_role'] != 'Admin';

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 18),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.circle,
                                      size: 12, color: _statusColor(step)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          edited
                                              ? 'Edited'
                                              : _statusLabel(step),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${item['changed_by_name'] ?? 'User'} (${item['changed_by_role'] ?? ''})',
                                          style: const TextStyle(
                                              color: Colors.grey),
                                        ),
                                        Text(
                                          _formatDateTime(item['created_at']),
                                          style: const TextStyle(
                                              color: Colors.grey, fontSize: 12),
                                        ),
                                        if (item['admin_response'] != null)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 6),
                                            child:
                                                Text(item['admin_response']),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ]),
                      ],
                    ),
                  ),
                ),
    );
  }
}
