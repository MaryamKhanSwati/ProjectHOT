// Optional extra skills, certificates and diplomas of a tutor's subject.
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/api_client.dart';
import 'package:house_of_tutor/services/file_links.dart';
import 'package:url_launcher/url_launcher.dart';

const int maxExtraSkills = 10;
const int _maxFileBytes = 10 * 1024 * 1024;
const List<String> _fileTypes = ['pdf', 'jpg', 'jpeg', 'png'];

typedef UploadPart = ({String field, String path, String name});

/// One skill being entered or edited.
class ExtraSkillEntry {
  ExtraSkillEntry({
    this.skillId,
    this.name = '',
    this.certificateDone = false,
    this.certificateSaved,
    this.diplomaDone = false,
    this.diplomaSaved,
  });

  factory ExtraSkillEntry.fromSaved(Map<String, dynamic> skill) =>
      ExtraSkillEntry(
        skillId: (skill['skill_id'] as num?)?.toInt(),
        name: '${skill['skill_name'] ?? ''}',
        certificateDone: skill['certificate_done'] == true,
        certificateSaved: skill['certificate_file_name']?.toString(),
        diplomaDone: skill['diploma_done'] == true,
        diplomaSaved: skill['diploma_file_name']?.toString(),
      );

  /// Keeps a text field with its entry when another one is removed.
  final Key key = UniqueKey();
  final int? skillId;
  String name;
  bool certificateDone;
  PlatformFile? certificateFile;
  final String? certificateSaved;
  bool diplomaDone;
  PlatformFile? diplomaFile;
  final String? diplomaSaved;

  bool get isEmpty => name.trim().isEmpty && !certificateDone && !diplomaDone;
}

/// The first problem with the entered skills, or null.
String? checkExtraSkills(List<ExtraSkillEntry> skills) {
  final names = <String>{};

  for (final skill in skills) {
    final name = skill.name.trim();

    if (name.isEmpty) {
      return 'Enter a name for every extra skill, or remove the empty one.';
    }
    if (!names.add(name.toLowerCase())) {
      return 'The extra skill "$name" is added more than once.';
    }
    if (skill.certificateDone &&
        skill.certificateFile == null &&
        skill.certificateSaved == null) {
      return 'Upload the certificate for $name.';
    }
    if (skill.diplomaDone &&
        skill.diplomaFile == null &&
        skill.diplomaSaved == null) {
      return 'Upload the diploma transcript for $name.';
    }
  }

  return null;
}

/// Multipart text parts, e.g. prefix "Courses[0].ExtraSkills" or "Skills".
Map<String, String> extraSkillFields(
    List<ExtraSkillEntry> skills, String prefix) {
  final fields = <String, String>{};
  for (var i = 0; i < skills.length; i++) {
    final skill = skills[i];
    final at = '$prefix[$i]';
    if (skill.skillId != null) fields['$at.SkillId'] = '${skill.skillId}';
    fields['$at.SkillName'] = skill.name.trim();
    fields['$at.CertificateDone'] = '${skill.certificateDone}';
    fields['$at.DiplomaDone'] = '${skill.diplomaDone}';
  }
  return fields;
}

/// Multipart file parts that belong to [extraSkillFields].
List<UploadPart> extraSkillFiles(List<ExtraSkillEntry> skills, String prefix) {
  final files = <UploadPart>[];
  for (var i = 0; i < skills.length; i++) {
    final skill = skills[i];
    final certificate = skill.certificateDone ? skill.certificateFile : null;
    final diploma = skill.diplomaDone ? skill.diplomaFile : null;
    if (certificate != null) {
      files.add((
        field: '$prefix[$i].CertificateFile',
        path: certificate.path!,
        name: certificate.name,
      ));
    }
    if (diploma != null) {
      files.add((
        field: '$prefix[$i].DiplomaFile',
        path: diploma.path!,
        name: diploma.name,
      ));
    }
  }
  return files;
}

Future<void> _alert(BuildContext context, String title, String message) =>
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('OK'),
          ),
        ],
      ),
    );

const _hintStyle = TextStyle(fontSize: 11, color: Color(0xff64748b));
const _entryTitle = TextStyle(
    fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xff1e293b));

BoxDecoration _box([Color? color]) => BoxDecoration(
      color: color,
      border: Border.all(color: attendanceBorder),
      borderRadius: BorderRadius.circular(10),
    );

// ====================================================================
// ENTRY FORM
// ====================================================================

