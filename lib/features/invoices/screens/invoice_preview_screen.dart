import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

class InvoicePreviewArgs {
  final String title;
  final String filename;
  final Uint8List bytes;

  const InvoicePreviewArgs({
    required this.title,
    required this.filename,
    required this.bytes,
  });
}

class InvoicePreviewScreen extends StatelessWidget {
  const InvoicePreviewScreen({super.key, required this.args});
  final InvoicePreviewArgs args;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(args.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Share PDF',
            onPressed: () async {
              await Printing.sharePdf(
                bytes: args.bytes,
                filename: args.filename,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: 'Print / Save PDF',
            onPressed: () async {
              await Printing.layoutPdf(
                onLayout: (_) async => args.bytes,
                name: args.filename,
              );
            },
          ),
        ],
      ),
      body: PdfPreview(
        build: (format) async => args.bytes,
        canChangePageFormat: false,
        canChangeOrientation: false,
        allowSharing: false,
        allowPrinting: false,
        pdfFileName: args.filename,
      ),
    );
  }
}