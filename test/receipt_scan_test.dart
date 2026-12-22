import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:teili/ui/receipt_scan.dart';

void main() {
  test('receipt photos are deleted, and missing ones are fine', () async {
    final dir = await Directory.systemTemp.createTemp('teili_receipt');
    addTearDown(() => dir.delete(recursive: true));
    final photo = File('${dir.path}/scaled_1234.jpg')
      ..writeAsBytesSync([1, 2, 3]);
    await deleteReceiptPhotos([photo.path, '${dir.path}/gone.jpg']);
    expect(photo.existsSync(), isFalse);
  });

  test('PDF errors say what is wrong', () {
    expect(pdfProblem('pdf_locked'), ReceiptScanProblem.pdfLocked);
    expect(pdfProblem('pdf_broken'), ReceiptScanProblem.pdfBroken);
    expect(pdfProblem('no_picker'), ReceiptScanProblem.noPicker);
    expect(pdfProblem('ocr'), ReceiptScanProblem.pdfBroken);
  });
}
