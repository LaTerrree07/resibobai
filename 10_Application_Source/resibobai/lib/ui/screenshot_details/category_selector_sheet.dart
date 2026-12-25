import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/settings_models.dart';
import '../../data/repositories/screenshot_repository.dart';
import '../core/widgets/app_widgets.dart';

/// Single-select category sheet. Saves an explicit choice as a manual
/// category so later OCR retries never overwrite it.
class CategorySelectorSheet extends StatefulWidget {
  const CategorySelectorSheet({
    super.key,
    required this.screenshotId,
    required this.currentCategoryId,
    required this.repository,
  });

  final int screenshotId;
  final int currentCategoryId;
  final ScreenshotRepository repository;

  @override
  State<CategorySelectorSheet> createState() => _CategorySelectorSheetState();
}

class _CategorySelectorSheetState extends State<CategorySelectorSheet> {
  late int _selected = widget.currentCategoryId;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repository.updateCategory(
        widget.screenshotId,
        _selected,
        manual: true,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = AppStrings.genericError;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppStrings.changeCategory,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.md),
            Flexible(
              child: SingleChildScrollView(
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: Category.seeds.map((Category category) {
                      final bool selected = category.id == _selected;
                      final VoidCallback? onTap = _saving
                          ? null
                          : () => setState(() => _selected = category.id);
                      return Column(
                        children: <Widget>[
                          Semantics(
                            selected: selected,
                            button: true,
                            label: category.name,
                            onTap: onTap,
                            excludeSemantics: true,
                            child: ListTile(
                              minTileHeight: 52,
                              selected: selected,
                              selectedTileColor: scheme.primaryContainer,
                              selectedColor: scheme.onPrimaryContainer,
                              title: Text(category.name),
                              leading: Icon(
                                selected
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_off,
                              ),
                              trailing: selected
                                  ? const Icon(Icons.check)
                                  : null,
                              onTap: onTap,
                            ),
                          ),
                          if (category.id != Category.seeds.last.id)
                            Divider(color: brand.divider, height: 1),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.error,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppPrimaryButton(
              label: AppStrings.saveCategory,
              busy: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
