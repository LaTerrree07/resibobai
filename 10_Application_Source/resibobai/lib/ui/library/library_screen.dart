import 'package:flutter/material.dart';

import '../../app/library_view_model.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/app_enums.dart';
import '../../data/models/screenshot.dart';
import '../../data/models/settings_models.dart';
import '../../data/services/archive_storage_service.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/screenshot_thumbnail.dart';
import '../core/widgets/tag_filter_chip.dart';
import '../home/home_screen.dart' show ScreenshotTile;

/// Library: real ready records, category filter chips (including Others),
/// date sorting, grid/list toggle, paging and missing-image fallback.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({
    super.key,
    required this.viewModel,
    required this.storage,
    required this.onImport,
    required this.onOpenDetails,
  });

  final LibraryViewModel viewModel;
  final ArchiveStorageService storage;
  final VoidCallback onImport;
  final ValueChanged<Screenshot> onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final double horizontal = AppSpacing.pageHorizontal(
      MediaQuery.sizeOf(context).width,
    );
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppPagePadding(
                padding: EdgeInsets.fromLTRB(
                  horizontal,
                  AppSpacing.lg,
                  horizontal,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              AppStrings.libraryTitle,
                              style: Theme.of(context).textTheme.headlineLarge,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            '${viewModel.selectedCategoryId == null ? viewModel.allTotal : viewModel.total} screenshots',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: brand.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<LibrarySortOrder>(
                      tooltip: AppStrings.sortBy,
                      icon: const Icon(Icons.sort),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      initialValue: viewModel.sortOrder,
                      onSelected: viewModel.setSortOrder,
                      itemBuilder: (context) =>
                          <PopupMenuEntry<LibrarySortOrder>>[
                            CheckedPopupMenuItem<LibrarySortOrder>(
                              value: LibrarySortOrder.newestFirst,
                              checked:
                                  viewModel.sortOrder ==
                                  LibrarySortOrder.newestFirst,
                              child: const Text(AppStrings.sortNewest),
                            ),
                            CheckedPopupMenuItem<LibrarySortOrder>(
                              value: LibrarySortOrder.oldestFirst,
                              checked:
                                  viewModel.sortOrder ==
                                  LibrarySortOrder.oldestFirst,
                              child: const Text(AppStrings.sortOldest),
                            ),
                          ],
                    ),
                    IconButton(
                      tooltip: viewModel.viewMode == LibraryViewMode.grid
                          ? AppStrings.listView
                          : AppStrings.gridView,
                      onPressed: viewModel.toggleViewMode,
                      icon: Icon(
                        viewModel.viewMode == LibraryViewMode.grid
                            ? Icons.view_list_outlined
                            : Icons.grid_view_outlined,
                      ),
                    ),
                    IconButton(
                      tooltip: AppStrings.importScreenshots,
                      onPressed: onImport,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(
                  horizontal: horizontal,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: FilterChip(
                        avatar: viewModel.favoritesOnly
                            ? null
                            : const Icon(Icons.star_border_rounded, size: 18),
                        label: const Text(AppStrings.favorites),
                        selected: viewModel.favoritesOnly,
                        onSelected: (bool value) =>
                            viewModel.selectFavoritesOnly(value),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: TagFilterChip(
                        tags: viewModel.tags,
                        selectedTagId: viewModel.selectedTagId,
                        onSelected: viewModel.selectTag,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: FilterChip(
                        label: const Text(AppStrings.allCategories),
                        selected: viewModel.selectedCategoryId == null,
                        onSelected: (_) => viewModel.selectCategory(null),
                      ),
                    ),
                    ...viewModel.categories.map(
                      (Category category) => Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: FilterChip(
                          label: Text(category.name),
                          selected:
                              viewModel.selectedCategoryId == category.id,
                          onSelected: (_) =>
                              viewModel.selectCategory(category.id),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(child: _content(context)),
            ],
          );
        },
      ),
    );
  }

  Future<void> _toggleFavorite(BuildContext context, Screenshot item) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool next = !item.isFavorite;
    final bool ok = await viewModel.setFavorite(item, next);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          !ok
              ? AppStrings.favoriteUpdateFailed
              : next
              ? AppStrings.addedToFavorites
              : AppStrings.removedFromFavorites,
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    if (viewModel.loading) {
      return const Center(
        child: CircularProgressIndicator(semanticsLabel: 'Loading screenshots'),
      );
    }
    if (viewModel.error != null) {
      return AppEmptyState(
        icon: Icons.error_outline,
        title: AppStrings.genericError,
        message: viewModel.error,
        action: AppSecondaryButton(
          label: AppStrings.retry,
          onPressed: viewModel.refresh,
        ),
      );
    }
    if (viewModel.items.isEmpty) {
      if (viewModel.favoritesOnly) {
        return AppEmptyState(
          icon: Icons.star_border_rounded,
          title: AppStrings.emptyFavorites,
          message: AppStrings.emptyFavoritesHint,
          action: TextButton(
            onPressed: () => viewModel.selectFavoritesOnly(false),
            child: const Text(AppStrings.allCategories),
          ),
        );
      }
      if (viewModel.selectedCategoryId != null) {
        return AppEmptyState(
          icon: Icons.filter_alt_off_outlined,
          title: AppStrings.emptyCategory,
          action: TextButton(
            onPressed: () => viewModel.selectCategory(null),
            child: const Text(AppStrings.allCategories),
          ),
        );
      }
      return AppEmptyState(
        icon: Icons.photo_library_outlined,
        title: AppStrings.emptyLibrary,
        message: AppStrings.emptyLibraryHint,
        action: AppPrimaryButton(
          label: AppStrings.importScreenshots,
          icon: Icons.add_photo_alternate_outlined,
          onPressed: onImport,
        ),
      );
    }

    final bool grid = viewModel.viewMode == LibraryViewMode.grid;
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final double horizontal = AppSpacing.pageHorizontal(width);
        final double available = width - horizontal * 2;
        final int columns = AppLayout.gridColumns(
          width: available,
          textScale: textScale,
        );
        final double tileWidth =
            (available - AppSpacing.cardGap * (columns - 1)) / columns;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            horizontal,
            AppSpacing.sm,
            horizontal,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (grid)
                Wrap(
                  spacing: AppSpacing.cardGap,
                  runSpacing: AppSpacing.cardGap,
                  children: viewModel.items
                      .map(
                        (Screenshot item) => SizedBox(
                          width: tileWidth,
                          child: ScreenshotTile(
                            key: ValueKey<int>(item.id),
                            screenshot: item,
                            absolutePath: storage.absolutePathFor(
                              item.imagePath,
                            ),
                            onTap: () => onOpenDetails(item),
                          ),
                        ),
                      )
                      .toList(),
                )
              else
                Column(
                  children: viewModel.items
                      .map(
                        (Screenshot item) => Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.cardGap,
                          ),
                          child: _ListTile(
                            key: ValueKey<int>(item.id),
                            screenshot: item,
                            absolutePath: storage.absolutePathFor(
                              item.imagePath,
                            ),
                            onTap: () => onOpenDetails(item),
                            onToggleFavorite: () => _toggleFavorite(context, item),
                          ),
                        ),
                      )
                      .toList(),
                ),
              if (viewModel.hasMore) ...[
                const SizedBox(height: AppSpacing.md),
                AppSecondaryButton(
                  label: viewModel.loadingMore ? 'Loading…' : 'Load more',
                  onPressed: viewModel.loadingMore ? null : viewModel.loadMore,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ListTile extends StatelessWidget {
  const _ListTile({
    super.key,
    required this.screenshot,
    required this.absolutePath,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final Screenshot screenshot;
  final String absolutePath;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScreenshotThumbnail(
                absolutePath: absolutePath,
                width: 80,
                height: 80,
                cacheWidth: 160,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      screenshot.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      screenshot.categoryName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: brand.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    OcrStatusLabel(status: screenshot.ocrStatus),
                  ],
                ),
              ),
              IconButton(
                tooltip: screenshot.isFavorite
                    ? AppStrings.removeFromFavorites
                    : AppStrings.addToFavorites,
                onPressed: onToggleFavorite,
                icon: Icon(
                  screenshot.isFavorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
