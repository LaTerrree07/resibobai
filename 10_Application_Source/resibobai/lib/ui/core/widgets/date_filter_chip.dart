import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/models/import_date_filter.dart';

/// Filter chip for imported-date presets. Opens a bottom sheet with All time,
/// Today, Last 7 days, This month and Custom range. The chip label shows the
/// active filter so active filters stay visible.
class DateFilterChip extends StatelessWidget {
  const DateFilterChip({
    super.key,
    required this.filter,
    required this.onChanged,
  });

  final ImportDateFilter filter;
  final ValueChanged<ImportDateFilter> onChanged;

  Future<void> _open(BuildContext context) async {
    final ImportDatePreset? choice =
        await showModalBottomSheet<ImportDatePreset>(
          context: context,
          builder: (BuildContext sheetContext) {
            Widget option(ImportDatePreset preset, IconData icon, String label) {
              final bool selected = preset == filter.preset;
              return ListTile(
                minTileHeight: AppSizes.minTouchTarget + 8,
                leading: Icon(icon),
                title: Text(label),
                trailing: selected
                    ? Icon(
                        Icons.check_circle,
                        color: Theme.of(sheetContext).colorScheme.primary,
                      )
                    : null,
                selected: selected,
                onTap: () => Navigator.of(sheetContext).pop(preset),
              );
            }

            return SafeArea(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    option(
                      ImportDatePreset.allTime,
                      Icons.all_inclusive_rounded,
                      AppStrings.dateFilterAllTime,
                    ),
                    option(
                      ImportDatePreset.today,
                      Icons.today_outlined,
                      AppStrings.dateFilterToday,
                    ),
                    option(
                      ImportDatePreset.last7Days,
                      Icons.date_range_outlined,
                      AppStrings.dateFilterLast7Days,
                    ),
                    option(
                      ImportDatePreset.thisMonth,
                      Icons.calendar_month_outlined,
                      AppStrings.dateFilterThisMonth,
                    ),
                    option(
                      ImportDatePreset.custom,
                      Icons.edit_calendar_outlined,
                      AppStrings.dateFilterCustom,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ),
              ),
            );
          },
        );
    if (choice == null || !context.mounted) return;
    if (choice == ImportDatePreset.custom) {
      final DateTime now = DateTime.now();
      final DateTimeRange? picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(now.year + 1, 12, 31),
        initialDateRange: filter.preset == ImportDatePreset.custom
            ? DateTimeRange(start: filter.start!, end: filter.end!)
            : null,
        helpText: AppStrings.dateFilterCustom,
      );
      if (picked == null) return;
      onChanged(
        ImportDateFilter.custom(start: picked.start, end: picked.end),
      );
      return;
    }
    onChanged(switch (choice) {
      ImportDatePreset.allTime => const ImportDateFilter.allTime(),
      ImportDatePreset.today => const ImportDateFilter.today(),
      ImportDatePreset.last7Days => const ImportDateFilter.last7Days(),
      ImportDatePreset.thisMonth => const ImportDateFilter.thisMonth(),
      ImportDatePreset.custom => const ImportDateFilter.allTime(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      avatar: filter.isActive
          ? null
          : const Icon(Icons.date_range_outlined, size: 18),
      label: Text(filter.label()),
      selected: filter.isActive,
      onSelected: (_) => _open(context),
    );
  }
}
