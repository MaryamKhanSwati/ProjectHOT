import 'package:flutter/material.dart';
import 'package:house_of_tutor/ReceiptButton.dart';
import 'package:house_of_tutor/services/file_links.dart';

const Color _primary = Color(0xff1e8e7e);
const Color _danger = Color(0xffd93025);

/// The payments of one fee on the student's fee screen.
class PaymentHistory extends StatelessWidget {
  const PaymentHistory(
      {super.key, required this.payments, required this.money});

  final dynamic payments;
  final String Function(double) money;

  static dynamic _read(Map<dynamic, dynamic> map, List<String> keys) {
    for (final key in keys) {
      if (map[key] != null) return map[key];
    }
    return null;
  }

  static double _number(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse('${value ?? ''}'.replaceAll(',', '').trim()) ?? 0;

  Widget _badge(String status) {
    final (Color back, Color front, String label) = switch (status) {
      'accepted' || 'received' || 'paid' => (
          const Color(0xffe6f4ea),
          const Color(0xff218838),
          'Accepted'
        ),
      'rejected' || 'notreceived' => (
          const Color(0xfffce8e6),
          _danger,
          'Rejected'
        ),
      'pending' || 'processing' => (
          const Color(0xfffef3e0),
          const Color(0xffb7791f),
          'Pending'
        ),
      _ => (
          const Color(0xffeeeeee),
          const Color(0xff555555),
          status.isEmpty ? 'Unknown' : status
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: back, borderRadius: BorderRadius.circular(12)),
      child: Text(label,
          style: TextStyle(
              color: front, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }

  void _showProof(BuildContext context, String path) => showDialog<void>(
        context: context,
        builder: (dialog) => Dialog(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
              child: InteractiveViewer(
                  child: ProtectedImage(path, fit: BoxFit.contain)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Close'),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final list = payments is List
        ? (payments as List).whereType<Map>().toList()
        : <Map>[];
    if (list.isEmpty) return const SizedBox.shrink();
    const meta = TextStyle(fontSize: 11, color: Color(0xff777777));

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Payment history',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        for (final payment in list)
          Builder(builder: (context) {
            final status = '${_read(payment, [
                      'paymentStatus',
                      'PaymentStatus',
                      'tutorStatus',
                      'TutorStatus'
                    ]) ?? ''}'
                .toLowerCase();
            final reason =
                '${_read(payment, ['rejectionReason', 'RejectionReason']) ?? ''}';
            final proof =
                '${_read(payment, ['paymentProofPath', 'PaymentProofPath']) ?? ''}';
            final reference = '${_read(payment, [
                      'transactionReference',
                      'TransactionReference'
                    ]) ?? ''}';
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xffe9efed))),
              ),
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                money(_number(
                                    _read(payment, ['amount', 'Amount']))),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            Text(
                                'Ref: ${reference.isEmpty ? '—' : reference}',
                                style: meta),
                            if (reason.isNotEmpty)
                              Text('Reason: $reason',
                                  style: meta.copyWith(color: _danger)),
                          ]),
                    ),
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _badge(status),
                          ReceiptButton(
                            paymentId:
                                _read(payment, ['paymentId', 'PaymentId']),
                            status: status,
                          ),
                          if (proof.isNotEmpty)
                            TextButton(
                              onPressed: () => _showProof(context, proof),
                              style: TextButton.styleFrom(
                                  foregroundColor: _primary),
                              child: const Text('View proof',
                                  style: TextStyle(fontSize: 12)),
                            ),
                        ]),
                  ]),
            );
          }),
      ]),
    );
  }
}
