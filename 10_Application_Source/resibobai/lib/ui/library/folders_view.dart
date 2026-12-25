import 'package:flutter/material.dart';

import '../../app/folder_browser_view_model.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/utils/folder_rules.dart';
import '../../data/models/folder_models.dart';
import '../../data/models/screenshot.dart';
import '../../data/services/archive_storage_service.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/folder_picker_sheet.dart';
import '../home/home_screen.dart' show ScreenshotTile;
import '../settings/category_name_dialog.dart';

enum _FolderAction { newSubfolder, rename, move, delete }

/// Library Folders view: hierarchical virtual folder navigation, folder
/// management actions, Unfiled screenshots and direct screenshots inside the
/// open folder. Folders only change SQLite metadata; image files never move.
class FoldersView extends StatefulWidget {
  const FoldersView({
    super.key,
    required this.viewModel,
    required this.storage,
    required this.onOpenDetails,
  });

  final FolderBrowserViewModel viewModel;
  final ArchiveStorageService storage;
  final ValueChanged<Screenshot> onOpenDetails;

  @override
  State<FoldersView> createState() => _FoldersViewState();
}

class _FoldersViewState extends State<FoldersView> {
  bool _busy = false;

  FolderBrowserViewModel get viewModel => widget.viewModel;

  void _snack(String message) {
    if (!mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showConflict(String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.folderConflictTitle),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(AppStrings.folderDeleteConflictClose),
          ),
        ],
      ),
    );
  }

  Future<void> _createFolderIn(int? parentId) async {
    if (_busy) return;
    final bool? created = await showDialog<bool>(
      context: context,
      builder: (_) => CategoryNameDialog(
        title: AppStrings.newFolder,
        confirmLabel: AppStrings.create,
        labelText: AppStrings.folderNameLabel,
        validator: validateFolderName,
        maxLength: folderNameMaxLength,
        duplicateMessage: AppStrings.folderNameDuplicate,
        saveFailedMessage: AppStrings.folderSaveFailed,
        onSave: (String name) async {
          await viewModel.repository.createFolder(name: name, parentId: parentId);
        },
      ),
    );
    if (created == true && mounted) {
      _snack(AppStrings.folderCreated);
      await viewModel.refresh();
    }
  }

  Future<void> _createHeaderFolder() async {
    if (_busy) return;
    if (!viewModel.canCreateSubfolder) {
      _snack(AppStrings.folderDepthLimit);
      return;
    }
    await _createFolderIn(viewModel.currentFolderId);
  }

  Future<void> _newSubfolder(Folder folder) async {
    if (_busy) return;
    try {
      final List<Folder> path = await viewModel.repository.folderPath(
        folder.id,
      );
      if (!mounted) return;
      if (path.length >= maxFolderDepth) {
        _snack(AppStrings.folderDepthLimit);
        return;
      }
      await _createFolderIn(folder.id);
    } catch (_) {
      _snack(AppStrings.folderSaveFailed);
    }
  }

  Future<void> _renameFolder(Folder folder) async {
    if (_busy) return;
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (_) => CategoryNameDialog(
        title: AppStrings.renameFolder,
        confirmLabel: AppStrings.save,
        initialName: folder.name,
        labelText: AppStrings.folderNameLabel,
        validator: validateFolderName,
        maxLength: folderNameMaxLength,
        duplicateMessage: AppStrings.folderNameDuplicate,
        saveFailedMessage: AppStrings.folderSaveFailed,
        onSave: (String name) async {
          await viewModel.repository.renameFolder(folder.id, name);
        },
      ),
    );
    if (saved == true && mounted) {
      _snack(AppStrings.folderSaved);
      await viewModel.refresh();
    }
  }

  Future<void> _moveFolder(Folder folder) async {
    if (_busy) return;
    try {
      final Set<int> excluded = (await viewModel.repository.folderSubtreeIds(
        folder.id,
      )).toSet();
      if (!mounted) return;
      final FolderPickerSelection? result = await showFolderPicker(
        context,
        repository: viewModel.repository,
        title: AppStrings.moveFolder,
        rootLabel: AppStrings.topLevel,
        confirmLabel: AppStrings.moveHere,
        initialFolderId: folder.parentId,
        excludedFolderIds: excluded,
      );
      if (result == null || !mounted) return;
      if (result.folderId == folder.parentId) return;
      final List<String> conflicts = await viewModel.repository
          .folderMoveConflicts(folder.id, result.folderId);
      if (!mounted) return;
      if (conflicts.isNotEmpty) {
        await _showConflict(AppStrings.folderMoveConflictMessage(conflicts));
        return;
      }
      await viewModel.repository.moveFolder(folder.id, result.folderId);
      if (!mounted) return;
      _snack(AppStrings.folderMoved);
      await viewModel.refresh();
    } on FolderConflictException catch (error) {
      if (mounted) {
        await _showConflict(
          AppStrings.folderMoveConflictMessage(error.conflictingNames),
        );
      }
    } catch (_) {
      if (mounted) _snack(AppStrings.folderMoveFailed);
    }
  }

  Future<void> _deleteFolder(Folder folder) async {
    if (_busy) return;
    try {
      final List<String> conflicts = await viewModel.repository
          .folderDeleteConflicts(folder.id);
      if (!mounted) return;
      if (conflicts.isNotEmpty) {
        await _showConflict(AppStrings.folderDeleteConflictMessage(conflicts));
        return;
      }
      final FolderCounts counts = await viewModel.repository.folderCounts(
        folder.id,
      );
      final List<Folder> path = await viewModel.repository.folderPath(
        folder.id,
      );
      if (!mounted) return;
      final String? parentName = path.length >= 2
          ? path[path.length - 2].name
          : null;
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text(AppStrings.folderDeleteTitle),
          content: Text(
            '${folder.name}\n\n'
            '${AppStrings.folderDeleteMessage(screenshots: counts.directScreenshots, subfolders: counts.directSubfolders, parentName: parentName)}',
          ),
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
      try {
        await viewModel.repository.deleteFolder(folder.id);
        if (!mounted) return;
        _snack(AppStrings.folderDeleted);
        await viewModel.refresh();
      } on FolderConflictException catch (error) {
        if (mounted) {
          await _showConflict(
            AppStrings.folderDeleteConflictMessage(error.conflictingNames),
          );
        }
      } catch (_) {
        if (mounted) _snack(AppStrings.folderDeleteFailed);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    } catch (_) {
      if (mounted) _snack(AppStrings.folderDeleteFailed);
    }
  }

  Future<void> _handleAction(Folder folder, _FolderAction action) async {
    switch (action) {
      case _FolderAction.newSubfolder:
        await _newSubfolder(folder);
      case _FolderAction.rename:
        await _renameFolder(folder);
      case _FolderAction.move:
        await _moveFolder(folder);
      case _FolderAction.delete:
        await _deleteFolder(folder);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        if (viewModel.loading) {
          return const Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Loading folders',
            ),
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
        final double horizontal = AppSpacing.pageHorizontal(
          MediaQuery.sizeOf(context).width,
        );
        final bool rootEmpty =
            viewModel.atRoot &&
            viewModel.folders.isEmpty &&
            viewModel.unfiledCount == 0;
        if (rootEmpty) {
          return AppEmptyState(
            icon: Icons.folder_open_outlined,
            title: AppStrings.folderEmptyRoot,
            message: AppStrings.folderEmptyRootHint,
            action: AppPrimaryButton(
              label: AppStrings.newFolder,
              icon: Icons.create_new_folder_outlined,
              onPressed: _busy ? null : _createHeaderFolder,
            ),
          );
        }
        final AppBrandColors brand = AppBrandColors.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.fromLTRB(
                horizontal,
                0,
                horizontal,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final bool stacked =
                          MediaQuery.textScalerOf(context).scale(1) >= 1.6 ||
                          MediaQuery.sizeOf(context).width < 360;
                      final Widget? createButton =
                          viewModel.showingUnfiled
                          ? null
                          : AppSecondaryButton(
                              label: viewModel.currentFolderId == null
                                  ? AppStrings.newFolder
                                  : AppStrings.newSubfolder,
                              icon: Icons.create_new_folder_outlined,
                              onPressed: _busy || !viewModel.canCreateSubfolder
                                  ? null
                                  : _createHeaderFolder,
                            );
                      if (createButton == null) {
                        return _breadcrumbs(context);
                      }
                      if (stacked) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            _breadcrumbs(context),
                            const SizedBox(height: AppSpacing.xs),
                            createButton,
                          ],
                        );
                      }
                      return Row(
                        children: <Widget>[
                          Expanded(child: _breadcrumbs(context)),
                          const SizedBox(width: AppSpacing.sm),
                          createButton,
                        ],
                      );
                    },
                  ),
                  if (!viewModel.showingUnfiled &&
                      !viewModel.canCreateSubfolder) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      AppStrings.folderDepthLimit,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: brand.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(child: _body(context, horizontal)),
          ],
        );
      },
    );
  }

  Widget _breadcrumbs(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          if (viewModel.atRoot)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text(
                AppStrings.folders,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            )
          else
            TextButton(
              onPressed: _busy ? null : viewModel.openRoot,
              child: const Text(AppStrings.folders),
            ),
          for (int i = 0; i < viewModel.path.length; i++) ...<Widget>[
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: brand.textSecondary,
            ),
            if (i == viewModel.path.length - 1 && !viewModel.showingUnfiled)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Text(
                  viewModel.path[i].name,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              )
            else
              TextButton(
                onPressed: _busy
                    ? null
                    : () => viewModel.openFolder(viewModel.path[i].id),
                child: Text(viewModel.path[i].name),
              ),
          ],
          if (viewModel.showingUnfiled) ...<Widget>[
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: brand.textSecondary,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text(
                AppStrings.unfiled,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _body(BuildContext context, double horizontal) {
    final AppBrandColors brand = AppBrandColors.of(context);
    if (viewModel.showingUnfiled) {
      if (viewModel.screenshots.isEmpty) {
        return AppEmptyState(
          icon: Icons.inbox_outlined,
          title: AppStrings.unfiledEmpty,
          message: AppStrings.unfiledEmptyHint,
          action: AppSecondaryButton(
            label: AppStrings.backToFolders,
            onPressed: viewModel.openRoot,
          ),
        );
      }
      return LayoutBuilder(
        builder: (context, constraints) {
          final double available = constraints.maxWidth - horizontal * 2;
          final double tileWidth = _tileWidth(context, available);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              horizontal,
              0,
              horizontal,
              AppSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const AppSectionHeading(
                  title: AppStrings.unfiledScreenshotsSection,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  AppStrings.unfiledCountLabel(viewModel.unfiledCount),
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: brand.textSecondary),
                ),
                const SizedBox(height: AppSpacing.md),
                _screenshotWrap(context, tileWidth),
                _loadMore(),
              ],
            ),
          );
        },
      );
    }
    if (viewModel.currentFolderId != null) {
      if (viewModel.folders.isEmpty && viewModel.screenshots.isEmpty) {
        return const AppEmptyState(
          icon: Icons.folder_open_outlined,
          title: AppStrings.folderEmpty,
          message: AppStrings.folderEmptyHint,
        );
      }
      final FolderCounts counts = viewModel.currentCounts ??
          FolderCounts(
            folderId: viewModel.currentFolderId!,
            directScreenshots: viewModel.screenshots.length,
            recursiveScreenshots: viewModel.screenshots.length,
            directSubfolders: viewModel.folders.length,
            recursiveSubfolders: viewModel.folders.length,
          );
      return LayoutBuilder(
        builder: (context, constraints) {
          final double available = constraints.maxWidth - horizontal * 2;
          final double tileWidth = _tileWidth(context, available);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              horizontal,
              0,
              horizontal,
              AppSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (viewModel.folders.isNotEmpty) ...<Widget>[
                  const AppSectionHeading(title: AppStrings.subfoldersSection),
                  const SizedBox(height: AppSpacing.md),
                  for (final Folder folder in viewModel.folders) ...<Widget>[
                    _FolderCard(
                      folder: folder,
                      counts: viewModel.countsFor(folder.id),
                      onOpen: _busy
                          ? null
                          : () => viewModel.openFolder(folder.id),
                      onAction: _busy
                          ? null
                          : (action) => _handleAction(folder, action),
                    ),
                    const SizedBox(height: AppSpacing.cardGap),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                ],
                const AppSectionHeading(
                  title: AppStrings.folderScreenshotsSection,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  AppStrings.folderDirectSummary(
                    counts.directScreenshots,
                    counts.directSubfolders,
                  ),
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: brand.textSecondary),
                ),
                if (counts.recursiveSubfolders > 0) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    AppStrings.folderRecursiveSummary(
                      counts.recursiveScreenshots,
                      counts.recursiveSubfolders,
                    ),
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: brand.textSecondary),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                if (viewModel.screenshots.isEmpty)
                  Text(
                    AppStrings.folderNoScreenshots,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: brand.textSecondary,
                    ),
                  )
                else
                  _screenshotWrap(context, tileWidth),
                _loadMore(),
              ],
            ),
          );
        },
      );
    }
    // Root.
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            horizontal,
            0,
            horizontal,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final Folder folder in viewModel.folders) ...<Widget>[
                _FolderCard(
                  folder: folder,
                  counts: viewModel.countsFor(folder.id),
                  onOpen: _busy
                      ? null
                      : () => viewModel.openFolder(folder.id),
                  onAction: _busy
                      ? null
                      : (action) => _handleAction(folder, action),
                ),
                const SizedBox(height: AppSpacing.cardGap),
              ],
              if (viewModel.folders.isNotEmpty)
                const SizedBox(height: AppSpacing.sm),
              _UnfiledCard(
                count: viewModel.unfiledCount,
                onOpen: _busy ? null : viewModel.openUnfiled,
              ),
            ],
          ),
        );
      },
    );
  }

  double _tileWidth(BuildContext context, double available) {
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    final int columns = AppLayout.gridColumns(
      width: available,
      textScale: textScale,
    );
    return (available - AppSpacing.cardGap * (columns - 1)) / columns;
  }

  Widget _screenshotWrap(BuildContext context, double tileWidth) {
    return Wrap(
      spacing: AppSpacing.cardGap,
      runSpacing: AppSpacing.cardGap,
      children: viewModel.screenshots
          .map(
            (Screenshot item) => SizedBox(
              width: tileWidth,
              child: ScreenshotTile(
                key: ValueKey<String>('folder_shot_${item.id}'),
                screenshot: item,
                absolutePath: widget.storage.absolutePathFor(item.imagePath),
                onTap: () => widget.onOpenDetails(item),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _loadMore() {
    if (!viewModel.hasMoreScreenshots) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: AppSecondaryButton(
        label: viewModel.loadingMore ? 'Loading…' : 'Load more',
        onPressed: viewModel.loadingMore
            ? null
            : viewModel.loadMoreScreenshots,
      ),
    );
  }
}

class _FolderCard extends StatelessWidget {
  const _FolderCard({
    required this.folder,
    required this.counts,
    required this.onOpen,
    required this.onAction,
  });

  final Folder folder;
  final FolderCounts? counts;
  final VoidCallback? onOpen;
  final ValueChanged<_FolderAction>? onAction;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final FolderCounts c =
        counts ??
        FolderCounts(
          folderId: folder.id,
          directScreenshots: 0,
          recursiveScreenshots: 0,
          directSubfolders: 0,
          recursiveSubfolders: 0,
        );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.folder_rounded,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            folder.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            AppStrings.folderDirectSummary(
                              c.directScreenshots,
                              c.directSubfolders,
                            ),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: brand.textSecondary),
                          ),
                          if (c.recursiveSubfolders > 0) ...<Widget>[
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              AppStrings.folderRecursiveSummary(
                                c.recursiveScreenshots,
                                c.recursiveSubfolders,
                              ),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: brand.textSecondary),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          PopupMenuButton<_FolderAction>(
            tooltip: AppStrings.folderActionsFor(folder.name),
            enabled: onAction != null,
            onSelected: onAction,
            itemBuilder: (context) => <PopupMenuEntry<_FolderAction>>[
              const PopupMenuItem<_FolderAction>(
                value: _FolderAction.newSubfolder,
                child: _MenuRow(
                  icon: Icons.create_new_folder_outlined,
                  label: AppStrings.newSubfolder,
                ),
              ),
              const PopupMenuItem<_FolderAction>(
                value: _FolderAction.rename,
                child: _MenuRow(
                  icon: Icons.edit_outlined,
                  label: AppStrings.renameFolder,
                ),
              ),
              const PopupMenuItem<_FolderAction>(
                value: _FolderAction.move,
                child: _MenuRow(
                  icon: Icons.drive_file_move_outlined,
                  label: AppStrings.moveFolder,
                ),
              ),
              PopupMenuItem<_FolderAction>(
                value: _FolderAction.delete,
                child: _MenuRow(
                  icon: Icons.delete_outline,
                  label: AppStrings.deleteFolder,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 20, color: color),
        const SizedBox(width: AppSpacing.sm),
        Flexible(child: Text(label)),
      ],
    );
  }
}

class _UnfiledCard extends StatelessWidget {
  const _UnfiledCard({required this.count, required this.onOpen});

  final int count;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.inbox_outlined,
                  color: brand.textSecondary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      AppStrings.unfiled,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      AppStrings.unfiledCountLabel(count),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: brand.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
