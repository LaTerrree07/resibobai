import 'package:flutter/material.dart';

import '../../app/folder_browser_view_model.dart';
import '../../app/library_view_model.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/app_enums.dart';
import '../../data/models/folder_models.dart';
import '../../data/models/screenshot.dart';
import '../../data/models/settings_models.dart';
import '../../data/services/archive_storage_service.dart';
import '../../data/services/batch_actions_service.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/screenshot_thumbnail.dart';
import '../core/widgets/folder_picker_sheet.dart';
import '../core/widgets/filter_sheet.dart';
import '../core/widgets/tonal_controls.dart';
import '../home/home_screen.dart' show ScreenshotTile;
import 'folders_view.dart';

/// Library: exactly two primary views (Screenshots and Folders), one compact
/// toolbar with result count, sorting, grid/list and filter controls, paging,
/// multi-select with safe batch actions and missing-image fallback.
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
              AppSheetHeader(
                title: AppStrings.changeCategory,
                onClose: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: AppSpacing.sm),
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
    into(
      viewModel.section == LibrarySection.folders
          ? _foldersViewModel.currentFolderId
          : null,
    );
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
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: AppStrings.deleteSelectedTitle,
      message: AppStrings.deleteSelectedMessage(ids.length),
      confirmLabel: AppStrings.delete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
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

  int _activeFilterCount(LibraryViewModel vm) {
    int count = 0;
    if (vm.selectedCategoryId != null) count++;
    if (vm.unfiledOnly || vm.folderFilterId != null) count++;
    if (vm.dateFilter.isActive) count++;
    if (vm.favoritesOnly) count++;
    return count == 0 ? 1 : count;
  }

  Future<void> _openFilters() async {
    List<Folder> folders;
    try {
      folders = await viewModel.repository.allFolders();
    } catch (_) {
      folders = const <Folder>[];
    }
    if (!mounted) return;
    final FilterValues? result = await showFilterSheet(
      context,
      categories: viewModel.categories,
      folders: folders,
      repository: viewModel.repository,
      initial: FilterValues(
        categoryId: viewModel.selectedCategoryId,
        folderId: viewModel.folderFilterId,
        unfiledOnly: viewModel.unfiledOnly,
        includeSubfolders: viewModel.includeDescendantFolders,
        favoritesOnly: viewModel.favoritesOnly,
        dateFilter: viewModel.dateFilter,
      ),
    );
    if (result == null || !mounted) return;
    await viewModel.applyFilters(
      categoryId: result.categoryId,
      folderId: result.folderId,
      unfiledOnly: result.unfiledOnly,
      includeSubfolders: result.includeSubfolders,
      favoritesOnly: result.favoritesOnly,
      dateFilter: result.dateFilter,
    );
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
        final Iterable<Screenshot> selectedItems = viewModel.items.where(
          (Screenshot item) => viewModel.isSelected(item.id),
        );
        final bool allSelectedFavorites =
            selectedItems.isNotEmpty &&
            selectedItems.every((Screenshot item) => item.isFavorite);
        final bool foldersView = viewModel.section == LibrarySection.folders;
        final bool folderBack = foldersView && _foldersViewModel.canGoBack;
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
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSizes.maxContentWidth,
                ),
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
                              tooltip: allSelectedFavorites
                                  ? AppStrings.removeFromFavorites
                                  : AppStrings.addToFavorites,
                              onPressed: canAct
                                  ? () => _batchFavorite(!allSelectedFavorites)
                                  : null,
                              icon: Icon(
                                allSelectedFavorites
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                              ),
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
                    AppSpacing.md,
                    horizontal,
                    AppSpacing.xs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                AppStrings.libraryTitle,
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineLarge,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: AppStrings.importScreenshots,
                            onPressed: _importFromLibrary,
                            icon: const Icon(
                              Icons.add_photo_alternate_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TonalSegmentedControl<LibrarySection>(
                        selected: viewModel.section,
                        onChanged: viewModel.selectSection,
                        segments: const <TonalSegment<LibrarySection>>[
                          TonalSegment<LibrarySection>(
                            value: LibrarySection.screenshots,
                            label: AppStrings.libraryViewScreenshots,
                            icon: Icons.photo_library_outlined,
                            key: ValueKey<String>(
                              'library-view-screenshots',
                            ),
                          ),
                          TonalSegment<LibrarySection>(
                            value: LibrarySection.folders,
                            label: AppStrings.libraryViewFolders,
                            icon: Icons.folder_outlined,
                            key: ValueKey<String>(
                              'library-view-folders',
                            ),
                          ),
                        ],
                      ),
                      if (!foldersView) ...<Widget>[
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final bool stacked =
                                MediaQuery.textScalerOf(context).scale(1) >=
                                    1.6 ||
                                MediaQuery.sizeOf(context).width < 360;
                            final Widget metadata = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '${viewModel.hasActiveFilters ? viewModel.total : viewModel.allTotal} screenshots',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  viewModel.sortOrder == LibrarySortOrder.newestFirst
                                      ? AppStrings.sortNewest
                                      : AppStrings.sortOldest,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: brand.textSecondary),
                                ),
                              ],
                            );
                            final Widget actions = Container(
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  PopupMenuButton<LibrarySortOrder>(
                                    tooltip: AppStrings.sortBy,
                                    icon: const Icon(Icons.swap_vert_rounded),
                                    padding:
                                        const EdgeInsets.all(AppSpacing.md),
                                    iconSize: 22,
                                    initialValue: viewModel.sortOrder,
                                    onSelected: viewModel.setSortOrder,
                                    itemBuilder: (context) =>
                                        <PopupMenuEntry<LibrarySortOrder>>[
                                      CheckedPopupMenuItem<LibrarySortOrder>(
                                        value: LibrarySortOrder.newestFirst,
                                        checked: viewModel.sortOrder ==
                                            LibrarySortOrder.newestFirst,
                                        child: const Text(
                                          AppStrings.sortNewest,
                                        ),
                                      ),
                                      CheckedPopupMenuItem<LibrarySortOrder>(
                                        value: LibrarySortOrder.oldestFirst,
                                        checked: viewModel.sortOrder ==
                                            LibrarySortOrder.oldestFirst,
                                        child: const Text(AppStrings.sortOldest),
                                      ),
                                    ],
                                  ),
                                  IconButton(
                                    tooltip:
                                        viewModel.viewMode == LibraryViewMode.grid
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
                                    key: const ValueKey<String>(
                                      'library-filter-button',
                                    ),
                                    tooltip: AppStrings.filter,
                                    onPressed: _openFilters,
                                    icon: Badge(
                                      isLabelVisible: viewModel.hasActiveFilters,
                                      label: viewModel.hasActiveFilters
                                          ? Text(
                                              '${_activeFilterCount(viewModel)}',
                                            )
                                          : null,
                                      smallSize: 8,
                                      child: const Icon(Icons.tune_rounded),
                                    ),
                                  ),
                                ],
                              ),
                            );
                            if (stacked) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  metadata,
                                  const SizedBox(height: AppSpacing.xs),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: actions,
                                  ),
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                Expanded(child: metadata),
                                const SizedBox(width: AppSpacing.sm),
                                actions,
                              ],
                            );
                          },
                        ),
                        if (viewModel.hasActiveFilters) ...<Widget>[
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  viewModel.activeFilterSummary,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: brand.textSecondary),
                                ),
                              ),
                              TextButton(
                                onPressed: viewModel.clearAllFilters,
                                child: const Text('Clear'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              if (!foldersView)
                Expanded(child: _content(context))
              else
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
            AppSpacing.xs,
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
                width: AppSizes.listThumbnail,
                height: AppSizes.listThumbnail,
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
                    if (screenshot.ocrStatus != OcrStatus.recognized) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      OcrStatusLabel(status: screenshot.ocrStatus),
                    ],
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
