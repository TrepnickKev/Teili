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
  });

  final String title;
  final String data;
  final String explanation;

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
        const SizedBox(height: 24),
        Text(explanation, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        Center(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('Copy as link'),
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
