import 'package:flutter/material.dart';

import '../../app/folder_browser_view_model.dart';
import '../../app/library_view_model.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/app_enums.dart';
import '../../data/models/screenshot.dart';
import '../../data/models/settings_models.dart';
import '../../data/services/archive_storage_service.dart';
import '../../data/services/batch_actions_service.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/screenshot_thumbnail.dart';
import '../core/widgets/date_filter_chip.dart';
import '../core/widgets/folder_picker_sheet.dart';
import '../core/widgets/tag_filter_chip.dart';
import '../home/home_screen.dart' show ScreenshotTile;
import 'folders_view.dart';

/// Library: real ready records, category/favorite/tag filters, date sorting,
/// grid/list toggle, paging, multi-select with safe batch actions and
/// missing-image fallback.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.viewModel,
    required this.storage,
    required this.onImport,
    required this.onOpenDetails,
    this.batchActions,
    this.onImportInto,
  });

  final LibraryViewModel viewModel;
  final ArchiveStorageService storage;
  final VoidCallback onImport;
  final ValueChanged<Screenshot> onOpenDetails;
  final BatchActionsService? batchActions;

  /// Imports into the given folder (null for Unfiled). Falls back to
  /// [onImport] when not provided.
  final ValueChanged<int?>? onImportInto;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  bool _busy = false;
  bool _foldersView = false;
  late final FolderBrowserViewModel _foldersViewModel;

  LibraryViewModel get viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    viewModel.addListener(_onViewModelChanged);
    _foldersViewModel = FolderBrowserViewModel(repository: viewModel.repository);
  }

  @override
  void dispose() {
    viewModel.removeListener(_onViewModelChanged);
    _foldersViewModel.dispose();
    super.dispose();
  }

  void _switchView(bool folders) {
    if (_foldersView == folders) return;
    if (folders && viewModel.selectionMode) viewModel.exitSelection();
    setState(() => _foldersView = folders);
  }

  void _onViewModelChanged() {
    if (!mounted) return;
    if (viewModel.consumeSelectionClearedNotice()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _snack(AppStrings.selectionCleared);
      });
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  void _enterSelection(Screenshot item) {
    if (!viewModel.enterSelection(item.id)) {
      _snack(AppStrings.selectionLimit);
    }
  }

  void _toggleSelection(Screenshot item) {
    if (!viewModel.toggleSelection(item.id)) {
      _snack(AppStrings.selectionLimit);
    }
  }

  void _selectAllLoaded() {
    final int before = viewModel.selectedCount;
    viewModel.selectAllLoaded();
    if (before < LibraryViewModel.maxSelection &&
        viewModel.selectedCount >= LibraryViewModel.maxSelection) {
      _snack(AppStrings.selectionLimit);
    }
  }

  Future<void> _toggleFavorite(BuildContext context, Screenshot item) async {
    final bool next = !item.isFavorite;
    final bool ok = await viewModel.setFavorite(item, next);
    _snack(
      !ok
          ? AppStrings.favoriteUpdateFailed
          : next
          ? AppStrings.addedToFavorites
          : AppStrings.removedFromFavorites,
    );
  }

  Future<int?> _pickCategory() async {
    final List<Category> categories = viewModel.categories;
    return showModalBottomSheet<int>(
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
              Text(
                AppStrings.changeCategory,
                style: Theme.of(sheetContext).textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: <Widget>[
                    for (final Category category in categories)
                      ListTile(
                        minTileHeight: 48,
                        leading: const Icon(Icons.folder_rounded),
                        title: Text(category.name),
                        onTap: () =>
                            Navigator.of(sheetContext).pop(category.id),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _batchCategory() async {
    final BatchActionsService? service = widget.batchActions;
    if (service == null || _busy || viewModel.selectedCount == 0) return;
    final List<int> ids = viewModel.selectedIds;
    final int? categoryId = await _pickCategory();
    if (categoryId == null || !mounted) return;
    setState(() => _busy = true);
    final BatchActionResult result = await service.setCategory(ids, categoryId);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(
      result.allSucceeded
          ? AppStrings.batchCategoryUpdated
          : AppStrings.batchResult(result.succeeded, result.failed),
    );
    if (result.allSucceeded) {
      viewModel.exitSelection();
    } else {
      viewModel.setSelectedIds(result.failedIds);
    }
  }

  void _importFromLibrary() {
    final ValueChanged<int?>? into = widget.onImportInto;
    if (into == null) {
      widget.onImport();
      return;
    }
    into(_foldersView ? _foldersViewModel.currentFolderId : null);
  }

  Future<void> _batchMoveToFolder() async {
    final BatchActionsService? service = widget.batchActions;
    if (service == null || _busy || viewModel.selectedCount == 0) return;
    final List<int> ids = viewModel.selectedIds;
    if (ids.length > BatchActionsService.maxSelection) {
      _snack(AppStrings.selectionLimit);
      return;
    }
    final FolderPickerSelection? result = await showFolderPicker(
      context,
      repository: viewModel.repository,
      title: AppStrings.batchMoveToFolder,
      rootLabel: AppStrings.unfiled,
      confirmLabel: AppStrings.moveHere,
    );
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    final BatchActionResult moved = await service.moveToFolder(
      ids,
      result.folderId,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!moved.allSucceeded) {
      _snack(AppStrings.batchResult(moved.succeeded, moved.failed));
      viewModel.setSelectedIds(moved.failedIds);
      return;
    }
    _snack(
      result.folderId == null
          ? AppStrings.batchMovedToUnfiled(moved.succeeded)
          : AppStrings.batchMovedToFolder(moved.succeeded),
    );
    viewModel.exitSelection();
  }

  Future<void> _batchFavorite(bool favorite) async {
    final BatchActionsService? service = widget.batchActions;
    if (service == null || _busy || viewModel.selectedCount == 0) return;
    final List<int> ids = viewModel.selectedIds;
    setState(() => _busy = true);
    final BatchActionResult result = await service.setFavorite(ids, favorite);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(
      result.allSucceeded
          ? AppStrings.batchFavoriteUpdated
          : AppStrings.batchResult(result.succeeded, result.failed),
    );
    if (result.allSucceeded) {
      viewModel.exitSelection();
    } else {
      viewModel.setSelectedIds(result.failedIds);
    }
  }

  Future<void> _batchShare() async {
    final BatchActionsService? service = widget.batchActions;
    if (service == null || _busy || viewModel.selectedCount == 0) return;
    final List<int> ids = viewModel.selectedIds;
    if (ids.length > BatchActionsService.maxShareImages) {
      _snack(AppStrings.shareLimit);
      return;
    }
    setState(() => _busy = true);
    final BatchShareResult result = await service.share(ids);
    if (!mounted) return;
    setState(() => _busy = false);
    if (result.shared) {
      viewModel.exitSelection();
      return;
    }
    if (result.missingIds.isNotEmpty) {
      _snack(AppStrings.batchShareMissing);
      viewModel.setSelectedIds(result.missingIds);
    } else {
      _snack(AppStrings.batchShareFailed);
    }
  }

  Future<void> _batchDelete() async {
    final BatchActionsService? service = widget.batchActions;
    if (service == null || _busy || viewModel.selectedCount == 0) return;
    final List<int> ids = viewModel.selectedIds;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.deleteSelectedTitle),
        content: Text(AppStrings.deleteSelectedMessage(ids.length)),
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
    setState(() => _busy = true);
    final BatchActionResult result = await service.delete(ids);
    if (!mounted) return;
    setState(() => _busy = false);
    _snack(
      result.allSucceeded
          ? AppStrings.batchDeletedCount(result.succeeded)
          : AppStrings.batchResult(result.succeeded, result.failed),
    );
    if (result.allSucceeded) {
      viewModel.exitSelection();
      return;
    }
    final List<int> readyFailed = <int>[];
    for (final int id in result.failedIds) {
      try {
        final Screenshot? row = await viewModel.repository.getById(id);
        if (row != null && row.lifecycleStatus == LifecycleStatus.ready) {
          readyFailed.add(id);
        }
      } catch (_) {
        // Leave failed items recoverable; do not reselect unclear rows.
      }
    }
    viewModel.setSelectedIds(readyFailed);
  }

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final double horizontal = AppSpacing.pageHorizontal(
      MediaQuery.sizeOf(context).width,
    );
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[viewModel, _foldersViewModel]),
      builder: (context, _) {
        final bool selection = viewModel.selectionMode;
        final bool canAct = !_busy && viewModel.selectedCount > 0;
        final bool folderBack = _foldersView && _foldersViewModel.canGoBack;
        return PopScope(
          canPop: !selection && !folderBack,
          onPopInvokedWithResult: (bool didPop, Object? result) {
            if (didPop) return;
            if (viewModel.selectionMode) {
              viewModel.exitSelection();
            } else if (folderBack) {
              _foldersViewModel.goUp();
            }
          },
          child: SafeArea(
            bottom: false,
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selection)
                AppPagePadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontal,
                    AppSpacing.md,
                    horizontal,
                    AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          IconButton(
                            tooltip: AppStrings.exitSelection,
                            onPressed: _busy
                                ? null
                                : viewModel.exitSelection,
                            icon: const Icon(Icons.close),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                AppStrings.selectedCount(
                                  viewModel.selectedCount,
                                ),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            TextButton(
                              onPressed: _busy ? null : _selectAllLoaded,
                              child: const Text(AppStrings.selectAllLoaded),
                            ),
                            TextButton(
                              onPressed: canAct
                                  ? viewModel.clearSelection
                                  : null,
                              child: const Text(AppStrings.clearSelection),
                            ),
                            IconButton(
                              tooltip: AppStrings.changeCategory,
                              onPressed: canAct ? _batchCategory : null,
                              icon: const Icon(Icons.folder_outlined),
                            ),
                            IconButton(
                              tooltip: AppStrings.batchMoveToFolder,
                              onPressed: canAct ? _batchMoveToFolder : null,
                              icon: const Icon(
                                Icons.drive_file_move_outlined,
                              ),
                            ),
                            IconButton(
                              tooltip: AppStrings.addToFavorites,
                              onPressed: canAct
                                  ? () => _batchFavorite(true)
                                  : null,
                              icon: const Icon(Icons.star_border_rounded),
                            ),
                            IconButton(
                              tooltip: AppStrings.removeFromFavorites,
                              onPressed: canAct
                                  ? () => _batchFavorite(false)
                                  : null,
                              icon: const Icon(Icons.star_rounded),
                            ),
                            IconButton(
                              tooltip: AppStrings.share,
                              onPressed: canAct ? _batchShare : null,
                              icon: const Icon(Icons.share_outlined),
                            ),
                            IconButton(
                              tooltip: AppStrings.delete,
                              onPressed: canAct ? _batchDelete : null,
                              icon: Icon(
                                Icons.delete_outline,
                                color: canAct
                                    ? Theme.of(context).colorScheme.error
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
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
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineLarge,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              _foldersView
                                  ? '${_foldersViewModel.allFolderCount} ${_foldersViewModel.allFolderCount == 1 ? 'folder' : 'folders'}'
                                  : '${viewModel.hasActiveFilters ? viewModel.total : viewModel.allTotal} screenshots',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: brand.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (!_foldersView)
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
                      if (!_foldersView)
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
                        onPressed: _importFromLibrary,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                      ),
                    ],
                  ),
                ),
              if (!selection)
                AppPagePadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontal,
                    0,
                    horizontal,
                    AppSpacing.xs,
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        ChoiceChip(
                          label: const Text(AppStrings.libraryViewAll),
                          selected: !_foldersView,
                          onSelected: (_) => _switchView(false),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        ChoiceChip(
                          label: const Text(AppStrings.libraryViewFolders),
                          selected: _foldersView,
                          onSelected: (_) => _switchView(true),
                        ),
                      ],
                    ),
                  ),
                ),
              if (!_foldersView) ...[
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
                      child: DateFilterChip(
                        filter: viewModel.dateFilter,
                        onChanged: viewModel.selectDateFilter,
                      ),
                    ),
                    if (viewModel.hasActiveFilters)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: ActionChip(
                          label: const Text(AppStrings.clearFilters),
                          onPressed: viewModel.clearAllFilters,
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
              ] else
                Expanded(
                  child: FoldersView(
                    viewModel: _foldersViewModel,
                    storage: widget.storage,
                    onOpenDetails: widget.onOpenDetails,
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
      if (viewModel.selectedCategoryId != null || viewModel.selectedTagId != null) {
        return AppEmptyState(
          icon: Icons.filter_alt_off_outlined,
          title: AppStrings.emptyCategory,
          action: TextButton(
            onPressed: () {
              viewModel.selectCategory(null);
              viewModel.selectTag(null);
            },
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
          onPressed: _importFromLibrary,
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
        final bool selection = viewModel.selectionMode;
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
                            absolutePath: widget.storage.absolutePathFor(
                              item.imagePath,
                            ),
                            selectionMode: selection,
                            selected: viewModel.isSelected(item.id),
                            onTap: selection
                                ? () => _toggleSelection(item)
                                : () => widget.onOpenDetails(item),
                            onLongPress: () => _enterSelection(item),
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
                            absolutePath: widget.storage.absolutePathFor(
                              item.imagePath,
                            ),
                            selectionMode: selection,
                            selected: viewModel.isSelected(item.id),
                            onTap: selection
                                ? () => _toggleSelection(item)
                                : () => widget.onOpenDetails(item),
                            onLongPress: () => _enterSelection(item),
                            onToggleFavorite: () => _toggleFavorite(
                              context,
                              item,
                            ),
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
    this.onLongPress,
    this.selected = false,
    this.selectionMode = false,
  });

  final Screenshot screenshot;
  final String absolutePath;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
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
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selectionMode)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: Icon(
                    selected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: selected ? scheme.primary : scheme.outline,
                  ),
                ),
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
              if (!selectionMode)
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
