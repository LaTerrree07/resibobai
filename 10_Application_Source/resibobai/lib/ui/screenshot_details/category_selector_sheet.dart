import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/settings_models.dart';
import '../../data/repositories/screenshot_repository.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/tonal_controls.dart';

/// Single-select category sheet with the eight built-in categories. Saves an
/// explicit choice as a manual category so later OCR retries never overwrite
/// it. Custom categories were retired in schema v11.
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
  static const List<Category> _categories = Category.seeds;

  late int _selected = _categories.any(
    (Category c) => c.id == widget.currentCategoryId,
  )
      ? widget.currentCategoryId
      : Category.othersId;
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
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final Category category in _categories)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: TonalChoiceTile(
                              key: ValueKey<String>(
                                'category-option-${category.id}',
                              ),
                              label: category.name,
                              selected: category.id == _selected,
                              onTap: _saving
                                  ? null
                                  : () => setState(() => _selected = category.id),
                            ),
                          ),
                      ],
                    ),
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
