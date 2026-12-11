import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/group_replica.dart';
import '../core/lightning.dart';
import '../core/split.dart';
import '../state/app_controller.dart';
import 'format.dart';

/// Lets the user set, change or remove their Lightning address.
Future<void> editLightningAddress(
  BuildContext context,
  AppController app,
) async {
  final text = await showDialog<String>(
    context: context,
    builder: (_) => _AddressDialog(initial: app.lightningAddress ?? ''),
  );
  if (text == null || !context.mounted) return;
  await app.setLightningAddress(text);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        app.lightningAddress == null
            ? 'Lightning address removed'
            : 'Your groups now show ${app.lightningAddress}',
      ),
    ),
  );
}

class _AddressDialog extends StatefulWidget {
  const _AddressDialog({required this.initial});
  final String initial;

  @override
  State<_AddressDialog> createState() => _AddressDialogState();
}

class _AddressDialogState extends State<_AddressDialog> {
  late final _field = TextEditingController(text: widget.initial);

  bool get _valid =>
      _field.text.trim().isEmpty ||
      normalizeLightningAddress(_field.text) != null;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Lightning address'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Optional. Members who owe you money can then pay you back with '
          'any Lightning wallet. Leave empty to remove it.',
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _field,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: InputDecoration(
            hintText: 'name@wallet.com',
            errorText: _valid ? null : 'Looks like name@domain',
          ),
          onChanged: (_) => setState(() {}),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _valid ? () => Navigator.pop(context, _field.text) : null,
        child: const Text('Save'),
      ),
    ],
  );
}

/// Pays [t] (owed by this phone's member) to the recipient's Lightning
/// address with a wallet app, then asks whether it went through and, if
/// so, records it in the group.
Future<void> payWithLightning(
  BuildContext context,
  AppController app,
  GroupReplica g, {
  required Transfer t,
  required String address,
  LightningPay? pay,
}) async {
  final s = g.state;
  final fiat = formatMoney(t.amount, s.currency);
  final to = s.members[t.to]?.name ?? '?';
  final navigator = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 20),
            Expanded(child: Text('Asking for an invoice…')),
          ],
        ),
      ),
    ),
  );
  final payment = await (pay ?? LightningPay()).prepare(
    address: address,
    minor: t.amount,
    currency: s.currency,
  );
  navigator.pop();
  if (!context.mounted) return;

  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Pay $to $fiat'),
      content: Text(
        payment.withAmount
            ? 'About ${_groupDigits(payment.sats!)} sats at the current '
                  'rate. That is an estimate: the exchange rate moves, so '
                  'it can differ slightly from $fiat.\n\nYour wallet opens '
                  'with the invoice for $address.'
            : 'Tabkin could not get an invoice with the amount. Your wallet '
                  'opens with $address: enter the amount there, $fiat in '
                  'sats.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Open wallet'),
        ),
      ],
    ),
  );
  if (go != true || !context.mounted) return;

  var opened = false;
  try {
    opened = await launchUrl(payment.uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  // Said inside the next dialog: a snackbar would sit hidden behind it.
  String? copied;
  if (!opened) {
    await Clipboard.setData(ClipboardData(text: payment.uri.path));
    copied = payment.withAmount
        ? 'No Lightning wallet was found, so the invoice was copied. Paste '
              'it into a wallet to pay.\n\n'
        : 'No Lightning wallet was found, so the address was copied. Pay '
              '$fiat to it from a wallet.\n\n';
  }
  if (!context.mounted) return;

  final paid = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: const Text('Did the payment go through?'),
      content: Text(
        '${copied ?? ''}If yes, Tabkin records that you paid $to $fiat, and '
        'the balances update for everyone in the group.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('No'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Yes, paid'),
        ),
      ],
    ),
  );
  if (paid != true) return;
  await app.recordSettlement(g, t);
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Recorded: you paid $to $fiat')));
  }
}

/// 61234 as "61,234".
String _groupDigits(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
