import 'package:flutter/material.dart';

class PdfPreviewDialog extends StatelessWidget {
  const PdfPreviewDialog({super.key, required this.businessId, required this.transactionId, required this.transactionType});
  final String businessId;
  final String transactionId;
  final String transactionType;

  static Future<void> show(BuildContext context, {required String businessId, required String transactionId, required String transactionType}) async {
    showDialog(
      context: context,
      builder: (ctx) => PdfPreviewDialog(businessId: businessId, transactionId: transactionId, transactionType: transactionType),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('PDF Generation'),
      content: const Text('PDF generation is coming soon to the offline desktop app.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
      ],
    );
  }
}
