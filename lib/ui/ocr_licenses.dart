import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds the licenses of the OCR code built into the app for "Scan receipt"
/// to the license page, next to those of the Dart packages.
void registerOcrLicenses() {
  LicenseRegistry.addLicense(() async* {
    Future<LicenseEntry> entry(List<String> packages, String file) async =>
        LicenseEntryWithLineBreaks(
          packages,
          await rootBundle.loadString('assets/licenses/$file'),
        );
    yield await entry([
      'Tesseract OCR',
      'Tesseract4Android',
      'tessdata_fast',
    ], 'apache-2.0.txt');
    yield await entry(['Leptonica'], 'leptonica.txt');
    yield await entry(['libjpeg'], 'libjpeg.txt');
    yield await entry(['libpng'], 'libpng.txt');
  });
}
