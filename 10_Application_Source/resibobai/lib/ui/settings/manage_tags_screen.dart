import 'package:flutter/material.dart';

import '../../app/app_dependencies.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/utils/category_rules.dart';
import '../../data/models/tag.dart';
import '../core/widgets/app_widgets.dart';
import 'category_name_dialog.dart';

/// Settings > Manage tags. Add, rename and delete reusable tags. Deleting a
/// tag removes its links only; screenshots and their data are kept.
class ManageTagsScreen extends StatefulWidget {
  const ManageTagsScreen({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<ManageTagsScreen> createState() => _ManageTagsScreenState();
}

class _ManageTagsScreenState extends State<ManageTagsScreen> {
  List<TagCount> _rows = const <TagCount>[];
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    widget.dependencies.screenshots.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.dependencies.screenshots.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final List<TagCount> rows =
          await widget.dependencies.screenshots.tagCounts();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
        _error = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _add() async {
    final bool? created = await showDialog<bool>(
      context: context,
      builder: (_) => CategoryNameDialog(
        title: AppStrings.newTag,
        confirmLabel: AppStrings.create,
        labelText: AppStrings.tagNameLabel,
        validator: validateTagName,
        maxLength: tagNameMaxLength,
        onSave: (String name) async {
          await widget.dependencies.screenshots.createTag(name);
        },
      ),
    );
    if (created == true) _snack(AppStrings.tagCreated);
  }

  Future<void> _rename(Tag tag) async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (_) => CategoryNameDialog(
        title: AppStrings.renameTag,
        confirmLabel: AppStrings.save,
        initialName: tag.name,
        labelText: AppStrings.tagNameLabel,
        validator: validateTagName,
        maxLength: tagNameMaxLength,
        onSave: (String name) async {
          await widget.dependencies.screenshots.renameTag(tag.id, name);
        },
      ),
    );
    if (saved == true) _snack(AppStrings.tagSaved);
  }

  Future<void> _delete(TagCount row) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.deleteTagTitle),
        content: Text(
          '${row.tag.name}\n\n${AppStrings.deleteTagMessage(row.count)}',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.dependencies.screenshots.deleteTag(row.tag.id);
      _snack(AppStrings.tagDeleted);
    } catch (_) {
      _snack(AppStrings.tagDeleteFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final double horizontal = AppSpacing.pageHorizontal(
      MediaQuery.sizeOf(context).width,
    );
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.manageTags)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error
            ? AppEmptyState(
                icon: Icons.error_outline,
                title: AppStrings.genericError,
                action: AppSecondaryButton(
                  label: AppStrings.retry,
                  onPressed: _load,
                ),
              )
            : ListView(
                padding: EdgeInsets.fromLTRB(
                  horizontal,
                  AppSpacing.lg,
                  horizontal,
                  AppSpacing.xxl,
                ),
                children: <Widget>[
                  AppPrimaryButton(
                    label: AppStrings.newTag,
                    icon: Icons.add,
                    onPressed: _add,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (_rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                      child: AppEmptyState(
                        icon: Icons.sell_outlined,
                        title: AppStrings.noTagsYet,
                        message: AppStrings.addTags,
                      ),
                    )
                  else
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: <Widget>[
                          for (int i = 0; i < _rows.length; i++) ...<Widget>[
                            ListTile(
                              minTileHeight: 56,
                              leading: Icon(
                                Icons.sell_outlined,
                                color: brand.textSecondary,
                              ),
                              title: Text(_rows[i].tag.name),
                              subtitle: Text(
                                '${_rows[i].count} ${AppStrings.savedScreenshots.toLowerCase()}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  IconButton(
                                    tooltip: AppStrings.renameTag,
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () => _rename(_rows[i].tag),
                                  ),
                                  IconButton(
                                    tooltip: AppStrings.deleteTagTitle,
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.error,
                                    ),
                                    onPressed: () => _delete(_rows[i]),
                                  ),
                                ],
                              ),
                            ),
                            if (i != _rows.length - 1)
                              Divider(color: brand.divider, height: 1),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
