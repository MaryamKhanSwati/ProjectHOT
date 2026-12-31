import 'package:flutter/material.dart';
import 'package:house_of_tutor/AttendanceWidgets.dart' show refPrimary;
import 'package:house_of_tutor/services/download_service.dart';

/// Shown next to a payment; appears only after the payment is confirmed.
class ReceiptButton extends StatefulWidget {
  const ReceiptButton(
      {super.key, required this.paymentId, required this.status});

  final dynamic paymentId;
  final dynamic status;

  @override
  State<ReceiptButton> createState() => _ReceiptButtonState();
}

class _ReceiptButtonState extends State<ReceiptButton> {
  bool _busy = false;

  Future<void> _save(int id) async {
    setState(() => _busy = true);
    await DownloadService.download(
        context, '/api/Receipt/$id', 'Receipt_$id.pdf');
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final id = int.tryParse('${widget.paymentId}') ?? 0;
    if ('${widget.status}'.toLowerCase() != 'accepted' || id == 0) {
      return const SizedBox.shrink();
    }
    return TextButton(
      onPressed: _busy ? null : () => _save(id),
      style: TextButton.styleFrom(
        foregroundColor: refPrimary,
        padding: const EdgeInsets.only(top: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        _busy ? 'Saving...' : 'Download receipt',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}
