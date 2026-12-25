import 'package:flutter/material.dart';

import '../../app/home_view_model.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/theme/app_typography.dart';
import '../../data/models/screenshot.dart';
import '../../data/models/settings_models.dart';
import '../../data/services/archive_storage_service.dart';
import '../core/widgets/app_search_field.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/resibobai_wordmark.dart';
import '../core/widgets/screenshot_thumbnail.dart';

/// Home: compact brand header with Settings, hero headline, prominent search
/// entry, primary import action, one unified real-data summary strip,
/// recently added screenshots and category shortcuts with real counts.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.viewModel,
    required this.storage,
    required this.onOpenSettings,
    required this.onOpenSearch,
    required this.onImport,
    required this.onOpenLibrary,
    required this.onOpenCategory,
    required this.onOpenFavorites,
    required this.onOpenDetails,
  });

  final HomeViewModel viewModel;
  final ArchiveStorageService storage;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenSearch;
  final VoidCallback onImport;
  final VoidCallback onOpenLibrary;
  final ValueChanged<int> onOpenCategory;
  final VoidCallback onOpenFavorites;
  final ValueChanged<Screenshot> onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return SafeArea(
      bottom: false,
      child: AppPagePadding(
        child: ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) {
            final OcrStatusCounts counts = viewModel.counts;
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: ResiboBaiWordmark(showTagline: true),
                      ),
                      IconButton(
                        tooltip: AppStrings.settings,
                        onPressed: onOpenSettings,
                        icon: const Icon(Icons.settings_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  Semantics(
                    header: true,
                    child: Text(
                      AppStrings.homeHeadline,
                      style: AppTypography.hero.copyWith(
                        color: brand.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    AppStrings.homeSubtitle,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: brand.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  AppSearchField(readOnly: true, onTap: onOpenSearch),
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: AppPrimaryButton(
                      label: AppStrings.importScreenshots,
                      icon: Icons.add_photo_alternate_outlined,
                      onPressed: onImport,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  if (viewModel.loading && counts.total == 0)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.xxl),
                      child: Center(
                        child: CircularProgressIndicator(
                          semanticsLabel: 'Loading archive',
                        ),
                      ),
                    )
                  else if (counts.total == 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                      child: AppEmptyState(
                        icon: Icons.photo_library_outlined,
                        title: AppStrings.emptyLibrary,
                        message: AppStrings.emptyLibraryHint,
                      ),
                    )
                  else ...[
                    _ArchiveSummaryStrip(counts: counts),
                    const SizedBox(height: AppSpacing.xxl),
                    AppSectionHeading(
                      title: AppStrings.recentSection,
                      trailing: TextButton(
                        onPressed: onOpenLibrary,
                        child: const Text(AppStrings.viewAll),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _RecentGrid(
                      items: viewModel.recent,
                      storage: storage,
                      onOpenDetails: onOpenDetails,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xxl),
                  const AppSectionHeading(title: 'Categories'),
                  const SizedBox(height: AppSpacing.md),
                  _CategoryShortcuts(
                    viewModel: viewModel,
                    onOpenCategory: onOpenCategory,
                    onOpenFavorites: onOpenFavorites,
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// One unified summary strip with real archive and OCR counts.
class _ArchiveSummaryStrip extends StatelessWidget {
  const _ArchiveSummaryStrip({required this.counts});

  final OcrStatusCounts counts;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final String summary =
        'Text recognized: ${counts.recognized} · '
        'No readable text: ${counts.noText} · '
        'Waiting: ${counts.waiting} · '
        'Failed: ${counts.failed}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: brand.intelligenceContainer,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.document_scanner_outlined,
                size: 22,
                color: brand.onIntelligenceContainer,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${counts.total} screenshots in your archive',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    summary,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: brand.textSecondary,
                    ),
                  ),
                  if (counts.processing > 0) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            AppStrings.ocrInProgress,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (counts.failed > 0) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline, size: 16, color: brand.error),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            '${counts.failed} need review for text recognition',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: brand.error),
                          ),
                        ),
                      ],
                    ),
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

class _RecentGrid extends StatelessWidget {
  const _RecentGrid({
    required this.items,
    required this.storage,
    required this.onOpenDetails,
  });

  final List<Screenshot> items;
  final ArchiveStorageService storage;
  final ValueChanged<Screenshot> onOpenDetails;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final int columns = AppLayout.gridColumns(
          width: width,
          textScale: textScale,
        );
        final double tileWidth =
            (width - AppSpacing.cardGap * (columns - 1)) / columns;
        return Wrap(
          spacing: AppSpacing.cardGap,
          runSpacing: AppSpacing.cardGap,
          children: items
              .map(
                (Screenshot item) => SizedBox(
                  width: tileWidth,
                  child: ScreenshotTile(
                    screenshot: item,
                    absolutePath: storage.absolutePathFor(item.imagePath),
                    onTap: () => onOpenDetails(item),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _CategoryShortcuts extends StatelessWidget {
  const _CategoryShortcuts({
    required this.viewModel,
    required this.onOpenCategory,
    required this.onOpenFavorites,
  });

  final HomeViewModel viewModel;
  final ValueChanged<int> onOpenCategory;
  final VoidCallback onOpenFavorites;

  static IconData _iconFor(int id) => switch (id) {
    Category.chatsId => Icons.chat_bubble_outline,
    Category.receiptsId => Icons.receipt_long_outlined,
    Category.workStudyId => Icons.school_outlined,
    Category.notesId => Icons.sticky_note_2_outlined,
    Category.memesId => Icons.sentiment_very_satisfied_outlined,
    Category.placesTravelId => Icons.place_rounded,
    Category.gamingId => Icons.sports_esports_rounded,
    Category.shoppingId => Icons.shopping_bag_rounded,
    Category.foodDrinksId => Icons.restaurant_rounded,
    Category.socialMediaId => Icons.public_rounded,
    Category.inspirationId => Icons.lightbulb_rounded,
    _ => Icons.folder_rounded,
  };

  void _showAllCategories(BuildContext context) {
    showModalBottomSheet<void>(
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
            children: <Widget>[
              Text(
                AppStrings.allCategoriesTitle,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              ...viewModel.categories.map((Category category) {
                final int count = viewModel.countForCategory(category.id);
                return Semantics(
                  button: true,
                  label: '${category.name}, $count screenshots',
                  excludeSemantics: true,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onOpenCategory(category.id);
                  },
                  child: ListTile(
                    minTileHeight: 48,
                    leading: Icon(_iconFor(category.id)),
                    title: Text(category.name),
                    trailing: Text('$count'),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      onOpenCategory(category.id);
                    },
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final List<Category> shortcuts = viewModel.categories
        .where((Category c) => c.id != Category.othersId)
        .take(6)
        .toList(growable: false);
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: <Widget>[
        Semantics(
          button: true,
          label:
              '${AppStrings.favorites}, ${viewModel.favoritesCount} screenshots',
          child: ActionChip(
            avatar: Icon(
              Icons.star_rounded,
              size: 18,
              color: Theme.of(context).colorScheme.primary,
            ),
            label: Text('${AppStrings.favorites} (${viewModel.favoritesCount})'),
            onPressed: onOpenFavorites,
          ),
        ),
        ...shortcuts.map((Category category) {
          final int count = viewModel.countForCategory(category.id);
          return Semantics(
            button: true,
            label: '${category.name}, $count screenshots',
            child: ActionChip(
              avatar: Icon(
                _iconFor(category.id),
                size: 18,
                color: brand.textSecondary,
              ),
              label: Text('${category.name} ($count)'),
              onPressed: () => onOpenCategory(category.id),
            ),
          );
        }),
        Semantics(
          button: true,
          label: AppStrings.viewAllCategories,
          child: ActionChip(
            avatar: Icon(
              Icons.apps_rounded,
              size: 18,
              color: brand.textSecondary,
            ),
            label: const Text(AppStrings.viewAllCategories),
            onPressed: () => _showAllCategories(context),
          ),
        ),
      ],
    );
  }
}

/// Reusable screenshot tile used on Home and Library. The whole source image
/// sits in a 1:1 neutral preview frame (contain, never a destructive crop).
class ScreenshotTile extends StatelessWidget {
  const ScreenshotTile({
    super.key,
    required this.screenshot,
    required this.absolutePath,
    required this.onTap,
    this.onLongPress,
    this.selected = false,
    this.selectionMode = false,
  });

  final Screenshot screenshot;
  final String absolutePath;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool selectionMode;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: selected
          ? RoundedRectangleBorder(
              borderRadius: AppRadius.radiusMd,
              side: BorderSide(color: scheme.primary, width: 2),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  ScreenshotThumbnail(
                    absolutePath: absolutePath,
                    borderRadius: BorderRadius.zero,
                  ),
                  if (selectionMode)
                    Positioned(
                      top: AppSpacing.xs,
                      left: AppSpacing.xs,
                      child: Semantics(
                        label: selected ? 'Selected' : 'Not selected',
                        child: ExcludeSemantics(
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: selected
                                  ? scheme.primary
                                  : scheme.surface,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              selected
                                  ? Icons.check_circle
                                  : Icons.radio_button_unchecked,
                              size: 16,
                              color: selected
                                  ? scheme.onPrimary
                                  : scheme.outline,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (screenshot.isFavorite)
                    Positioned(
                      top: AppSpacing.xs,
                      right: AppSpacing.xs,
                      child: Semantics(
                        label: AppStrings.favoriteIndicator,
                        child: ExcludeSemantics(
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    screenshot.displayTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          screenshot.categoryName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: brand.textSecondary),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      OcrStatusLabel(compact: true, status: screenshot.ocrStatus),
                    ],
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
