import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/receipt_parser.dart';
import '../l10n/app_localizations.dart';
import 'close_route.dart';

const _ocr = MethodChannel('teili/ocr');

/// Why [scanReceipt] could not read anything, for a message that says so.
enum ReceiptScanProblem {
  /// Teili may not use the camera, or the phone has none.
  noCamera,

  /// The PDF is protected with a password.
  pdfLocked,

  /// The PDF cannot be opened or is damaged.
  pdfBroken,

  /// The phone has no app to choose a PDF with.
  noPicker,
}

/// Thrown by [scanReceipt] with what went wrong.
class ReceiptScanError implements Exception {
  const ReceiptScanError(this.problem);
  final ReceiptScanProblem problem;
}

/// The problem behind error [code] of the PDF calls on channel teili/ocr.
ReceiptScanProblem pdfProblem(String code) => switch (code) {
  'pdf_locked' => ReceiptScanProblem.pdfLocked,
  'no_picker' => ReceiptScanProblem.noPicker,
  _ => ReceiptScanProblem.pdfBroken,
};

enum _Source { camera, gallery, pdf }

/// Deletes the photos at [paths], such as the picker's copies in the app's
/// cache. Ones already gone are fine.
Future<void> deleteReceiptPhotos(Iterable<String> paths) async {
  for (final path in paths) {
    try {
      await File(path).delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}

/// Deletes a receipt photo that Android handed back after it had closed
/// Teili while the camera was open. Such a scan never finished, and its
/// photo is not kept. Call once at start.
Future<void> discardLostReceiptPhotos() async {
  if (!Platform.isAndroid) return;
  try {
    final lost = await ImagePicker().retrieveLostData();
    await deleteReceiptPhotos([
      for (final f in lost.files ?? <XFile>[]) f.path,
    ]);
  } on PlatformException {
    // Nothing to collect.
  }
}

/// Takes or picks a photo of a receipt, or picks a PDF, and reads it with
/// Tesseract on this phone. A photo goes nowhere else and is deleted right
/// after. A PDF is read where it is, without a copy. Returns null when the
/// person cancels, and an empty guess when nothing could be read. Throws a
/// [ReceiptScanError] when the camera cannot be used or a PDF not opened.
Future<ReceiptGuess?> scanReceipt(BuildContext context) async {
  final l = AppLocalizations.of(context)!;
  final picked = await showModalBottomSheet<_Source>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(l.receiptTakePhoto),
            onTap: () => Navigator.pop(context, _Source.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(l.receiptFromGallery),
            onTap: () => Navigator.pop(context, _Source.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: Text(l.receiptFromPdf),
            onTap: () => Navigator.pop(context, _Source.pdf),
          ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return null;
  if (picked == _Source.pdf) return _scanPdf(context);
  final source = picked == _Source.camera
      ? ImageSource.camera
      : ImageSource.gallery;
  final XFile? photo;
  try {
    photo = await ImagePicker().pickImage(source: source);
  } on PlatformException {
    if (source == ImageSource.camera) {
      throw const ReceiptScanError(ReceiptScanProblem.noCamera);
    }
    return const ReceiptGuess();
  }
  if (photo == null) return null;
  if (!context.mounted) {
    await deleteReceiptPhotos([photo.path]);
    return null;
  }
  final close = showWaitingDialog(context, l.receiptReading);
  try {
    final text = await _ocr.invokeMethod<String>('recognize', {
      'path': photo.path,
    });
    return parseReceipt(text ?? '');
  } on PlatformException {
    return const ReceiptGuess();
  } finally {
    close();
    // The picker's copy in the app's cache, never kept.
    await deleteReceiptPhotos([photo.path]);
  }
}

Future<ReceiptGuess?> _scanPdf(BuildContext context) async {
  final l = AppLocalizations.of(context)!;
  final String? uri;
  try {
    uri = await _ocr.invokeMethod<String>('pickPdf');
  } on PlatformException catch (e) {
    throw ReceiptScanError(pdfProblem(e.code));
  }
  if (uri == null || !context.mounted) return null;
  final close = showWaitingDialog(context, l.receiptReading);
  try {
    final count = await _ocr.invokeMethod<int>('pdfPageCount', {'uri': uri});
    final texts = await readPdfPages(count ?? 0, (page) async {
      final read = await _ocr.invokeListMethod<String>('recognizePdf', {
        'uri': uri,
        'pages': [page],
      });
      return read?.firstOrNull ?? '';
    });
    return parseReceiptPages(texts);
  } on PlatformException catch (e) {
    if (e.code == 'ocr') return const ReceiptGuess();
    throw ReceiptScanError(pdfProblem(e.code));
  } finally {
    close();
  }
}
