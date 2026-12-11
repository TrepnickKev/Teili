import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// Lets the user paste a link someone sent them (invite or sync code)
/// instead of scanning its QR code. Pre-fills the field from the clipboard
/// when the clipboard holds a matching link. Returns the text, or null.
Future<String?> showPasteCodeDialog(
  BuildContext context, {
  required String title,
  required String hint,
  required bool Function(String text) isValid,
}) async {
  final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
  if (!context.mounted) return null;
  final controller = TextEditingController(
    text: clip != null && isValid(clip) ? clip : '',
  );
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final l = AppLocalizations.of(context)!;
        final text = controller.text.trim();
        final valid = isValid(text);
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
              hintText: hint,
              errorText: text.isEmpty || valid ? null : l.pasteNotValidLink,
              suffixIcon: IconButton(
                tooltip: l.commonPaste,
                icon: const Icon(Icons.content_paste),
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  controller.text = data?.text?.trim() ?? '';
                  setState(() {});
                },
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l.commonCancel),
            ),
            FilledButton(
              onPressed: valid ? () => Navigator.pop(context, text) : null,
              child: Text(l.commonContinue),
            ),
          ],
        );
      },
    ),
  );
}
