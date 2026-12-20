import 'package:flutter_zxing/scanner.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'close_route.dart';

/// Full-screen QR scanner (same zxing scanner as EmberSpark). Pops with the
/// scanned text, or null.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key, required this.title});
  final String title;

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final ScannerController _scanner = ScannerController(
    formats: {BarcodeFormat.qrCode},
    options: const ReaderOptions(),
    scanWindow: const ScanWindow.centered(width: 0.8),
  );
  bool _handled = false;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled || !mounted || capture.barcodes.isEmpty) return;
    final text = capture.barcode.text;
    if (text.isEmpty) return;
    _handled = true;
    closeRoute(context, text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: BarcodeScanner(
      controller: _scanner,
      onDetect: _onDetect,
      placeholderBuilder: (_) =>
          const Center(child: CircularProgressIndicator()),
      errorBuilder: (context, error) => Center(
        child: Text(
          AppLocalizations.of(context)!.scanCameraUnavailable('$error'),
        ),
      ),
    ),
  );
}
