import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/receipt_parser.dart';
import '../l10n/app_localizations.dart';
import 'close_route.dart';

const _ocr = MethodChannel('teili/ocr');

/// Thrown by [scanReceipt] when Teili may not use the camera, or the phone
/// has none.
class ReceiptCameraUnavailable implements Exception {
  const ReceiptCameraUnavailable();
}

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

/// Takes or picks a photo of a receipt and reads it with Tesseract on this
/// phone. The photo goes nowhere else and is deleted right after. Returns
/// null when the person cancels, and an empty guess when nothing could be
/// read. Throws [ReceiptCameraUnavailable] when the camera cannot be used.
Future<ReceiptGuess?> scanReceipt(BuildContext context) async {
  final l = AppLocalizations.of(context)!;
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(l.receiptTakePhoto),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(l.receiptFromGallery),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;
  final XFile? photo;
  try {
    photo = await ImagePicker().pickImage(source: source);
  } on PlatformException {
    if (source == ImageSource.camera) throw const ReceiptCameraUnavailable();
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
