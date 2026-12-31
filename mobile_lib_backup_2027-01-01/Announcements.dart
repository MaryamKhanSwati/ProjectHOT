import 'package:flutter/material.dart';
import 'package:house_of_tutor/AcademicWidgets.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/ScheduleUi.dart';
import 'package:house_of_tutor/services/academic_service.dart';

const Map<String, String> _audiences = {
  'All': 'Everyone',
  'Student': 'Students',
  'Tutor': 'Tutors',
  'Parent': 'Parents',
};

const Color _teal = Color(0xFF168779);
const Color _tealDark = Color(0xFF0F665B);
const Color _tealSoft = Color(0xFFE3F4F1);
const Color _tealBorder = Color(0xFFB4DFD7);
const Color _line = Color(0xFFE2ECE9);
const Color _text = Color(0xFF17312E);
const Color _secondary = Color(0xFF546864);
const Color _muted = Color(0xFF7B8D89);

Future<List<Map<String, dynamic>>> _loadAnnouncements() async =>
    rows(await AcademicService.get('/api/Announcement'));

/// Badge label, text colour and background of an announcement's audience.
(String, Color, Color)? _audienceMeta(String audience, bool isParent) =>
    switch (audience.trim().toLowerCase()) {
      '' => null,
      'student' => (
          isParent ? 'For students' : 'Students',
          const Color(0xFF0369A1),
          const Color(0xFFE0F2FE)
        ),
      'tutor' => ('Tutors', const Color(0xFF6D28D9), const Color(0xFFEDE9FE)),
      _ => (audience, _tealDark, _tealSoft),
    };