/// A checkbox; when ticked, the upload box for its document shows below it.
class _DocumentField extends StatefulWidget {
  const _DocumentField({
    required this.label,
    required this.uploadLabel,
    required this.done,
    required this.file,
    required this.saved,
    required this.enabled,
    required this.onToggle,
    required this.onPick,
  });

  final String label;
  final String uploadLabel;
  final bool done;
  final PlatformFile? file;
  final String? saved;
  final bool enabled;
  final VoidCallback onToggle;
  final ValueChanged<PlatformFile> onPick;

  @override
  State<_DocumentField> createState() => _DocumentFieldState();
}

class _DocumentFieldState extends State<_DocumentField> {
  bool _picking = false;

  Future<void> _choose() async {
    setState(() => _picking = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _fileTypes,
      );
      final file = result?.files.firstOrNull;
      if (file == null || !mounted) return;

      final name = file.name.toLowerCase();
      if (file.path == null || !_fileTypes.any((t) => name.endsWith('.$t'))) {
        await _alert(context, 'Files',
            '${file.name}: only PDF, JPG, JPEG and PNG files are allowed.');
      } else if (file.size > _maxFileBytes) {
        await _alert(
            context, 'Files', 'Choose up to 5 files of 10 MB or less each.');
      } else {
        widget.onPick(file);
      }
    } catch (_) {
      if (mounted) {
        await _alert(context, 'Files', 'Unable to open the file picker.');
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chosen = widget.file?.name ?? widget.saved;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          checked: widget.done,
          child: InkWell(
            onTap: widget.enabled ? widget.onToggle : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Icon(
                    widget.done
                        ? Icons.check_box
                        : Icons.check_box_outline_blank,
                    size: 22,
                    color: widget.done
                        ? attendancePrimary
                        : const Color(0xff94a3b8),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(widget.label,
                        style: const TextStyle(
                            fontSize: 14, color: Color(0xff1e293b))),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (widget.done)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkWell(
              onTap: widget.enabled && !_picking ? _choose : null,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: chosen != null
                          ? attendancePrimary
                          : const Color(0xffcbd5e1)),
                ),
                child: Row(
                  children: [
                    Icon(
                      chosen != null ? Icons.check_circle : Icons.upload_file,
                      size: 20,
                      color: chosen != null
                          ? attendancePrimary
                          : const Color(0xff64748b),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _picking
                                ? 'Opening file picker...'
                                : chosen ?? widget.uploadLabel,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, color: Color(0xff1e293b)),
                          ),
                          Text(
                            chosen != null
                                ? 'Tap to replace'
                                : 'PDF, JPG, JPEG or PNG, up to 10 MB',
                            style: _hintStyle,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (widget.saved != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('${widget.saved} will be deleted when you save.',
                style:
                    const TextStyle(fontSize: 12, color: Color(0xffb45309))),
          ),
      ],
    );
  }
}

/// The skill cards. [skills] is changed in place and [onChanged] asks the
/// owner to rebuild.
class _SkillEntries extends StatelessWidget {
  const _SkillEntries({
    required this.skills,
    required this.enabled,
    required this.onChanged,
  });

  final List<ExtraSkillEntry> skills;
  final bool enabled;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    void change(VoidCallback apply) {
      apply();
      onChanged();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < skills.length; i++)
          Container(
            key: skills[i].key,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(10),
            decoration: _box(const Color(0xfff8fafc)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                        child: Text('Skill ${i + 1}', style: _entryTitle)),
                    IconButton(
                      tooltip: 'Remove skill ${i + 1}',
                      visualDensity: VisualDensity.compact,
                      onPressed: enabled
                          ? () => change(() => skills.removeAt(i))
                          : null,
                      icon: const Icon(Icons.delete_outline,
                          size: 22, color: attendanceDanger),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: TextFormField(
                    initialValue: skills[i].name,
                    enabled: enabled,
                    maxLength: 150,
                    onChanged: (value) =>
                        change(() => skills[i].name = value),
                    decoration: const InputDecoration(
                      hintText: 'e.g. Web Development',
                      counterText: '',
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                _DocumentField(
                  label: 'Certificate Done',
                  uploadLabel: 'Upload certificate',
                  done: skills[i].certificateDone,
                  file: skills[i].certificateFile,
                  saved: skills[i].certificateSaved,
                  enabled: enabled,
                  onToggle: () => change(() =>
                      skills[i].certificateDone = !skills[i].certificateDone),
                  onPick: (file) =>
                      change(() => skills[i].certificateFile = file),
                ),
                _DocumentField(
                  label: 'Diploma Done',
                  uploadLabel: 'Upload Diploma Transcript',
                  done: skills[i].diplomaDone,
                  file: skills[i].diplomaFile,
                  saved: skills[i].diplomaSaved,
                  enabled: enabled,
                  onToggle: () => change(
                      () => skills[i].diplomaDone = !skills[i].diplomaDone),
                  onPick: (file) => change(() => skills[i].diplomaFile = file),
                ),
              ],
            ),
          ),
        if (skills.length < maxExtraSkills)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: enabled
                  ? () => change(() => skills.add(ExtraSkillEntry()))
                  : null,
              icon: const Icon(Icons.add, size: 20),
              label:
                  Text(skills.isEmpty ? 'Add a skill' : 'Add another skill'),
              style:
                  TextButton.styleFrom(foregroundColor: attendancePrimary),
            ),
          )
        else
          const Text('You can add at most $maxExtraSkills extra skills.',
              style: _hintStyle),
      ],
    );
  }
}

