import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../l10n/app_localizations.dart';
import 'incoming_links.dart';

/// Whether [data] fits a QR code. QrImageView throws while building when it
/// does not, and only laying out the code finds that out.
bool fitsQrCode(String data) {
  try {
    final r = QrValidator.validate(
      data: data,
      errorCorrectionLevel: QrErrorCorrectLevel.L,
    );
    if (r.status != QrValidationStatus.valid) return false;
    QrImage(r.qrCode!);
    return true;
  } catch (_) {
    return false;
  }
}

/// Shows a QR code for another phone to scan, with a copy button as a
/// fallback for sending it through a messenger.
class QrShowScreen extends StatelessWidget {
  const QrShowScreen({
    super.key,
    required this.title,
    required this.data,
    required this.explanation,
    this.copyLabel,
    this.warning,
    this.showText = false,
    this.shareable = false,
  });

  /// Also offers to share [data] through the system share sheet, for a link
  /// that can be tapped in a messenger.
  final bool shareable;

  /// Also prints [data] under the QR code, for typing it over by hand.
  final bool showText;

  final String title;
  final String data;
  final String explanation;

  /// The copy button's label; "Copy as link" when null.
  final String? copyLabel;

  /// Shown in a highlighted box under the explanation.
  final String? warning;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final copyLabel = this.copyLabel ?? l.qrCopyAsLink;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(12),
              child: fitsQrCode(data)
                  ? QrImageView(data: data, size: 280)
                  : SizedBox(
                      width: 280,
                      child: Text(
                        l.qrTooLong(copyLabel),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.black),
                      ),
                    ),
            ),
          ),
          if (showText) ...[
            const SizedBox(height: 16),
            SelectableText(
              data,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ],
          const SizedBox(height: 24),
          Text(explanation, textAlign: TextAlign.center),
          if (warning != null) ...[
            const SizedBox(height: 16),
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber,
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        warning!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              if (shareable)
                FilledButton.icon(
                  icon: const Icon(Icons.share),
                  label: Text(l.qrShareLink),
                  onPressed: () => shareText(data),
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.copy),
                label: Text(copyLabel),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: data));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(l.commonCopied)));
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
