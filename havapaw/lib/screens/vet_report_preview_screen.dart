import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../models/pet.dart';
import '../services/vet_report_service.dart';
import '../theme/app_theme.dart';

/// Shows the vet report before it is shared, so the owner can check it first.
/// Pinch to zoom; the buttons at the bottom share or print it.
class VetReportPreviewScreen extends StatefulWidget {
  final Pet pet;
  const VetReportPreviewScreen({super.key, required this.pet});

  @override
  State<VetReportPreviewScreen> createState() => _VetReportPreviewScreenState();
}

class _VetReportPreviewScreenState extends State<VetReportPreviewScreen> {
  late Future<Uint8List> _pdf = VetReportService.buildFor(widget.pet);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('vet_report_preview'.tr())),
      backgroundColor: AppColors.background,
      body: FutureBuilder<Uint8List>(
        future: _pdf,
        builder: (context, snap) {
          if (snap.hasError) {
            debugPrint('Vet report failed: ${snap.error}');
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.error_outline_rounded, size: 48, color: AppColors.alertRed.withValues(alpha: 0.6)),
                    const SizedBox(height: 12),
                    Text('vet_report_failed'.tr(), textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => setState(() => _pdf = VetReportService.buildFor(widget.pet)),
                      child: Text('try_again'.tr()),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snap.hasData) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(color: AppColors.primaryTeal),
                  const SizedBox(height: 14),
                  Text('vet_report_preparing'.tr(), style: const TextStyle(color: AppColors.textGrey)),
                ],
              ),
            );
          }
          final bytes = snap.data!;
          return Column(
            children: [
              Container(
                width: double.infinity,
                color: AppColors.lightTeal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Text('vet_report_preview_hint'.tr(),
                    style: const TextStyle(fontSize: 12.5, color: AppColors.darkTeal)),
              ),
              Expanded(
                child: PdfPreview(
                  build: (_) async => bytes,
                  pdfFileName: VetReportService.filenameFor(widget.pet),
                  canChangePageFormat: false,
                  canChangeOrientation: false,
                  canDebug: false,
                  allowPrinting: true,
                  allowSharing: true,
                  maxPageWidth: 700,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
