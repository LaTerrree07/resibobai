import 'package:flutter/material.dart';

import '../../app/search_view_model.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/utils/search_snippet.dart';
import '../../data/models/screenshot.dart';
import '../../data/models/settings_models.dart';
import '../../data/services/archive_storage_service.dart';
import '../core/widgets/app_search_field.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/screenshot_thumbnail.dart';

/// Search: debounced literal matching on recognized text and filename, category
/// chips (including Others), actual result count, contextual snippets with
/// true-match highlights and 30-record paging.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.viewModel,
    required this.storage,
    required this.onOpenDetails,
  });

  final SearchViewModel viewModel;
  final ArchiveStorageService storage;
  final ValueChanged<Screenshot> onOpenDetails;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.viewModel.query);
    widget.viewModel.addListener(_onViewModelChanged);
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onViewModelChanged);
    _controller.dispose();
    super.dispose();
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
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPaddingMin,
              AppSpacing.sm,
              AppSpacing.screenPaddingMin,
              0,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      AppStrings.searchHint,
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppSearchField(
                    controller: _controller,
                    onChanged: viewModel.setQuery,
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
                  if (viewModel.hasQuery &&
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
          ..._bodySlivers(context),
        ],
      ),
    );
  }

  List<Widget> _bodySlivers(BuildContext context) {
    final SearchViewModel viewModel = widget.viewModel;
    if (!viewModel.hasQuery) {
      return const <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: AppEmptyState(
            icon: Icons.search,
            title: AppStrings.searchEmpty,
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
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPaddingMin,
          0,
          AppSpacing.screenPaddingMin,
          AppSpacing.xxl,
        ),
        sliver: SliverList.separated(
          itemCount: viewModel.results.length + (viewModel.hasMore ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            if (index >= viewModel.results.length) {
              return Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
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
              onTap: () => widget.onOpenDetails(row),
            );
          },
        ),
      ),
    ];
  }
}

class _SearchResultCard extends StatelessWidget {
  const _SearchResultCard({
    required this.screenshot,
    required this.normalizedQuery,
    required this.absolutePath,
    required this.onTap,
  });

  final Screenshot screenshot;
  final String normalizedQuery;
  final String absolutePath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final bool ocrHasMatch =
        normalizedQuery.isNotEmpty &&
        screenshot.searchText.contains(normalizedQuery);
    final SearchSnippet snippet = ocrHasMatch
        ? buildSearchSnippet(screenshot.ocrText, normalizedQuery)
        : buildSearchSnippet(screenshot.originalFilename, normalizedQuery);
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
                      screenshot.originalFilename,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (snippet.text.isNotEmpty)
                      Text.rich(
                        TextSpan(
                          style: baseStyle,
                          children: _snippetSpans(
                            snippet,
                            brand,
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            screenshot.categoryName,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: brand.textSecondary),
                          ),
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