/// The optional section of the Add Subject form.
class ExtraSkillsSection extends StatefulWidget {
  const ExtraSkillsSection(
      {super.key, required this.skills, this.enabled = true});

  /// Filled in place.
  final List<ExtraSkillEntry> skills;
  final bool enabled;

  @override
  State<ExtraSkillsSection> createState() => _ExtraSkillsSectionState();
}

class _ExtraSkillsSectionState extends State<ExtraSkillsSection> {
  bool _open = false;

  void _toggle() {
    setState(() {
      if (!_open && widget.skills.isEmpty) {
        widget.skills.add(ExtraSkillEntry());
      }
      // An entry that was opened but never filled in must not block saving.
      if (_open) widget.skills.removeWhere((skill) => skill.isEmpty);
      _open = !_open;
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.skills.length;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: _box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: widget.enabled ? _toggle : null,
            child: Row(
              children: [
                const Icon(Icons.workspace_premium,
                    size: 20, color: attendancePrimary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Extra Skill / Certificate / Diploma'
                    '${!_open && count > 0 ? ' ($count)' : ''}',
                    style: _entryTitle,
                  ),
                ),
                Icon(_open ? Icons.expand_less : Icons.expand_more,
                    size: 22, color: const Color(0xff64748b)),
              ],
            ),
          ),
          const Text('Optional', style: _hintStyle),
          if (_open)
            _SkillEntries(
              skills: widget.skills,
              enabled: widget.enabled,
              onChanged: () => setState(() {}),
            ),
        ],
      ),
    );
  }
}

// ====================================================================
// EDIT DIALOG
// ====================================================================

