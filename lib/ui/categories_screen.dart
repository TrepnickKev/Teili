import 'package:material_ui/material_ui.dart';

import '../core/group_state.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';

/// The bill categories of a group, where any member can rename one. A
/// rename shows on every bill in it.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key, required this.app, required this.groupId});
  final AppController app;
  final String groupId;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.groupCategories)),
      body: ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final s = app.group(groupId)?.state;
          final categories = s?.categories ?? const <Category>[];
          if (s == null || categories.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(l.categoriesEmpty, textAlign: TextAlign.center),
              ),
            );
          }
          final joined = s.isActiveMember(app.me.publicKeyHex);
          final usage = s.categoryUsage;
          return ListView(
            children: [
              for (final c in categories)
                ListTile(
                  leading: const Icon(Icons.label_outline),
                  title: Text(c.name),
                  subtitle: Text(l.billCount(usage[c.id] ?? 0)),
                  trailing: joined ? const Icon(Icons.edit_outlined) : null,
                  onTap: joined ? () => rename(context, c) : null,
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> rename(BuildContext context, Category c) async {
    final l = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: c.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.categoryRename),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: maxCategoryLength,
          textCapitalization: TextCapitalization.sentences,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    final g = app.group(groupId);
    if (name == null || g == null || categoryKey(name).isEmpty) return;
    if (name.trim() == c.name) return;
    final other = g.state.categoryNamed(name);
    if (other != null && other.id != c.id && context.mounted) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l.categoryMergeTitle),
          content: Text(l.categoryMergeText(other.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.categoryMerge),
            ),
          ],
        ),
      );
      if (ok != true) return;
      // The other category's spelling wins, so its bills look the same.
      await app.renameCategory(g, c.id, other.name);
      return;
    }
    await app.renameCategory(g, c.id, name);
  }
}
