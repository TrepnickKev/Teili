import 'package:material_ui/material_ui.dart';

import '../core/invite.dart';
import '../state/app_controller.dart';
import 'avatar.dart';
import 'format.dart';
import 'settings_screen.dart';
import 'group_screen.dart';
import 'paste_code_dialog.dart';
import 'qr_scan_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.app});
  final AppController app;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    builder: (context, _) {
      final groups = app.groups;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Tabkin'),
          actions: [
            IconButton(
              tooltip: 'Join a group',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => _join(context),
            ),
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(app: app),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () => _editName(context),
                child: MemberAvatar(app.me.publicKeyHex, size: 36),
              ),
            ),
          ],
        ),
        body: groups.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No groups yet.\nCreate one, or join with an invite from a '
                    'friend.\n\nGroups are stored only on their members\' '
                    'phones.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView(
                children: [
                  for (final g in groups)
                    Builder(
                      builder: (context) {
                        final s = g.state;
                        final joined = s.isActiveMember(app.me.publicKeyHex);
                        final range = s.billDateRange;
                        return ListTile(
                          leading: const Icon(Icons.group),
                          title: Text(s.name.isEmpty ? 'Joining…' : s.name),
                          isThreeLine: joined && range != null,
                          subtitle: Text(
                            !joined
                                ? 'Waiting for the first sync with a member'
                                : '${s.activeMembers.length} members · '
                                      '${s.expenses.length} bills'
                                      '${range == null ? '' : '\n${formatDateRange(range.$1, range.$2)}'}',
                          ),
                          onTap: () {
                            // Fetch the latest changes while the group opens.
                            app.syncGroupInBackground(g).ignore();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    GroupScreen(app: app, groupId: g.groupId),
                              ),
                            );
                          },
                        );
                      },
                    ),
                ],
              ),
        floatingActionButton: FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: const Text('New group'),
          onPressed: () => _create(context),
        ),
      );
    },
  );

  Future<void> _create(BuildContext context) async {
    final name = TextEditingController();
    final currency = TextEditingController(text: 'EUR');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New group'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Name (e.g. Lisbon trip, Flat)',
              ),
            ),
            TextField(
              controller: currency,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Currency'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    final g = await app.createGroup(
      name.text,
      currency.text.trim().toUpperCase(),
    );
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupScreen(app: app, groupId: g.groupId),
      ),
    );
  }

  Future<void> _join(BuildContext context) async {
    final how = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: const Text('Scan invite QR code'),
              onTap: () => Navigator.pop(context, 'scan'),
            ),
            ListTile(
              leading: const Icon(Icons.content_paste),
              title: const Text('Paste invite link'),
              onTap: () => Navigator.pop(context, 'paste'),
            ),
          ],
        ),
      ),
    );
    if (how == null || !context.mounted) return;
    final text = how == 'paste'
        ? await showPasteCodeDialog(
            context,
            title: 'Paste invite link',
            hint: 'tabkin://invite?d=…',
            isValid: (t) => Invite.tryDecode(t) != null,
          )
        : await Navigator.of(context).push<String>(
            MaterialPageRoute(
              builder: (_) => const QrScanScreen(title: 'Scan invite'),
            ),
          );
    if (text == null || !context.mounted) return;
    final invite = Invite.tryDecode(text);
    if (invite == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That is not a Tabkin invite')),
      );
      return;
    }
    final (g, result) = await app.joinFromInvite(invite);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result == null
              ? 'Joined. The bills arrive at the next sync with a member.'
              : 'Joined and synced ${result.received} entries.',
        ),
      ),
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroupScreen(app: app, groupId: g.groupId),
      ),
    );
  }

  Future<void> _editName(BuildContext context) async {
    final c = TextEditingController(text: app.displayName);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context, c.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await app.setDisplayName(name);
    }
  }
}
