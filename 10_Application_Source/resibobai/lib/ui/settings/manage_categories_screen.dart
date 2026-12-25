import 'package:flutter/material.dart';

import '../../app/app_dependencies.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/settings_models.dart';
import '../core/widgets/app_widgets.dart';
import 'category_name_dialog.dart';

/// Settings > Manage categories. Custom categories can be added, renamed and
/// deleted. Built-in categories are protected. Deleting a custom category
/// moves its screenshots to Others in one transaction; screenshots are kept.
class ManageCategoriesScreen extends StatefulWidget {
  const ManageCategoriesScreen({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<ManageCategoriesScreen> createState() => _ManageCategoriesScreenState();
}

class _ManageCategoriesScreenState extends State<ManageCategoriesScreen> {
  List<Category> _categories = const <Category>[];
  final Map<int, int> _counts = <int, int>{};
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
      final List<Category> categories =
          await widget.dependencies.screenshots.categories();
      final Map<int, int> counts = <int, int>{};
      for (final Category category in categories) {
        counts[category.id] = await widget.dependencies.screenshots
            .countForCategory(category.id);
      }
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _counts
          ..clear()
          ..addAll(counts);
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
        title: AppStrings.newCategory,
        confirmLabel: AppStrings.create,
        onSave: (String name) async {
          await widget.dependencies.screenshots.createCategory(name);
        },
      ),
    );
    if (created == true) _snack(AppStrings.categoryCreated);
  }

  Future<void> _rename(Category category) async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (_) => CategoryNameDialog(
        title: AppStrings.renameCategory,
        confirmLabel: AppStrings.save,
        initialName: category.name,
        onSave: (String name) async {
          await widget.dependencies.screenshots.renameCategory(
            category.id,
            name,
          );
        },
      ),
    );
    if (saved == true) _snack(AppStrings.categorySaved);
  }

  Future<void> _delete(Category category) async {
    final int affected;
    try {
      affected = await widget.dependencies.screenshots.countForCategory(
        category.id,
      );
    } catch (_) {
      _snack(AppStrings.categoryDeleteFailed);
      return;
    }
    if (!mounted) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.deleteCategoryTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('${category.name}\n\n${AppStrings.deleteCategoryMessage(affected)}'),
            const SizedBox(height: AppSpacing.sm),
            Text(
              AppStrings.deleteCategoryHint,
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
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
      await widget.dependencies.screenshots.deleteCategory(category.id);
      _snack(AppStrings.categoryDeleted);
    } catch (_) {
      _snack(AppStrings.categoryDeleteFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final double horizontal = AppSpacing.pageHorizontal(
      MediaQuery.sizeOf(context).width,
    );
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.manageCategories)),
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
                    label: AppStrings.newCategory,
                    icon: Icons.create_new_folder_outlined,
                    onPressed: _add,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: <Widget>[
                        for (int i = 0; i < _categories.length; i++) ...<Widget>[
                          _CategoryRow(
                            category: _categories[i],
                            count: _counts[_categories[i].id] ?? 0,
                            onRename: _rename,
                            onDelete: _delete,
                          ),
                          if (i != _categories.length - 1)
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

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.count,
    required this.onRename,
    required this.onDelete,
  });

  final Category category;
  final int count;
  final ValueChanged<Category> onRename;
  final ValueChanged<Category> onDelete;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final String subtitle =
        '${category.isBuiltIn ? AppStrings.builtIn : AppStrings.custom} · '
        '$count';
    return ListTile(
      minTileHeight: 56,
      leading: Icon(
        Icons.folder_rounded,
        color: category.isBuiltIn ? brand.textSecondary : brand.brandViolet,
      ),
      title: Text(category.name),
      subtitle: Text(subtitle),
      trailing: category.isBuiltIn
          ? Icon(Icons.lock_outline, size: 20, color: brand.textSecondary)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IconButton(
                  tooltip: AppStrings.renameCategory,
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => onRename(category),
                ),
                IconButton(
                  tooltip: AppStrings.deleteCategory,
                  icon: Icon(
                    Icons.delete_outline,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  onPressed: () => onDelete(category),
                ),
              ],
            ),
    );
  }
}
