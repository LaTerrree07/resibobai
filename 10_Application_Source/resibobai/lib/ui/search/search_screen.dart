import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../app/search_view_model.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/utils/search_snippet.dart';
import '../../data/models/folder_models.dart';
import '../../data/models/recent_search.dart';
import '../../data/models/screenshot.dart';
import '../../data/models/settings_models.dart';
import '../../data/services/archive_storage_service.dart';
import '../core/widgets/app_search_field.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/screenshot_thumbnail.dart';
import '../core/widgets/date_filter_chip.dart';
import '../core/widgets/tag_filter_chip.dart';

/// Search: debounced literal matching on recognized text and filename, category
/// chips (including Others), actual result count, contextual snippets with
/// true-match highlights and 30-record paging.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.viewModel,
    required this.storage,
    required this.onOpenDetails,
    this.focusRequest,
  });

  final SearchViewModel viewModel;
  final ArchiveStorageService storage;
  final ValueChanged<Screenshot> onOpenDetails;

  /// Increments when the user enters Search from the Home search entry, so
  /// the query field takes focus once. Tab revisits do not re-focus.
  final ValueListenable<int>? focusRequest;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.viewModel.query);
    _focusNode = FocusNode();
    widget.viewModel.addListener(_onViewModelChanged);
    widget.focusRequest?.addListener(_onFocusRequested);
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onViewModelChanged);
    widget.focusRequest?.removeListener(_onFocusRequested);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusRequested() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  Future<void> _pickFolderScope() async {
    final SearchViewModel viewModel = widget.viewModel;
    final _FolderScopeChoice? result =
        await showModalBottomSheet<_FolderScopeChoice>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (sheetContext) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
              ),
              child: Padding(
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
                      AppStrings.folderScopeTitle,
                      style: Theme.of(sheetContext).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Card(
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: <Widget>[
                              ListTile(
                                minTileHeight: AppSizes.minTouchTarget,
                                leading: const Icon(Icons.folder_outlined),
                                title: const Text(AppStrings.allFolders),
                                trailing: viewModel.folderFilterId == null
                                    ? Icon(
                                        Icons.check_rounded,
                                        color: Theme.of(
                                          sheetContext,
                                        ).colorScheme.primary,
                                      )
                                    : null,
                                onTap: () => Navigator.of(
                                  sheetContext,
                                ).pop(const _FolderScopeChoice(null)),
                              ),
                              for (final Folder folder in viewModel.folders)
                                ListTile(
                                  minTileHeight: AppSizes.minTouchTarget,
                                  leading: const Icon(Icons.folder_outlined),
                                  title: Text(
                                    viewModel.folderPathFor(folder.id) ??
                                        folder.name,
                                  ),
                                  trailing: viewModel.folderFilterId == folder.id
                                      ? Icon(
                                          Icons.check_rounded,
                                          color: Theme.of(
                                            sheetContext,
                                          ).colorScheme.primary,
                                        )
                                      : null,
                                  onTap: () => Navigator.of(
                                    sheetContext,
                                  ).pop(_FolderScopeChoice(folder.id)),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    if (result == null || !mounted) return;
    await viewModel.selectFolder(result.folderId);
  }

  void _onViewModelChanged() {
    if (!mounted) return;
    if (_controller.text != widget.viewModel.query) {
      _controller.value = TextEditingValue(
        text: widget.viewModel.query,
        selection: TextSelection.collapsed(offset: widget.viewModel.query.length),
      );
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final SearchViewModel viewModel = widget.viewModel;
    final AppBrandColors brand = AppBrandColors.of(context);
    final double horizontal = AppSpacing.pageHorizontal(
      MediaQuery.sizeOf(context).width,
    );
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: <Widget>[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontal,
              AppSpacing.lg,
              horizontal,
              0,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      AppStrings.searchTitle,
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppSearchField(
                    controller: _controller,
                    focusNode: _focusNode,
                    onChanged: viewModel.setQuery,
                    onSubmitted: viewModel.submitQuery,
                    onClear: () {
                      _controller.clear();
                      viewModel.clearQuery();
                      setState(() {});
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: FilterChip(
                            avatar: viewModel.folderFilterId == null
                                ? const Icon(Icons.folder_outlined, size: 18)
                                : null,
                            label: Text(
                              viewModel.folderFilterId == null
                                  ? AppStrings.allFolders
                                  : AppStrings.folderScopeChip(
                                      viewModel.selectedFolderPath ?? '',
                                    ),
                            ),
                            selected: viewModel.folderFilterId != null,
                            onSelected: (_) => _pickFolderScope(),
                          ),
                        ),
                        if (viewModel.folderFilterId != null)
                          Padding(
                            padding: const EdgeInsets.only(
                              right: AppSpacing.sm,
                            ),
                            child: FilterChip(
                              label: const Text(AppStrings.includeSubfolders),
                              selected: viewModel.includeDescendantFolders,
                              onSelected: (bool value) =>
                                  viewModel.setIncludeDescendants(value),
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
                            padding: const EdgeInsets.only(
                              right: AppSpacing.sm,
                            ),
                            child: ActionChip(
                              label: const Text(AppStrings.clearFilters),
                              onPressed: viewModel.clearAllFilters,
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: FilterChip(
                            avatar: viewModel.favoritesOnly
                                ? null
                                : const Icon(
                                    Icons.star_border_rounded,
                                    size: 18,
                                  ),
                            label: const Text(AppStrings.favorites),
                            selected: viewModel.favoritesOnly,
                            onSelected: (bool value) =>
                                viewModel.selectFavoritesOnly(value),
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
                            padding: const EdgeInsets.only(
                              right: AppSpacing.sm,
                            ),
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
                  if (viewModel.showsResults &&
                      !viewModel.loading &&
                      viewModel.error == null)
                    Padding(
                      padding: const EdgeInsets.only(
                        top: AppSpacing.sm,
                        bottom: AppSpacing.xs,
                      ),
                      child: Text(
                        AppStrings.searchResultCount(viewModel.total),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: brand.textSecondary,
                        ),
                      ),
                    ),
                  if (viewModel.pendingOcr > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.schedule_outlined,
                            size: 16,
                            color: brand.information,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              AppStrings.searchPendingNote,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: brand.information),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                ],
              ),
            ),
          ),
          ..._bodySlivers(context, horizontal),
        ],
      ),
    );
  }

  List<Widget> _bodySlivers(BuildContext context, double horizontal) {
    final SearchViewModel viewModel = widget.viewModel;
    if (!viewModel.showsResults) {
      return <Widget>[
        if (viewModel.searchHistoryEnabled &&
            viewModel.recentSearches.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontal,
              0,
              horizontal,
              AppSpacing.md,
            ),
            sliver: SliverToBoxAdapter(
              child: _RecentSearchesSection(
                recents: viewModel.recentSearches,
                onTap: viewModel.submitQuery,
                onRemove: viewModel.removeRecentSearch,
                onClearAll: viewModel.clearRecentSearches,
              ),
            ),
          ),
        const SliverFillRemaining(
          hasScrollBody: false,
          child: AppEmptyState(
            icon: Icons.search,
            title: AppStrings.searchEmpty,
            message: AppStrings.searchExampleHint,
          ),
        ),
      ];
    }
    if (viewModel.loading) {
      return const <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: CircularProgressIndicator(semanticsLabel: 'Searching'),
          ),
        ),
      ];
    }
    if (viewModel.error != null) {
      return <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppEmptyState(
            icon: Icons.error_outline,
            title: AppStrings.genericError,
            message: viewModel.error,
            action: AppSecondaryButton(
              label: AppStrings.retry,
              onPressed: viewModel.retry,
            ),
          ),
        ),
      ];
    }
    if (viewModel.results.isEmpty) {
      return const <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppEmptyState(
            icon: Icons.search_off,
            title: AppStrings.noResultsHeadline,
            message: AppStrings.noResultsHint,
          ),
        ),
      ];
    }
    return <Widget>[
      SliverPadding(
        padding: EdgeInsets.fromLTRB(
          horizontal,
          0,
          horizontal,
          AppSpacing.xxl,
        ),
        sliver: SliverList.separated(
          itemCount: viewModel.results.length + (viewModel.hasMore ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) {
            if (index >= viewModel.results.length) {
              return Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: AppSecondaryButton(
                  label: viewModel.loadingMore ? 'Loading…' : 'Load more',
                  onPressed: viewModel.loadingMore ? null : viewModel.loadMore,
                ),
              );
            }
            final Screenshot row = viewModel.results[index];
            return _SearchResultCard(
              screenshot: row,
              normalizedQuery: viewModel.normalizedQuery,
              absolutePath: widget.storage.absolutePathFor(row.imagePath),
              folderPath:
                  viewModel.folderPathFor(row.folderId) ?? AppStrings.unfiled,
              onTap: () => widget.onOpenDetails(row),
            );
          },
        ),
      ),
    ];
  }
}