/// Changes the extra skills of a subject already added. True when saved.
Future<bool> showEditExtraSkillsDialog(
  BuildContext context, {
  required int courseId,
  required String courseName,
  required List<Map<String, dynamic>> saved,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EditDialog(
          courseId: courseId, courseName: courseName, saved: saved),
    ) ??
    false;

class _EditDialog extends StatefulWidget {
  const _EditDialog({
    required this.courseId,
    required this.courseName,
    required this.saved,
  });

  final int courseId;
  final String courseName;
  final List<Map<String, dynamic>> saved;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final List<ExtraSkillEntry> _skills = widget.saved.isEmpty
      ? [ExtraSkillEntry()]
      : widget.saved.map(ExtraSkillEntry.fromSaved).toList();
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    final problem = checkExtraSkills(_skills);
    if (problem != null) {
      await _alert(context, 'Check Extra Skills', problem);
      return;
    }

    setState(() => _saving = true);
    final response = await ApiClient.uploadFile(
      '/api/Tutor/extra-skills/${widget.courseId}',
      method: 'PUT',
      fields: {
        'SkillCount': '${_skills.length}',
        ...extraSkillFields(_skills, 'Skills'),
      },
      extraFiles: extraSkillFiles(_skills, 'Skills'),
    );
    if (!mounted) return;

    final message = ApiClient.messageFromBody(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      setState(() => _saving = false);
      await _alert(
          context, 'Error', message ?? 'Unable to save extra skills.');
      return;
    }

    showAttendanceMessage(context, message ?? 'Extra skills saved.');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_saving,
        child: Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.all(20),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Extra Skill / Certificate / Diploma',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                Text(widget.courseName,
                    style: const TextStyle(
                        fontSize: 13, color: Color(0xff64748b))),
                Flexible(
                  child: SingleChildScrollView(
                    child: _SkillEntries(
                      skills: _skills,
                      enabled: !_saving,
                      onChanged: () => setState(() {}),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed:
                          _saving ? null : () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      style: FilledButton.styleFrom(
                          backgroundColor: attendancePrimary),
                      child: Text(_saving ? 'Saving...' : 'Save'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

// ====================================================================
// "EXTRA SKILL" LINK OF A TUTOR CARD
// ====================================================================

class _DocumentStatus extends StatefulWidget {
  const _DocumentStatus({
    required this.label,
    required this.viewLabel,
    required this.done,
    required this.name,
    required this.path,
  });

  final String label;
  final String viewLabel;
  final bool done;
  final String? name;
  final String? path;

  @override
  State<_DocumentStatus> createState() => _DocumentStatusState();
}

class _DocumentStatusState extends State<_DocumentStatus> {
  bool _opening = false;

  Future<void> _view() async {
    setState(() => _opening = true);
    try {
      final link = await fileLink(widget.path!);
      final opened = await launchUrl(Uri.parse(link),
          mode: LaunchMode.externalApplication);
      if (!opened) {
        throw FileLinkException('Unable to open this file. Please try again.');
      }
    } catch (error) {
      if (mounted) {
        await _alert(
            context,
            'File',
            error is FileLinkException
                ? error.message
                : 'Unable to open this file. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Icon(widget.done ? Icons.check_circle : Icons.cancel,
                    size: 16,
                    color: widget.done
                        ? const Color(0xff16a34a)
                        : const Color(0xff94a3b8)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                      '${widget.label}: ${widget.done ? 'Yes' : 'No'}',
                      style: const TextStyle(
                          fontSize: 13, color: Color(0xff334155))),
                ),
              ],
            ),
          ),
          if (widget.done && (widget.path ?? '').isNotEmpty)
            InkWell(
              onTap: _opening ? null : _view,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 6, 0, 6),
                child: Row(
                  children: [
                    if (_opening)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: attendancePrimary),
                      )
                    else
                      const Icon(Icons.visibility,
                          size: 16, color: attendancePrimary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.viewLabel,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: attendancePrimary)),
                          Text(widget.name ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _hintStyle),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
}

/// "Extra Skill" on a tutor card, with its dialog. Nothing shows when the
/// tutor has none. [skills] is the tutor's `extra_skills` from the API.
class ExtraSkillsLink extends StatelessWidget {
  const ExtraSkillsLink({super.key, required this.skills, this.tutorName});

  final dynamic skills;
  final String? tutorName;

  void _open(BuildContext context, List<Map<String, dynamic>> all) {
    final subjects = <dynamic, List<Map<String, dynamic>>>{};
    for (final skill in all) {
      subjects.putIfAbsent(skill['course_id'], () => []).add(skill);
    }
    final name = (tutorName ?? '').isEmpty ? null : tutorName;

    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Extra Skills',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text('Added by ${name ?? 'the tutor'}',
                style:
                    const TextStyle(fontSize: 13, color: Color(0xff64748b))),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final group in subjects.values) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text('${group.first['course_name'] ?? ''}',
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: attendancePrimary)),
                  ),
                  for (final skill in group)
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: _box(const Color(0xfff8fafc)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('${skill['skill_name'] ?? ''}',
                              style: _entryTitle),
                          _DocumentStatus(
                            label: 'Certificate Done',
                            viewLabel: 'View certificate',
                            done: skill['certificate_done'] == true,
                            name: skill['certificate_file_name']?.toString(),
                            path: skill['certificate_file_path']?.toString(),
                          ),
                          _DocumentStatus(
                            label: 'Diploma Done',
                            viewLabel: 'View Diploma Transcript',
                            done: skill['diploma_done'] == true,
                            name: skill['diploma_file_name']?.toString(),
                            path: skill['diploma_file_path']?.toString(),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialog),
            style:
                FilledButton.styleFrom(backgroundColor: attendancePrimary),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = skills is List
        ? (skills as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];
    if (list.isEmpty) return const SizedBox.shrink();

    return Semantics(
      button: true,
      label: 'Extra skills of ${tutorName ?? 'this tutor'}',
      child: InkWell(
        onTap: () => _open(context, list),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Text(
            'Extra Skill',
            style: TextStyle(
              color: attendancePrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ),
    );
  }
}
