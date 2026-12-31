import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart';
import 'package:house_of_tutor/services/attendance_service.dart';

export 'package:house_of_tutor/AttendanceWidgets.dart';
export 'package:house_of_tutor/services/attendance_service.dart'
    show niceDate, niceTime, toApiDate;

// ====================================================================
// PAGE PIECES OF THE SCREENS THAT FOLLOW THE REFERENCE DESIGN
// ====================================================================

/// The server stores these times in UTC without saying so.
String localDateTime(dynamic value) {
  final text = value?.toString() ?? '';
  if (text.isEmpty) return '—';
  final zoned = RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(text);
  final date = DateTime.tryParse(zoned ? text : '${text}Z')?.toLocal();
  if (date == null) return text;
  return '${niceDate(toApiDate(date))}, ${niceTime('${date.hour}:'
      '${date.minute.toString().padLeft(2, '0')}')}';
}

String fileSize(dynamic value) {
  final bytes = value is num ? value : num.tryParse('$value') ?? 0;
  if (bytes >= 1024 * 1024) {
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  final kb = (bytes / 1024).round();
  return '${kb < 1 ? 1 : kb} KB';
}

/// Objects of a JSON array.
List<Map<String, dynamic>> maps(dynamic value) => value is List
    ? [
        for (final item in value)
          if (item is Map) Map<String, dynamic>.from(item),
      ]
    : <Map<String, dynamic>>[];

Map<String, dynamic> asMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  throw const AttendanceException('The server returned an invalid response.');
}

/// Calls [onReturn] when a page that covered this one is closed.
/// Dialogs do not count.
mixin ReloadOnReturn<T extends StatefulWidget> on State<T> {
  Animation<double>? _cover;

  void onReturn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final cover = ModalRoute.of(context)?.secondaryAnimation;
    if (cover == _cover) return;
    _cover?.removeStatusListener(_onCover);
    _cover = cover;
    _cover?.addStatusListener(_onCover);
  }

  void _onCover(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted) onReturn();
  }

  @override
  void dispose() {
    _cover?.removeStatusListener(_onCover);
    super.dispose();
  }
}

/// Data that loads itself: first load, return to the screen and [reload].
class RefLoad<T> extends StatefulWidget {
  const RefLoad({
    super.key,
    required this.load,
    required this.builder,
    this.loadKey,
  });

  final Future<T> Function() load;

  /// The data is loaded again when this changes.
  final Object? loadKey;

  final Widget Function(BuildContext context, T? data, String? error,
      bool loading, Future<void> Function() reload) builder;

  @override
  State<RefLoad<T>> createState() => RefLoadState<T>();
}

class RefLoadState<T> extends State<RefLoad<T>> with ReloadOnReturn {
  T? _data;
  String? _error;
  bool _loading = true;
  int _latest = 0;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void didUpdateWidget(RefLoad<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loadKey != oldWidget.loadKey) reload();
  }

  @override
  void onReturn() => reload();

  Future<void> reload() async {
    if (!mounted) return;
    final id = ++_latest;
    if (!_loading) setState(() => _loading = true);
    try {
      final data = await widget.load();
      if (!mounted || id != _latest) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || id != _latest) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _data, _error, _loading, reload);
}

PreferredSizeWidget refAppBar(String title) => AppBar(
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
            fontSize: 18, fontWeight: FontWeight.w700, color: refText),
      ),
      centerTitle: true,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      foregroundColor: refText,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      shape: const Border(bottom: BorderSide(color: refBorder)),
    );

ThemeData _refTheme(BuildContext context) => Theme.of(context).copyWith(
      colorScheme: ColorScheme.fromSeed(
          seedColor: refPrimary, primary: refPrimary, surface: Colors.white),
    );

/// Wraps a whole page in the reference style.
class RefScaffold extends StatelessWidget {
  const RefScaffold({super.key, required this.title, required this.body});

  final String title;
  final Widget body;

  @override
  Widget build(BuildContext context) => Theme(
        data: _refTheme(context),
        child: ReferenceStyle(
          child: Scaffold(
            backgroundColor: refBackground,
            appBar: refAppBar(title),
            body: SafeArea(child: body),
          ),
        ),
      );
}

const EdgeInsets _pagePadding = EdgeInsets.fromLTRB(14, 14, 14, 40);

/// Header, pull to refresh, error with "Try again" and the loaded content.
class RefScreen<T> extends StatelessWidget {
  const RefScreen({
    super.key,
    required this.title,
    required this.load,
    required this.builder,
    this.loadKey,
  });

  final String title;
  final Future<T> Function() load;
  final Object? loadKey;
  final List<Widget> Function(BuildContext context, T data,
      Future<void> Function() reload, bool loading) builder;

  @override
  Widget build(BuildContext context) => RefScaffold(
        title: title,
        body: RefLoad<T>(
          load: load,
          loadKey: loadKey,
          builder: (context, data, error, loading, reload) => RefreshIndicator(
            color: refPrimary,
            onRefresh: reload,
            // Everything stays built, so typed text is not lost when it
            // scrolls out of view or an error appears above it.
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: _pagePadding,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  error != null
                      ? RefError(error, onRetry: reload)
                      : const SizedBox.shrink(),
                  if (data != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: builder(context, data, reload, loading),
                    )
                  else if (loading)
                    const AttendanceLoader(),
                ],
              ),
            ),
          ),
        ),
      );
}

/// A reference page without its own data.
class RefPage extends StatelessWidget {
  const RefPage({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => RefScaffold(
        title: title,
        body: SingleChildScrollView(
          padding: _pagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );
}

class RefError extends StatelessWidget {
  const RefError(this.message, {super.key, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => AttendanceCard(children: [
        Text(message, style: const TextStyle(color: refDanger)),
        AttendanceButton(
            title: 'Try again', outlined: true, onPressed: onRetry),
      ]);
}

/// Body text of a card.
class RefBody extends StatelessWidget {
  const RefBody(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(fontSize: 14, color: refText));
}

/// Two buttons beside each other.
class RefButtonRow extends StatelessWidget {
  const RefButtonRow(this.left, this.right, {super.key});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: left),
        const SizedBox(width: 8),
        Expanded(child: right),
      ]);
}

/// A badge that does not stretch across its card.
class RefBadge extends StatelessWidget {
  const RefBadge(this.status, {super.key, this.label});

  final String status;
  final String? label;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: AttendanceBadge(status: status, label: label),
        ),
      );
}

/// A labelled text box.
class RefInput extends StatelessWidget {
  const RefInput({
    super.key,
    this.label = '',
    required this.controller,
    this.placeholder,
    this.maxLength,
    this.multiline = false,
    this.obscure = false,
    this.keyboardType,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String? placeholder;
  final int? maxLength;
  final bool multiline;
  final bool obscure;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  static OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color),
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReferenceLabel(label),
            TextField(
              controller: controller,
              onChanged: onChanged,
              obscureText: obscure,
              autocorrect: false,
              enableSuggestions: !obscure,
              keyboardType: multiline ? TextInputType.multiline : keyboardType,
              minLines: 1,
              maxLines: multiline ? 6 : 1,
              inputFormatters: [
                if (maxLength != null)
                  LengthLimitingTextInputFormatter(maxLength),
              ],
              style: const TextStyle(fontSize: 14, color: refText),
              decoration: InputDecoration(
                hintText: placeholder,
                hintStyle: const TextStyle(color: refPlaceholder),
                hintMaxLines: 3,
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                enabledBorder: _border(refBorder),
                focusedBorder: _border(refPrimary),
              ),
            ),
          ],
        ),
      );
}
