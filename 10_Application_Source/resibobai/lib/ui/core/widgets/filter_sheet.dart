import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/models/folder_models.dart';
import '../../../data/models/import_date_filter.dart';
import '../../../data/models/settings_models.dart';
import '../../../data/repositories/screenshot_repository.dart';
import 'app_widgets.dart';
import 'folder_picker_sheet.dart';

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
  ScreenshotRepository? repository,
}) {
  return showModalBottomSheet<FilterValues>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FilterSheet(
      categories: categories,
      folders: folders,
      initial: initial,
      repository: repository,
    ),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.categories,
    required this.folders,
    required this.initial,
    this.repository,
  });

  final List<Category> categories;
  final List<Folder> folders;
  final FilterValues initial;
  final ScreenshotRepository? repository;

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

  String _categoryValue() {
    if (_categoryId == null) return AppStrings.allCategories;
    for (final Category category in widget.categories) {
      if (category.id == _categoryId) return category.name;
    }
    return AppStrings.allCategories;
  }

  String _folderValue() {
    if (_unfiledOnly) return AppStrings.unfiled;
    if (_folderId == null) return AppStrings.allFolders;
    return _folderPath(_folderId!);
  }

  String _dateKey(ImportDatePreset preset) {
    switch (preset) {
      case ImportDatePreset.allTime:
        return 'filter-date-all';
      case ImportDatePreset.today:
        return 'filter-date-today';
      case ImportDatePreset.last7Days:
        return 'filter-date-last7';
      case ImportDatePreset.thisMonth:
        return 'filter-date-month';
      case ImportDatePreset.custom:
        return 'filter-date-custom';
    }
  }

  String _dateValue() {
    if (!_dateFilter.isActive) return AppStrings.dateFilterAllTime;
    return _dateFilter.label();
  }

  Future<void> _openCategorySelector() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppSheetHeader(
                title: AppStrings.category,
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: AppSpacing.sm),
              _TonalChoicePill(
                key: const ValueKey<String>('filter-category-all'),
                label: AppStrings.allCategories,
                selected: _categoryId == null,
                onTap: () {
                  setState(() => _categoryId = null);
                  Navigator.of(sheetContext).pop();
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final Category category in widget.categories) ...<Widget>[
                _TonalChoicePill(
                  key: ValueKey<String>('filter-category-${category.id}'),
                  label: category.name,
                  selected: _categoryId == category.id,
                  onTap: () {
                    setState(() => _categoryId = category.id);
                    Navigator.of(sheetContext).pop();
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _row({
    Key? key,
    required String label,
    required String value,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return Material(
      key: key,
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(label, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: brand.textSecondary),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AppSheetHeader(
              title: AppStrings.filterTitle,
              action: TextButton(
                key: const ValueKey<String>('filter-reset'),
                onPressed: _reset,
                child: const Text(AppStrings.reset),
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
                    _row(
                      key: const ValueKey<String>('filter-category-row'),
                      label: AppStrings.category,
                      value: _categoryValue(),
                      onTap: _openCategorySelector,
                    ),
                    const Divider(height: 1),
                    // Folder row offers All / Unfiled / picker.
                    _folderRow(),
                    const Divider(height: 1),
                    _row(
                      key: const ValueKey<String>('filter-date-row'),
                      label: AppStrings.importedDate,
                      value: _dateValue(),
                      onTap: _openDateSelector,
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  AppStrings.favoritesOnly,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            key: const ValueKey<String>('filter-favorites-only'),
                            value: _favoritesOnly,
                            onChanged: (bool value) =>
                                setState(() => _favoritesOnly = value),
                          ),
                        ],
                      ),
                    ),
                    if (_folderId != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              AppStrings.includeSubfolders,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                          Switch(
                            key: const ValueKey<String>('filter-include-subfolders'),
                            value: _includeSubfolders,
                            onChanged: (bool value) =>
                                setState(() => _includeSubfolders = value),
                          ),
                        ],
                      ),
                    ],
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

  Widget _folderRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _row(
          key: const ValueKey<String>('filter-folder-row'),
          label: AppStrings.folder,
          value: _folderValue(),
          onTap: _openFolderSelectorSheet,
        ),
        // Hidden option keys for compatibility with tests selecting a folder
        // directly are provided in the secondary selector.
      ],
    );
  }

  Future<void> _openFolderSelectorSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppSheetHeader(
                title: AppStrings.folder,
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: AppSpacing.sm),
              _TonalChoicePill(
                key: const ValueKey<String>('filter-folder-all'),
                label: AppStrings.allFolders,
                selected: _folderId == null && !_unfiledOnly,
                onTap: () {
                  _selectFolder(null, unfiled: false);
                  Navigator.of(sheetContext).pop();
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              _TonalChoicePill(
                key: const ValueKey<String>('filter-folder-unfiled'),
                label: AppStrings.unfiled,
                selected: _unfiledOnly,
                onTap: () {
                  _selectFolder(null, unfiled: true);
                  Navigator.of(sheetContext).pop();
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final Folder folder in _sortedFolders(widget.folders)) ...<Widget>[
                _TonalChoicePill(
                  key: ValueKey<String>('filter-folder-${folder.id}'),
                  label: _folderPath(folder.id),
                  selected: _folderId == folder.id,
                  onTap: () {
                    _selectFolder(folder.id, unfiled: false);
                    Navigator.of(sheetContext).pop();
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.sm),
              if (widget.repository != null)
                AppSecondaryButton(
                  label: 'Choose folder…',
                  icon: Icons.folder_open_outlined,
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    final FolderPickerSelection? selection = await showFolderPicker(
                      context,
                      repository: widget.repository!,
                      title: AppStrings.folder,
                      rootLabel: AppStrings.allFolders,
                      confirmLabel: AppStrings.apply,
                      initialFolderId: _folderId,
                    );
                    if (selection == null) return;
                    _selectFolder(selection.folderId, unfiled: false);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openDateSelector() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppSheetHeader(
                title: AppStrings.importedDate,
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final (ImportDatePreset preset, String label, ImportDateFilter filter)
                  in <(ImportDatePreset, String, ImportDateFilter)>[
                    (
                      ImportDatePreset.allTime,
                      AppStrings.dateFilterAllTime,
                      const ImportDateFilter.allTime(),
                    ),
                    (
                      ImportDatePreset.today,
                      AppStrings.dateFilterToday,
                      const ImportDateFilter.today(),
                    ),
                    (
                      ImportDatePreset.last7Days,
                      AppStrings.dateFilterLast7Days,
                      const ImportDateFilter.last7Days(),
                    ),
                    (
                      ImportDatePreset.thisMonth,
                      AppStrings.dateFilterThisMonth,
                      const ImportDateFilter.thisMonth(),
                    ),
                  ]) ...<Widget>[
                _TonalChoicePill(
                  key: ValueKey<String>(_dateKey(preset)),
                  label: label,
                  selected: _dateFilter.preset == preset,
                  onTap: () {
                    setState(() => _dateFilter = filter);
                    Navigator.of(sheetContext).pop();
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              _TonalChoicePill(
                key: const ValueKey<String>('filter-date-custom'),
                label: _dateFilter.preset == ImportDatePreset.custom
                    ? _dateFilter.label()
                    : AppStrings.dateFilterCustom,
                selected: _dateFilter.preset == ImportDatePreset.custom,
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  await _pickCustomRange();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Folder> _sortedFolders(List<Folder> folders) {
    final List<Folder> sorted = List<Folder>.of(folders)
      ..sort((a, b) {
        final int byPath = _folderPath(a.id).compareTo(_folderPath(b.id));
        return byPath != 0 ? byPath : a.id.compareTo(b.id);
      });
    return sorted;
  }

  // Keys used by tests expect filter-category-all etc. The date keys in old
  // tests used filter-date-today etc; keep those.
}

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
    final Duration motion = AppMotion.resolve(
      context,
      const Duration(milliseconds: 180),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: onTap,
          child: AnimatedContainer(
            duration: motion,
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
                  ? scheme.primaryContainer
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(
                color: selected ? Colors.transparent : brand.divider,
              ),
            ),
            child: AnimatedDefaultTextStyle(
              duration: motion,
              curve: Curves.easeOut,
              style: (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
                  .copyWith(
                    color: selected
                        ? scheme.onPrimaryContainer
                        : brand.textPrimary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