class _RecentSearchesSection extends StatelessWidget {
  const _RecentSearchesSection({
    required this.recents,
    required this.onTap,
    required this.onRemove,
    required this.onClearAll,
  });

  final List<RecentSearch> recents;
  final ValueChanged<String> onTap;
  final ValueChanged<int> onRemove;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                AppStrings.recentSearches,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: onClearAll,
              style: TextButton.styleFrom(
                minimumSize: const Size(
                  AppSizes.minTouchTarget,
                  AppSizes.minTouchTarget,
                ),
              ),
              child: const Text(AppStrings.clearAllRecentSearches),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: <Widget>[
              for (int i = 0; i < recents.length; i++) ...<Widget>[
                if (i > 0) Divider(color: brand.divider, height: 1),
                ListTile(
                  key: ValueKey<String>('recent_${recents[i].id}'),
                  minTileHeight: AppSizes.minTouchTarget + 8,
                  leading: Icon(
                    Icons.history_rounded,
                    color: brand.textSecondary,
                  ),
                  title: Text(
                    recents[i].displayQuery,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    tooltip: AppStrings.removeRecentSearch,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => onRemove(recents[i].id),
                  ),
                  onTap: () => onTap(recents[i].displayQuery),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _FolderScopeChoice {
  const _FolderScopeChoice(this.folderId);

  final int? folderId;
}

class _SearchResultCard extends StatelessWidget {
  const _SearchResultCard({
    required this.screenshot,
    required this.normalizedQuery,
    required this.absolutePath,
    required this.folderPath,
    required this.onTap,
  });

  final Screenshot screenshot;
  final String normalizedQuery;
  final String absolutePath;
  final String folderPath;
  final VoidCallback onTap;

  String _formatDate(DateTime utc) {
    final DateTime local = utc.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final bool ocrHasMatch =
        normalizedQuery.isNotEmpty &&
        screenshot.searchText.contains(normalizedQuery);
    final bool noteHasMatch =
        normalizedQuery.isNotEmpty &&
        screenshot.searchNote.contains(normalizedQuery);
    final String? tagMatch =
        normalizedQuery.isNotEmpty &&
            (screenshot.matchedTagName?.isNotEmpty ?? false)
        ? screenshot.matchedTagName
        : null;
    final bool nameHasMatch =
        normalizedQuery.isNotEmpty &&
        screenshot.searchDisplayName.contains(normalizedQuery);
    final bool legacyCategoryHasMatch =
        normalizedQuery.isNotEmpty &&
        screenshot.searchLegacyCategory.contains(normalizedQuery);
    final SearchSnippet snippet;
    final String? snippetLabel;
    if (ocrHasMatch) {
      snippet = buildSearchSnippet(screenshot.ocrText, normalizedQuery);
      snippetLabel = null;
    } else if (noteHasMatch) {
      snippet = buildSearchSnippet(screenshot.personalNote, normalizedQuery);
      snippetLabel = AppStrings.noteMatch;
    } else if (tagMatch != null) {
      snippet = buildSearchSnippet(tagMatch, normalizedQuery);
      snippetLabel = AppStrings.tagMatch;
    } else if (nameHasMatch) {
      snippet = buildSearchSnippet(
        screenshot.displayName ?? '',
        normalizedQuery,
      );
      snippetLabel = AppStrings.nameMatch;
    } else if (legacyCategoryHasMatch) {
      snippet = buildSearchSnippet(
        screenshot.legacyCategory,
        normalizedQuery,
      );
      snippetLabel = AppStrings.legacyCategoryMatch;
    } else {
      snippet = buildSearchSnippet(
        screenshot.originalFilename,
        normalizedQuery,
      );
      snippetLabel = normalizedQuery.isNotEmpty
          ? AppStrings.fileNameMatch
          : null;
    }
    final TextStyle baseStyle =
        Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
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
                width: 64,
                height: 64,
                cacheWidth: 144,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      screenshot.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (screenshot.isFavorite)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              AppStrings.favoriteIndicator,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: brand.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    if (snippet.text.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      if (snippetLabel != null)
                        Text(
                          snippetLabel,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: brand.textSecondary),
                        ),
                      Text.rich(
                        TextSpan(
                          style: baseStyle,
                          children: _snippetSpans(snippet, brand),
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          screenshot.categoryName,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: brand.textSecondary),
                        ),
                        Text(
                          folderPath,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: brand.textSecondary),
                        ),
                        Text(
                          _formatDate(screenshot.importedAt),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: brand.textSecondary),
                        ),
                        OcrStatusLabel(
                          compact: true,
                          status: screenshot.ocrStatus,
                        ),
                      ],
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

  List<InlineSpan> _snippetSpans(SearchSnippet snippet, AppBrandColors brand) {
    final List<InlineSpan> spans = <InlineSpan>[];
    if (snippet.truncatedStart) {
      spans.add(const TextSpan(text: '… '));
    }
    int cursor = 0;
    for (final SnippetHighlight highlight in snippet.highlights) {
      if (highlight.start > cursor) {
        spans.add(
          TextSpan(text: snippet.text.substring(cursor, highlight.start)),
        );
      }
      spans.add(
        TextSpan(
          text: snippet.text.substring(highlight.start, highlight.end),
          style: TextStyle(
            backgroundColor: brand.intelligenceContainer,
            color: brand.onIntelligenceContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      cursor = highlight.end;
    }
    if (cursor < snippet.text.length) {
      spans.add(TextSpan(text: snippet.text.substring(cursor)));
    }
    if (snippet.truncatedEnd) {
      spans.add(const TextSpan(text: ' …'));
    }
    return spans;
  }
}
