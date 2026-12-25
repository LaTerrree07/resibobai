import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/import_date_filter.dart';
import '../../data/models/settings_models.dart';

/// Filter values chosen in the Library filter sheet.
class LibraryFilterValues {
  const LibraryFilterValues({
    required this.categoryId,
    required this.favoritesOnly,
    required this.dateFilter,
  });

  final int? categoryId;
  final bool favoritesOnly;
  final ImportDateFilter dateFilter;
}

/// Opens the Library filter sheet. Apply commits the draft, Cancel discards
/// it and Reset returns the draft to defaults (Apply is still required).
Future<LibraryFilterValues?> showLibraryFilterSheet(
  BuildContext context, {
  required List<Category> categories,
  required int? categoryId,
  required bool favoritesOnly,
  required ImportDateFilter dateFilter,
}) {
  return showModalBottomSheet<LibraryFilterValues>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => _LibraryFilterSheet(
      categories: categories,
      initialCategoryId: categoryId,
      initialFavoritesOnly: favoritesOnly,
      initialDateFilter: dateFilter,
    ),
  );
}

class _LibraryFilterSheet extends StatefulWidget {
  const _LibraryFilterSheet({
    required this.categories,
    required this.initialCategoryId,
    required this.initialFavoritesOnly,
    required this.initialDateFilter,
  });

  final List<Category> categories;
  final int? initialCategoryId;
  final bool initialFavoritesOnly;
  final ImportDateFilter initialDateFilter;

  @override
  State<_LibraryFilterSheet> createState() => _LibraryFilterSheetState();
}

class _LibraryFilterSheetState extends State<_LibraryFilterSheet> {
  int? _categoryId;
  bool _favoritesOnly = false;
  ImportDateFilter _dateFilter = const ImportDateFilter.allTime();

  @override
  void initState() {
    super.initState();
    _categoryId = widget.initialCategoryId;
    _favoritesOnly = widget.initialFavoritesOnly;
    _dateFilter = widget.initialDateFilter;
  }

  void _reset() {
    setState(() {
      _categoryId = null;
      _favoritesOnly = false;
      _dateFilter = const ImportDateFilter.allTime();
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

  Widget _dateOption(String label, ImportDateFilter filter) {
    final bool selected = _dateFilter == filter;
    return ListTile(
      minTileHeight: AppSizes.minTouchTarget + 8,
      title: Text(label),
      selected: selected,
      trailing: selected
          ? Icon(
              Icons.radio_button_checked_rounded,
              color: Theme.of(context).colorScheme.primary,
            )
          : const Icon(Icons.radio_button_off_rounded),
      onTap: () => setState(() => _dateFilter = filter),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final ImportDateFilter customFilter = _dateFilter.preset == ImportDatePreset.custom
        ? _dateFilter
        : const ImportDateFilter.allTime();
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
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
                    Text(
                      AppStrings.category,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: brand.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        ChoiceChip(
                          key: const ValueKey<String>('filter-category-all'),
                          label: const Text(AppStrings.allCategories),
                          selected: _categoryId == null,
                          onSelected: (_) => setState(() => _categoryId = null),
                        ),
                        for (final Category category in widget.categories)
                          ChoiceChip(
                            key: ValueKey<String>(
                              'filter-category-${category.id}',
                            ),
                            label: Text(category.name),
                            selected: _categoryId == category.id,
                            onSelected: (_) =>
                                setState(() => _categoryId = category.id),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      AppStrings.importedDate,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: brand.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _dateOption(
                      AppStrings.dateFilterAllTime,
                      const ImportDateFilter.allTime(),
                    ),
                    _dateOption(
                      AppStrings.dateFilterToday,
                      const ImportDateFilter.today(),
                    ),
                    _dateOption(
                      AppStrings.dateFilterLast7Days,
                      const ImportDateFilter.last7Days(),
                    ),
                    _dateOption(
                      AppStrings.dateFilterThisMonth,
                      const ImportDateFilter.thisMonth(),
                    ),
                    ListTile(
                      minTileHeight: AppSizes.minTouchTarget + 8,
                      title: Text(
                        customFilter.isActive
                            ? customFilter.label()
                            : AppStrings.dateFilterCustom,
                      ),
                      selected: customFilter.isActive,
                      trailing: Icon(
                        customFilter.isActive
                            ? Icons.radio_button_checked_rounded
                            : Icons.edit_calendar_outlined,
                        color: customFilter.isActive ? scheme.primary : null,
                      ),
                      onTap: _pickCustomRange,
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
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(AppStrings.cancel),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey<String>('filter-apply'),
                      onPressed: () => Navigator.of(context).pop(
                        LibraryFilterValues(
                          categoryId: _categoryId,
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