/// All announcements for the logged-in role. The admin writes them; everyone
/// else reads and searches the ones the API returns for them.
class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen(
      {super.key, this.canEdit = false, this.isParent = false});

  final bool canEdit;
  final bool isParent;

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  final _page = GlobalKey<SchedulePageState<List<Map<String, dynamic>>>>();
  final _title = TextEditingController();
  final _message = TextEditingController();
  final _search = TextEditingController();
  String _audience = 'All';
  Object? _editingId;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    _search.dispose();
    super.dispose();
  }

  void _fill([Map<String, dynamic>? item]) => setState(() {
        _editingId = item?['announcementId'];
        _title.text = '${item?['title'] ?? ''}';
        _message.text = '${item?['message'] ?? ''}';
        _audience = '${item?['audience'] ?? 'All'}';
      });

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _message.text.trim().isEmpty) {
      await scheduleAlert(context, 'Required', 'Enter a title and a message.');
      return;
    }
    setState(() => _saving = true);
    final body = {
      'title': _title.text,
      'message': _message.text,
      'audience': _audience,
    };
    try {
      await (_editingId == null
          ? AcademicService.post('/api/Announcement', body)
          : AcademicService.put('/api/Announcement/$_editingId', body));
      if (!mounted) return;
      _fill();
      _page.currentState?.reload();
    } catch (error) {
      if (mounted) {
        await scheduleAlert(context, 'Not saved', error.toString());
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final confirmed = await scheduleConfirm(
        context, 'Delete announcement?', '${item['title']}',
        confirm: 'Delete', danger: true);
    if (!confirmed || !mounted) return;
    try {
      await AcademicService.delete(
          '/api/Announcement/${item['announcementId']}');
      if (!mounted) return;
      if (_editingId == item['announcementId']) _fill();
      _page.currentState?.reload();
    } catch (error) {
      if (mounted) {
        await scheduleAlert(context, 'Not deleted', error.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      SchedulePage<List<Map<String, dynamic>>>(
        key: _page,
        title: 'Announcements',
        load: _loadAnnouncements,
        builder: (context, items) =>
            widget.canEdit ? _adminView(items) : _readerView(items),
      );

  // ------------------------------------------------------------------
  // ADMIN
  // ------------------------------------------------------------------

  Widget _input(String label, TextEditingController controller, int max,
          {bool multiline = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: scheduleText)),
            const SizedBox(height: 4),
            TextField(
              controller: controller,
              maxLength: max,
              minLines: multiline ? 3 : 1,
              maxLines: multiline ? 6 : 1,
              style: const TextStyle(color: scheduleText, fontSize: 14),
              decoration: InputDecoration(
                counterText: '',
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: scheduleBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: schedulePrimary),
                ),
              ),
            ),
          ],
        ),
      );

  List<Widget> _adminView(List<Map<String, dynamic>> items) => [
        ScheduleCard(children: [
          ScheduleTitle(
              _editingId == null ? 'New announcement' : 'Edit announcement'),
          const SizedBox(height: 8),
          _input('Title', _title, 100),
          _input('Message', _message, 1000, multiline: true),
          ScheduleDropdown(
            label: 'Who should see it',
            placeholder: 'Everyone',
            options: _audiences.values.toList(),
            value: _audiences[_audience] ?? _audience,
            onChanged: (label) => setState(() => _audience =
                _audiences.entries.firstWhere((a) => a.value == label).key),
          ),
          ScheduleButton(
            title: _editingId == null ? 'Post' : 'Save changes',
            busy: _saving,
            onPressed: _save,
          ),
          if (_editingId != null)
            ScheduleButton(title: 'Cancel', outline: true, onPressed: _fill),
        ]),
        const ScheduleSection('Posted'),
        if (items.isEmpty) const ScheduleEmpty('No announcements yet.'),
        for (final item in items)
          ScheduleCard(children: [
            ScheduleTitle('${item['title']}'),
            ScheduleSub('${niceDate('${item['createdDate'] ?? ''}')} · '
                '${_audiences[item['audience']] ?? item['audience']}'),
            ScheduleSection('${item['message']}'),
            Row(children: [
              Expanded(
                child: ScheduleButton(
                    title: 'Edit', outline: true, onPressed: () => _fill(item)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ScheduleButton(
                    title: 'Delete',
                    outline: true,
                    danger: true,
                    onPressed: () => _delete(item)),
              ),
            ]),
          ]),
      ];

  // ------------------------------------------------------------------
  // STUDENT, TUTOR, PARENT
  // ------------------------------------------------------------------

  List<Widget> _readerView(List<Map<String, dynamic>> items) {
    final query = _search.text.trim();
    final needle = query.toLowerCase();
    bool matches(Object? value) =>
        '${value ?? ''}'.toLowerCase().contains(needle);
    final visible = needle.isEmpty
        ? items
        : items
            .where((a) => matches(a['title']) || matches(a['message']))
            .toList();

    return [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (items.isNotEmpty) _toolbar(query, visible.length),
              if (items.isEmpty)
                _emptyCard(
                  icon: '📢',
                  title: 'No announcements yet',
                  note:
                      'Updates and important notices will appear here as soon as they are posted.',
                )
              else if (visible.isEmpty)
                _emptyCard(
                  title: 'No matching announcements',
                  note: 'Try a different keyword or clear your search filter.',
                  action: FilledButton(
                    onPressed: () => setState(_search.clear),
                    style: FilledButton.styleFrom(
                      backgroundColor: _teal,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Clear Search'),
                  ),
                )
              else
                for (var i = 0; i < visible.length; i++)
                  _readerCard(visible[i], latest: i == 0 && needle.isEmpty),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _toolbar(String query, int count) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _line),
              ),
              child: Row(children: [
                const Text('⌕', style: TextStyle(fontSize: 18, color: _muted)),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(fontSize: 14, color: _text),
                    decoration: const InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: 'Search announcements…',
                      hintStyle: TextStyle(color: _muted),
                    ),
                  ),
                ),
                if (_search.text.isNotEmpty)
                  InkWell(
                    onTap: () => setState(_search.clear),
                    child: const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(Icons.close,
                          size: 15, color: _muted, semanticLabel: 'Clear search'),
                    ),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
              child: Text(
                '$count ${count == 1 ? 'announcement' : 'announcements'}'
                '${query.isEmpty ? '' : ' matching “$query”'}',
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: _muted),
              ),
            ),
          ],
        ),
      );

  Widget _emptyCard({
    String? icon,
    required String title,
    required String note,
    Widget? action,
  }) =>
      Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _line),
        ),
        child: Column(children: [
          if (icon != null) ...[
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                  color: _tealSoft, shape: BoxShape.circle),
              child: Text(icon, style: const TextStyle(fontSize: 24)),
            ),
            const SizedBox(height: 12),
          ],
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: _text)),
          const SizedBox(height: 6),
          Text(note,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 13, height: 1.45, color: _muted)),
          if (action != null) ...[const SizedBox(height: 16), action],
        ]),
      );

  Widget _readerCard(Map<String, dynamic> a, {required bool latest}) {
    final meta = _audienceMeta('${a['audience'] ?? ''}', widget.isParent);
    final title = '${a['title'] ?? ''}';
    final message = '${a['message'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0A0F2925), blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line),
      ),
      child: Stack(children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 4,
          child: ColoredBox(color: latest ? _teal : _tealBorder),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(19, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(spacing: 8, runSpacing: 4, children: [
                          Text(niceDate('${a['createdDate'] ?? ''}'),
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _muted)),
                          if (latest)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: _tealSoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('LATEST',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                      color: _tealDark)),
                            ),
                        ]),
                        const SizedBox(height: 4),
                        Text(title.isEmpty ? 'Announcement' : title,
                            style: const TextStyle(
                                fontSize: 16.5,
                                height: 1.33,
                                fontWeight: FontWeight.w800,
                                color: _text)),
                      ],
                    ),
                  ),
                  if (meta != null) ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: meta.$3,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(meta.$1,
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: meta.$2)),
                    ),
                  ],
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: ColoredBox(color: _line, child: SizedBox(height: 1)),
              ),
              Text(message.isEmpty ? 'No additional details provided.' : message,
                  style: const TextStyle(
                      fontSize: 14, height: 1.5, color: _secondary)),
            ],
          ),
        ),
      ]),
    );
  }
}

/// The two newest announcements on a home screen. Takes no space when there are none.
class AnnouncementStrip extends StatefulWidget {
  const AnnouncementStrip(
      {super.key,
      this.padding = const EdgeInsets.only(bottom: 16),
      this.isParent = false});

  final EdgeInsets padding;
  final bool isParent;

  @override
  State<AnnouncementStrip> createState() => _AnnouncementStripState();
}

class _AnnouncementStripState extends State<AnnouncementStrip> {
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await _loadAnnouncements();
      if (mounted) setState(() => _items = items);
    } catch (_) {
      // The home screen still works without announcements.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: widget.padding,
      child: Material(
        color: const Color(0xfffff7e6),
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          onTap: () => openAttendancePage(
              context, AnnouncementsScreen(isParent: widget.isParent)),
          leading: const Icon(Icons.campaign_outlined, color: Color(0xffb7791f)),
          title: const Text('Announcements',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final item in _items.take(2))
                Text('${item['title']}: ${item['message']}',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
          trailing: const Icon(Icons.chevron_right),
        ),
      ),
    );
  }
}
