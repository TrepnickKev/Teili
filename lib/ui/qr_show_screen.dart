import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Shows a QR code for another phone to scan, with a copy button as a
/// fallback for sending it through a messenger.
class QrShowScreen extends StatelessWidget {
  const QrShowScreen({
    super.key,
    required this.title,
    required this.data,
    required this.explanation,
    this.copyLabel = 'Copy as link',
    this.warning,
    this.showText = false,
  });

  /// Also prints [data] under the QR code, for typing it over by hand.
  final bool showText;

  final String title;
  final String data;
  final String explanation;
  final String copyLabel;

  /// Shown in a highlighted box under the explanation.
  final String? warning;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: QrImageView(data: data, size: 280),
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
        Center(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.copy),
            label: Text(copyLabel),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: data));
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Copied')));
              }
            },
          ),
        ),
      ],
    ),
  );
}
