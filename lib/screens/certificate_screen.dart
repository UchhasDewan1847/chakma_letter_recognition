import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../services/certificate_service.dart';
import '../widgets/app_background.dart';

/// Shows the earned mastery certificate and lets the user export or print
/// it any time — [PdfPreview] from the `printing` package already ships a
/// share/print button, so no custom share-sheet code is needed here.
class CertificateScreen extends StatelessWidget {
  const CertificateScreen({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Your certificate'),
          centerTitle: true,
        ),
        body: SafeArea(
          child: PdfPreview(
            build: (format) => CertificateService.generatePdf(name),
            allowPrinting: true,
            allowSharing: true,
            canChangePageFormat: false,
            canChangeOrientation: false,
            pdfFileName: 'ojha-paath-sigi-certificate.pdf',
          ),
        ),
      ),
    );
  }
}
