import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import 'teili_logo.dart';

const _bitcoinOrange = Color(0xFFF7931A);

/// App info, a donation card (same layout as EmberSpark's) and the
/// open-source licenses.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const lnDonation =
      'LNURL1DP68GURN8GHJ7MRWVF5HGUEWW3EX2URWD93KKTNYV5HKCMN4WFK8QT63FPG4XJ65L3U6W3';

  /// On-chain address, the same as EmberSpark's.
  static const btcDonation = 'bc1qcvm7vc3cqt3dazjj9pqvxdg0pxuxf3jtdaf5la';
  static const githubUrl = 'https://github.com/TrepnickKev/Teili';

  Future<void> _copyBtc(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: btcDonation));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.aboutAddressCopied)),
    );
  }

  Future<void> _copyLn(BuildContext context, {String? message}) async {
    await Clipboard.setData(const ClipboardData(text: lnDonation));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message ?? AppLocalizations.of(context)!.aboutAddressCopied,
        ),
      ),
    );
  }

  /// Opens the repository in the browser. Without one, the link is copied
  /// instead.
  Future<void> _openGithub(BuildContext context) async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(githubUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (opened || !context.mounted) return;
    final message = AppLocalizations.of(context)!.aboutNoBrowser;
    await Clipboard.setData(const ClipboardData(text: githubUrl));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Hands the address to an installed Lightning wallet. Without one, the
  /// address is copied instead.
  Future<void> _donateLn(BuildContext context) async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('lightning:$lnDonation'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!opened && context.mounted) {
      await _copyLn(
        context,
        message: AppLocalizations.of(context)!.aboutNoWallet,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final grey = theme.textTheme.bodySmall?.color;
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsAbout)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Column(
              children: [
                const TeiliLogo(size: 96),
                const SizedBox(height: 12),
                const Text(
                  'Teili',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                FutureBuilder(
                  future: PackageInfo.fromPlatform(),
                  builder: (context, snap) => Text(
                    snap.hasData ? l.aboutVersion(snap.data!.version) : '',
                    style: TextStyle(color: grey),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l.aboutLicense,
                  style: TextStyle(color: grey, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(l.aboutDescription),
            const SizedBox(height: 24),
            _donateCard(context, l),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(l.aboutLicenses),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Teili',
                  applicationIcon: const Padding(
                    padding: EdgeInsets.all(8),
                    child: TeiliLogo(size: 64),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _donateCard(BuildContext context, AppLocalizations l) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.favorite, color: Colors.orangeAccent),
              const SizedBox(width: 8),
              Text(
                l.aboutSupport,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(l.aboutSupportText),
          const SizedBox(height: 16),
          Text(l.aboutDonate, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _donateLn(context),
            child: Row(
              children: [
                const Icon(Icons.bolt, color: _bitcoinOrange, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    lnDonation,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy),
                  tooltip: l.aboutCopyAddress,
                  onPressed: () => _copyLn(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.currency_bitcoin,
                color: _bitcoinOrange,
                size: 18,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: SelectableText(
                  btcDonation,
                  style: TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy),
                tooltip: l.aboutCopyAddress,
                onPressed: () => _copyBtc(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(l.aboutContributeOnGithub),
              onPressed: () => _openGithub(context),
            ),
          ),
        ],
      ),
    ),
  );
}
