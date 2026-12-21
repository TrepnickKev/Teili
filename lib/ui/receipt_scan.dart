import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/receipt_parser.dart';
import '../l10n/app_localizations.dart';
import 'close_route.dart';

const _ocr = MethodChannel('teili/ocr');

/// Takes or picks a photo of a receipt and reads it with Tesseract on this
/// phone. The photo goes nowhere else and is deleted right after. Returns
/// null when the person cancels, and an empty guess when nothing could be
/// read.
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
    // No camera, or its permission was denied.
    return const ReceiptGuess();
  }
  if (photo == null || !context.mounted) return null;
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
    try {
      await File(photo.path).delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}
