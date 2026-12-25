import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/models/folder_models.dart';
import '../../../data/models/import_date_filter.dart';
import '../../../data/models/settings_models.dart';

/// Filter state shared by the Library and Search filter sheets.
class FilterValues {
  const FilterValues({
    this.categoryId,
    this.folderId,
    this.unfiledOnly = false,
    this.includeSubfolders = false,
    this.favoritesOnly = false,
    this.dateFilter = const ImportDateFilter.allTime(),
  });

  final int? categoryId;
  final int? folderId;
  final bool unfiledOnly;
  final bool includeSubfolders;
  final bool favoritesOnly;
  final ImportDateFilter dateFilter;

  bool get hasActiveFilters =>
      categoryId != null ||
      folderId != null ||
      unfiledOnly ||
      favoritesOnly ||
      dateFilter.isActive;
}

/// One consistent filter sheet for Library and Search. Apply commits the
/// draft, Cancel discards it and Reset returns the draft to defaults (Apply is
/// still required).
Future<FilterValues?> showFilterSheet(
  BuildContext context, {
  required List<Category> categories,
  required List<Folder> folders,
  required FilterValues initial,
}) {
  return showModalBottomSheet<FilterValues>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FilterSheet(
      categories: categories,
      folders: folders,
      initial: initial,
    ),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.categories,
    required this.folders,
    required this.initial,
  });

  final List<Category> categories;
  final List<Folder> folders;
  final FilterValues initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  int? _categoryId;
  int? _folderId;
  bool _unfiledOnly = false;
  bool _includeSubfolders = false;
  bool _favoritesOnly = false;
  ImportDateFilter _dateFilter = const ImportDateFilter.allTime();

  @override
  void initState() {
    super.initState();
    _categoryId = widget.initial.categoryId;
    if (widget.initial.unfiledOnly) {
      _unfiledOnly = true;
      _folderId = null;
    } else {
      _folderId = widget.initial.folderId;
      _unfiledOnly = false;
    }
    _includeSubfolders = _folderId != null && widget.initial.includeSubfolders;
    _favoritesOnly = widget.initial.favoritesOnly;
    _dateFilter = widget.initial.dateFilter;
  }

  void _reset() {
    setState(() {
      _categoryId = null;
      _folderId = null;
      _unfiledOnly = false;
      _includeSubfolders = false;
      _favoritesOnly = false;
      _dateFilter = const ImportDateFilter.allTime();
    });
  }

  void _selectFolder(int? folderId, {required bool unfiled}) {
    setState(() {
      _folderId = unfiled ? null : folderId;
      _unfiledOnly = unfiled;
      if (_folderId == null) _includeSubfolders = false;
    });
  }

  Future<void> _pickCustomRange() async {
    final DateTime now = DateTime.now();
    final ImportDateFilter current = _dateFilter;
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: current.preset == ImportDatePreset.custom
          ? DateTimeRange(start: current.start!, end: current.end!)
          : null,
      helpText: AppStrings.dateFilterCustom,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dateFilter = ImportDateFilter.custom(
        start: picked.start,
        end: picked.end,
      );
    });
  }

  String _folderPath(int folderId) {
    final List<String> names = <String>[];
    final Set<int> seen = <int>{};
    int? current = folderId;
    while (current != null && seen.add(current)) {
      Folder? match;
      for (final Folder folder in widget.folders) {
        if (folder.id == current) {
          match = folder;
          break;
        }
      }
      if (match == null) break;
      names.insert(0, match.name);
      current = match.parentId;
    }
    return names.join(' > ');
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.sm),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: AppBrandColors.of(context).textSecondary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final ImportDateFilter customFilter =
        _dateFilter.preset == ImportDatePreset.custom
        ? _dateFilter
        : const ImportDateFilter.allTime();
    final List<Folder> sorted = List<Folder>.of(widget.folders)
      ..sort((a, b) {
        final int byPath = _folderPath(a.id).compareTo(_folderPath(b.id));
        return byPath != 0 ? byPath : a.id.compareTo(b.id);
      });
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.sm,
                AppSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        AppStrings.filterTitle,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey<String>('filter-reset'),
                    onPressed: _reset,
                    child: const Text(AppStrings.reset),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _sectionLabel(context, AppStrings.category),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        _TonalChoicePill(
                          key: const ValueKey<String>('filter-category-all'),
                          label: AppStrings.allCategories,
                          selected: _categoryId == null,
                          onTap: () => setState(() => _categoryId = null),
                        ),
                        for (final Category category in widget.categories)
                          _TonalChoicePill(
                            key: ValueKey<String>(
                              'filter-category-${category.id}',
                            ),
                            label: category.name,
                            selected: _categoryId == category.id,
                            onTap: () =>
                                setState(() => _categoryId = category.id),
                          ),
                      ],
                    ),
                    _sectionLabel(context, AppStrings.folder),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        _TonalChoicePill(
                          key: const ValueKey<String>('filter-folder-all'),
                          label: AppStrings.allFolders,
                          selected: _folderId == null && !_unfiledOnly,
                          onTap: () =>
                              _selectFolder(null, unfiled: false),
                        ),
                        _TonalChoicePill(
                          key: const ValueKey<String>('filter-folder-unfiled'),
                          label: AppStrings.unfiled,
                          selected: _unfiledOnly,
                          onTap: () => _selectFolder(null, unfiled: true),
                        ),
                        for (final Folder folder in sorted)
                          _TonalChoicePill(
                            key: ValueKey<String>(
                              'filter-folder-${folder.id}',
                            ),
                            label: _folderPath(folder.id),
                            selected: _folderId == folder.id,
                            onTap: () =>
                                _selectFolder(folder.id, unfiled: false),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      margin: EdgeInsets.zero,
                      child: SwitchListTile(
                        key: const ValueKey<String>(
                          'filter-include-subfolders',
                        ),
                        minTileHeight: AppSizes.minTouchTarget + 8,
                        title: const Text(AppStrings.includeSubfolders),
                        secondary: const Icon(Icons.account_tree_outlined),
                        value: _folderId != null && _includeSubfolders,
                        onChanged: _folderId == null
                            ? null
                            : (bool value) => setState(
                                () => _includeSubfolders = value,
                              ),
                      ),
                    ),
                    _sectionLabel(context, AppStrings.importedDate),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        _TonalChoicePill(
                          key: const ValueKey<String>('filter-date-all'),
                          label: AppStrings.dateFilterAllTime,
                          selected:
                              _dateFilter.preset == ImportDatePreset.allTime,
                          onTap: () => setState(
                            () => _dateFilter = const ImportDateFilter.allTime(),
                          ),
                        ),
                        _TonalChoicePill(
                          key: const ValueKey<String>('filter-date-today'),
                          label: AppStrings.dateFilterToday,
                          selected: _dateFilter.preset == ImportDatePreset.today,
                          onTap: () => setState(
                            () => _dateFilter = const ImportDateFilter.today(),
                          ),
                        ),
                        _TonalChoicePill(
                          key: const ValueKey<String>('filter-date-last7'),
                          label: AppStrings.dateFilterLast7Days,
                          selected:
                              _dateFilter.preset == ImportDatePreset.last7Days,
                          onTap: () => setState(
                            () =>
                                _dateFilter = const ImportDateFilter.last7Days(),
                          ),
                        ),
                        _TonalChoicePill(
                          key: const ValueKey<String>('filter-date-month'),
                          label: AppStrings.dateFilterThisMonth,
                          selected:
                              _dateFilter.preset == ImportDatePreset.thisMonth,
                          onTap: () => setState(
                            () =>
                                _dateFilter = const ImportDateFilter.thisMonth(),
                          ),
                        ),
                        _TonalChoicePill(
                          key: const ValueKey<String>('filter-date-custom'),
                          label: customFilter.isActive
                              ? customFilter.label()
                              : AppStrings.dateFilterCustom,
                          selected: customFilter.isActive,
                          onTap: _pickCustomRange,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      margin: EdgeInsets.zero,
                      child: SwitchListTile(
                        key: const ValueKey<String>('filter-favorites-only'),
                        minTileHeight: AppSizes.minTouchTarget + 8,
                        title: const Text(AppStrings.favoritesOnly),
                        secondary: const Icon(Icons.star_outline_rounded),
                        value: _favoritesOnly,
                        onChanged: (bool value) =>
                            setState(() => _favoritesOnly = value),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      AppStrings.filterScopeHint,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: brand.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextButton(
                      key: const ValueKey<String>('filter-cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(AppStrings.cancel),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey<String>('filter-apply'),
                      onPressed: () => Navigator.of(context).pop(
                        FilterValues(
                          categoryId: _categoryId,
                          folderId: _folderId,
                          unfiledOnly: _unfiledOnly,
                          includeSubfolders:
                              _folderId != null && _includeSubfolders,
                          favoritesOnly: _favoritesOnly,
                          dateFilter: _dateFilter,
                        ),
                      ),
                      child: const Text(AppStrings.apply),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact tonal choice used in the shared filter sheet.
class _TonalChoicePill extends StatelessWidget {
  const _TonalChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            constraints: const BoxConstraints(
              minHeight: AppSizes.minTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.secondaryContainer
                  : scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              style:
                  (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
                      .copyWith(
                        color: selected
                            ? scheme.onSecondaryContainer
                            : brand.textSecondary,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
              child: Align(
                alignment: Alignment.center,
                widthFactor: 1,
                child: Text(label),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
