import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const _bitcoinOrange = Color(0xFFF7931A);

/// App info, a donation card (same layout as EmberSpark's) and the
/// open-source licenses.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const lnDonation =
      'LNURL1DP68GURN8GHJ7MRWVF5HGUEWW3EX2URWD93KKTNYV5HKCMN4WFK8QT63FPG4XJ65L3U6W3';

  /// On-chain address, the same as EmberSpark's.
  static const btcDonation = 'bc1qcvm7vc3cqt3dazjj9pqvxdg0pxuxf3jtdaf5la';

  Future<void> _copyBtc(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: btcDonation));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Address copied')));
  }

  Future<void> _copyLn(BuildContext context, {String? message}) async {
    await Clipboard.setData(const ClipboardData(text: lnDonation));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message ?? 'Address copied')));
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
        message: 'No Lightning wallet found. Address copied.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grey = theme.textTheme.bodySmall?.color;
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Column(
              children: [
                const Text(
                  'Tabkin',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                FutureBuilder(
                  future: PackageInfo.fromPlatform(),
                  builder: (context, snap) => Text(
                    snap.hasData ? 'Version ${snap.data!.version}' : '',
                    style: TextStyle(color: grey),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Licensed under the GNU GPL v3',
                  style: TextStyle(color: grey, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Tabkin splits bills within a group. Each group lives only on '
              'its members\' phones and syncs directly between them, or '
              'through Nostr relays that only see encrypted data. There is no '
              'account and no Tabkin server. Once every member deletes a '
              'group, it is gone.',
            ),
            const SizedBox(height: 24),
            _donateCard(context),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Open-source licenses'),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Tabkin',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _donateCard(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.favorite, color: Colors.orangeAccent),
              SizedBox(width: 8),
              Text(
                'Support development',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Tabkin is built and maintained in spare time. If it makes '
            'splitting bills with friends easier, consider tossing a few sats '
            'via Lightning or Bitcoin. Every bit keeps the project alive. Thank you!',
          ),
          const SizedBox(height: 16),
          Text(
            'Donate via Lightning or Bitcoin',
            style: Theme.of(context).textTheme.titleSmall,
          ),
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
                  tooltip: 'Copy address',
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
                tooltip: 'Copy address',
                onPressed: () => _copyBtc(context),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
