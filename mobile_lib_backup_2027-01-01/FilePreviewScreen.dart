import 'dart:io';

import 'package:flutter/material.dart';
import 'package:house_of_tutor/RefWidgets.dart';
import 'package:house_of_tutor/services/download_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

const double _maxZoom = 5;
const String _unreadable =
    'This file could not be opened. It may be damaged; try downloading it.';

/// Shows a protected PDF or image inside the app. [path] is its API path.
class FilePreviewScreen extends StatefulWidget {
  const FilePreviewScreen({super.key, required this.path, required this.name});

  final String path;
  final String name;

  @override
  State<FilePreviewScreen> createState() => _FilePreviewScreenState();
}

class _FilePreviewScreenState extends State<FilePreviewScreen> {
  File? _file;
  PdfControllerPinch? _pdf;
  String? _error;

  bool get _isPdf => widget.name.toLowerCase().endsWith('.pdf');

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// A temporary copy for the viewer; nothing is saved to Downloads.
  Future<void> _load() async {
    try {
      final bytes = await DownloadService.fetch(widget.path);
      final folder = await getTemporaryDirectory();
      final extension = widget.name.split('.').last.toLowerCase();
      final file = File('${folder.path}/preview_'
          '${DateTime.now().microsecondsSinceEpoch}.$extension');
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) {
        _delete(file);
        return;
      }
      setState(() {
        _file = file;
        if (_isPdf) {
          _pdf = PdfControllerPinch(document: PdfDocument.openFile(file.path));
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  void _delete(File file) {
    file.delete().then<void>((_) {}, onError: (_) {});
  }

  @override
  void dispose() {
    _pdf?.dispose();
    final file = _file;
    if (file != null) _delete(file);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_error != null) {
      body = Padding(
        padding: const EdgeInsets.all(14),
        child: Text(_error!, style: const TextStyle(color: refDanger)),
      );
    } else if (_file == null) {
      body = const Center(child: AttendanceLoader());
    } else if (_isPdf) {
      body = _PdfViewer(_pdf!, onError: () {
        if (mounted) setState(() => _error = _unreadable);
      });
    } else {
      body = _ImageViewer(_file!);
    }
    return RefScaffold(title: widget.name, body: body);
  }
}

class _Controls extends StatelessWidget {
  const _Controls(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: children,
        ),
      );
}

Widget _control(IconData icon, String label, VoidCallback? onPressed) =>
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: IconButton(
        icon: Icon(icon),
        tooltip: label,
        color: refPrimary,
        onPressed: onPressed,
      ),
    );

class _PdfViewer extends StatelessWidget {
  const _PdfViewer(this.controller, {required this.onError});

  final PdfControllerPinch controller;
  final VoidCallback onError;

  void _go(int page) => controller.animateToPage(
      pageNumber: page, duration: const Duration(milliseconds: 250));

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: PdfViewPinch(
            controller: controller,
            minScale: 1,
            maxScale: _maxZoom,
            padding: 8,
            onDocumentError: (_) => onError(),
          ),
        ),
        ValueListenableBuilder<PdfLoadingState>(
          valueListenable: controller.loadingState,
          builder: (context, state, _) => ValueListenableBuilder<int>(
            valueListenable: controller.pageListenable,
            builder: (context, page, _) {
              final pages = controller.pagesCount ?? 0;
              if (pages == 0) return const SizedBox.shrink();
              return _Controls([
                _control(Icons.chevron_left, 'Previous page',
                    page <= 1 ? null : () => _go(page - 1)),
                Text('Page $page of $pages',
                    style: const TextStyle(
                        color: refText, fontWeight: FontWeight.w600)),
                _control(Icons.chevron_right, 'Next page',
                    page >= pages ? null : () => _go(page + 1)),
              ]);
            },
          ),
        ),
      ]);
}

/// Pinch to zoom, drag to move, or use the buttons.
class _ImageViewer extends StatefulWidget {
  const _ImageViewer(this.file);

  final File file;

  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  final _transform = TransformationController();
  Size _size = Size.zero;

  double get _scale => _transform.value.getMaxScaleOnAxis();

  /// Zooms about the middle of the picture.
  void _zoomTo(double scale) {
    final next = scale.clamp(1.0, _maxZoom).toDouble();
    if (next == 1) {
      _transform.value = Matrix4.identity();
      return;
    }
    final middle = _size.center(Offset.zero);
    final scene = _transform.toScene(middle);
    final x = (middle.dx - scene.dx * next)
        .clamp(_size.width * (1 - next), 0.0)
        .toDouble();
    final y = (middle.dy - scene.dy * next)
        .clamp(_size.height * (1 - next), 0.0)
        .toDouble();
    _transform.value = Matrix4.identity()
      ..translateByDouble(x, y, 0, 1)
      ..scaleByDouble(next, next, next, 1);
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            _size = box.biggest;
            return InteractiveViewer(
              transformationController: _transform,
              minScale: 1,
              maxScale: _maxZoom,
              child: SizedBox.expand(
                child: Image.file(
                  widget.file,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Center(
                    child: Text(_unreadable,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: refDanger)),
                  ),
                ),
              ),
            );
          }),
        ),
        ValueListenableBuilder<Matrix4>(
          valueListenable: _transform,
          builder: (context, _, _) => _Controls([
            _control(Icons.zoom_out, 'Zoom out',
                _scale <= 1 ? null : () => _zoomTo(_scale / 1.5)),
            _control(Icons.fit_screen, 'Reset zoom', () => _zoomTo(1)),
            _control(Icons.zoom_in, 'Zoom in',
                _scale >= _maxZoom ? null : () => _zoomTo(_scale * 1.5)),
          ]),
        ),
      ]);
}
