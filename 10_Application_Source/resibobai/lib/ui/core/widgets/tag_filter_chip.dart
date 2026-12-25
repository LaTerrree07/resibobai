import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/models/tag.dart';

/// Compact single-tag filter chip shared by Library and Search. Opens a sheet
/// listing all tags; the selected tag filters the current view.
class TagFilterChip extends StatelessWidget {
  const TagFilterChip({
    super.key,
    required this.tags,
    required this.selectedTagId,
    required this.onSelected,
  });

  final List<Tag> tags;
  final int? selectedTagId;
  final ValueChanged<int?> onSelected;

  String? get _selectedName {
    for (final Tag tag in tags) {
      if (tag.id == selectedTagId) return tag.name;
    }
    return null;
  }

  Future<void> _open(BuildContext context) async {
    final int? picked = await showModalBottomSheet<int?>(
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
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                AppStrings.filterByTag,
                style: Theme.of(sheetContext).textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              if (tags.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Text(
                    AppStrings.noTagsYet,
                    style: Theme.of(sheetContext).textTheme.bodyMedium,
                  ),
                )
              else ...<Widget>[
                ListTile(
                  minTileHeight: 48,
                  leading: Icon(
                    selectedTagId == null
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                  ),
                  title: const Text(AppStrings.allTags),
                  onTap: () => Navigator.of(sheetContext).pop(null),
                ),
                for (final Tag tag in tags)
                  ListTile(
                    minTileHeight: 48,
                    leading: Icon(
                      selectedTagId == tag.id
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                    ),
                    title: Text(tag.name),
                    onTap: () => Navigator.of(sheetContext).pop(tag.id),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    if (picked == null && selectedTagId == null) return;
    onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final String? selected = _selectedName;
    return FilterChip(
      avatar: selected == null
          ? const Icon(Icons.sell_outlined, size: 18)
          : null,
      label: Text(selected ?? AppStrings.tag),
      selected: selectedTagId != null,
      onSelected: (_) => _open(context),
    );
  }
}
