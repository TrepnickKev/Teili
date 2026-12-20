import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/group_replica.dart';
import '../core/lightning.dart';
import '../core/split.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';
import 'close_route.dart';
import 'format.dart';
import 'qr_scan_screen.dart';

/// Lets the user set, change or remove their Lightning address or LNURL.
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
  final l = AppLocalizations.of(context)!;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        app.lightningAddress == null
            ? l.lightningRemoved
            : l.lightningGroupsNowShow(shortPayTarget(app.lightningAddress!)),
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
  late final _field = TextEditingController(text: _shown(widget.initial));

  /// The field shows an LNURL in upper case, as wallets write it.
  static String _shown(String t) => isLnurl(t) ? t.toUpperCase() : t;

  /// Shown instead of the format hint after a paste, scan or check that
  /// did not work out.
  String? _problem;
  bool _checking = false;

  void _take(String? text) {
    if (text == null || !mounted) return;
    final l = AppLocalizations.of(context)!;
    setState(() {
      final target = normalizePayTarget(text);
      if (target == null) {
        _problem = l.lightningNotFound;
      } else {
        _field.text = _shown(target);
        _problem = null;
      }
    });
  }

  Future<void> _paste() async =>
      _take((await Clipboard.getData(Clipboard.kTextPlain))?.text);

  Future<void> _scan() async => _take(
    await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => QrScanScreen(
          title: AppLocalizations.of(context)!.lightningScanTitle,
        ),
      ),
    ),
  );

  bool get _valid =>
      _field.text.trim().isEmpty || normalizePayTarget(_field.text) != null;

  Future<void> _save() async {
    final l = AppLocalizations.of(context)!;
    final target = normalizePayTarget(_field.text);
    if (target == null) {
      Navigator.pop(context, '');
      return;
    }
    setState(() => _checking = true);
    final result = await LightningPay().check(target);
    if (!mounted) return;
    switch (result) {
      case TargetOk(:final target):
        closeRoute(context, target);
      case TargetNotPay():
        setState(() {
          _checking = false;
          _problem = l.lightningNotPayRequest;
        });
      case TargetUnreachable():
        setState(() {
          _checking = false;
          _problem = l.lightningUnreachable;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l.settingsLightningAddress),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l.lightningDialogText),
          const SizedBox(height: 8),
          TextField(
            controller: _field,
            autofocus: true,
            enabled: !_checking,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(
              hintText: 'name@wallet.com',
              errorText: _problem ?? (_valid ? null : l.lightningFormatHint),
              errorMaxLines: 3,
            ),
            onChanged: (_) => setState(() => _problem = null),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton.icon(
                icon: const Icon(Icons.content_paste),
                label: Text(l.commonPaste),
                onPressed: _checking ? null : _paste,
              ),
              TextButton.icon(
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(l.commonScanQr),
                onPressed: _checking ? null : _scan,
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: _valid && !_checking ? _save : null,
          child: _checking
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l.commonSave),
        ),
      ],
    );
  }
}

/// Pays [t] (owed by this phone's member) to the recipient's Lightning
/// address with a wallet app, then asks whether it went through and, if
/// so, records it in the group.
Future<void> payWithLightning(
  BuildContext context,
  AppController app,
  GroupReplica g, {
  required Transfer t,
  required String target,
  LightningPay? pay,
}) async {
  final shown = shortPayTarget(target);
  final l = AppLocalizations.of(context)!;
  final s = g.state;
  final fiat = formatMoney(t.amount, s.currency, l);
  final to = s.members[t.to]?.name ?? '?';
  final navigator = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Expanded(child: Text(l.lightningAskingInvoice)),
          ],
        ),
      ),
    ),
  );
  final payment = await (pay ?? LightningPay()).prepare(
    target: target,
    minor: t.amount,
    currency: s.currency,
  );
  navigator.pop();
  if (!context.mounted) return;

  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.lightningPayTitle(to, fiat)),
      content: Text(
        payment.withAmount
            ? l.lightningPayEstimate(
                _groupDigits(payment.sats!, l),
                fiat,
                shown,
              )
            : l.lightningPayNoInvoice(shown, fiat),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l.lightningOpenWallet),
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
    copied =
        '${payment.withAmount ? l.lightningInvoiceCopied : l.lightningAddressCopied(fiat)}'
        '\n\n';
  }
  if (!context.mounted) return;

  final paid = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: Text(l.lightningDidPay),
      content: Text('${copied ?? ''}${l.lightningDidPayText(to, fiat)}'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.commonNo),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l.lightningYesPaid),
        ),
      ],
    ),
  );
  if (paid != true) return;
  await app.recordSettlement(g, t);
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l.lightningRecorded(to, fiat))));
  }
}

/// 61234 as "61,234", or "61.234" in German.
String _groupDigits(int n, AppLocalizations l) =>
    NumberFormat.decimalPattern(l.localeName).format(n);
