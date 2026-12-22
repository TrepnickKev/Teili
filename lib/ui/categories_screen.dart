import 'package:material_ui/material_ui.dart';

import '../core/group_state.dart';
import '../l10n/app_localizations.dart';
import '../state/app_controller.dart';

enum _Action { rename, merge, remove }

/// The bill categories of a group, where any member adds, renames, merges
/// or removes one. A rename or merge shows on every bill in it, a removal
/// leaves its bills without a category.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key, required this.app, required this.groupId});
  final AppController app;
  final String groupId;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final s = app.group(groupId)?.state;
        final categories = s?.categories ?? const <Category>[];
        final joined = s != null && s.isActiveMember(app.me.publicKeyHex);
        final usage = s?.categoryUsage ?? const <String, int>{};
        return Scaffold(
          appBar: AppBar(title: Text(l.groupCategories)),
          floatingActionButton: joined
              ? FloatingActionButton(
                  tooltip: l.categoryNew,
                  onPressed: () => add(context),
                  child: const Icon(Icons.add),
                )
              : null,
          body: categories.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(l.categoriesEmpty, textAlign: TextAlign.center),
                  ),
                )
              : ListView(
                  // Room for the + below the last row.
                  padding: const EdgeInsets.only(bottom: 88),
                  children: [
                    for (final c in categories)
                      ListTile(
                        leading: const Icon(Icons.label_outline),
                        title: Text(c.name),
                        subtitle: Text(l.billCount(usage[c.id] ?? 0)),
                        trailing: joined
                            ? PopupMenuButton<_Action>(
                                tooltip: l.categoryActions(c.name),
                                onSelected: (a) => switch (a) {
                                  _Action.rename => rename(context, c),
                                  _Action.merge => merge(context, c),
                                  _Action.remove => remove(context, c),
                                },
                                itemBuilder: (context) => [
                                  PopupMenuItem(
                                    value: _Action.rename,
                                    child: ListTile(
                                      leading: const Icon(Icons.edit_outlined),
                                      title: Text(l.categoryRenameAction),
                                    ),
                                  ),
                                  if (categories.length > 1)
                                    PopupMenuItem(
                                      value: _Action.merge,
                                      child: ListTile(
                                        leading: const Icon(
                                          Icons.merge_type_outlined,
                                        ),
                                        title: Text(l.categoryMergeInto),
                                      ),
                                    ),
                                  PopupMenuItem(
                                    value: _Action.remove,
                                    child: ListTile(
                                      leading: const Icon(Icons.delete_outline),
                                      title: Text(l.categoryRemove),
                                    ),
                                  ),
                                ],
                              )
                            : null,
                        onTap: joined ? () => rename(context, c) : null,
                      ),
                  ],
                ),
        );
      },
    );
  }

  /// Asks for a name, prefilled with [initial], under [title].
  Future<String?> _askName(
    BuildContext context,
    String title,
    String action, {
    String? initial,
  }) {
    final l = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: maxCategoryLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l.categoryName),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(action),
          ),
        ],
      ),
    );
  }

  void _tell(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> add(BuildContext context) async {
    final l = AppLocalizations.of(context)!;
    final name = await _askName(context, l.categoryNew, l.commonCreate);
    final g = app.group(groupId);
    if (name == null || g == null || categoryKey(name).isEmpty) return;
    final existing = g.state.categoryNamed(name);
    if (existing != null) {
      if (context.mounted) _tell(context, l.categoryExists(existing.name));
      return;
    }
    await app.addCategory(g, name);
  }

  Future<void> rename(BuildContext context, Category c) async {
    final l = AppLocalizations.of(context)!;
    final name = await _askName(
      context,
      l.categoryRename,
      l.commonSave,
      initial: c.name,
    );
    final g = app.group(groupId);
    if (name == null || g == null || categoryKey(name).isEmpty) return;
    if (name.trim() == c.name) return;
    final other = g.state.categoryNamed(name);
    if (other != null && other.id != c.id && context.mounted) {
      final ok = await _confirm(
        context,
        l.categoryMergeTitle,
        l.categoryMergeText(other.name),
        l.categoryMerge,
      );
      if (ok != true) return;
      // The other category's spelling wins, so its bills look the same.
      await app.renameCategory(g, c.id, other.name);
      return;
    }
    await app.renameCategory(g, c.id, name);
  }

  /// Moves every bill of [c] into another category, chosen from a list.
  /// This is a rename to the other's name, which every phone folds the
  /// same way.
  Future<void> merge(BuildContext context, Category c) async {
    final l = AppLocalizations.of(context)!;
    final s = app.group(groupId)?.state;
    if (s == null) return;
    final usage = s.categoryUsage;
    final target = await showDialog<Category>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l.categoryMergePick(c.name)),
        children: [
          for (final o in s.categories)
            if (o.id != c.id)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, o),
                child: ListTile(
                  leading: const Icon(Icons.label_outline),
                  title: Text(o.name),
                  subtitle: Text(l.billCount(usage[o.id] ?? 0)),
                ),
              ),
        ],
      ),
    );
    if (target == null || !context.mounted) return;
    final ok = await _confirm(
      context,
      l.categoryMergeTitle,
      l.categoryMergeMoves(usage[c.id] ?? 0, c.name, target.name),
      l.categoryMerge,
    );
    final g = app.group(groupId);
    if (ok != true || g == null) return;
    // Merged meanwhile, or removed, by another phone.
    if (g.state.category(target.id) == null) return;
    await app.renameCategory(g, c.id, g.state.category(target.id)!.name);
  }

  Future<void> remove(BuildContext context, Category c) async {
    final l = AppLocalizations.of(context)!;
    final uses = app.group(groupId)?.state.categoryUses(c.id) ?? 0;
    final ok = await _confirm(
      context,
      l.categoryRemoveTitle(c.name),
      l.categoryRemoveText(uses),
      l.categoryRemove,
    );
    final g = app.group(groupId);
    if (ok != true || g == null || g.state.category(c.id) == null) return;
    await app.removeCategory(g, c.id);
  }

  Future<bool?> _confirm(
    BuildContext context,
    String title,
    String text,
    String action,
  ) => showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n(context).commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );

  static AppLocalizations l10n(BuildContext context) =>
      AppLocalizations.of(context)!;
}
