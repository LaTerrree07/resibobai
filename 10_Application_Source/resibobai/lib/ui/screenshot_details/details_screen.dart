import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../../app/app_dependencies.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/utils/name_rules.dart';
import '../../data/models/app_enums.dart';
import '../../data/models/folder_models.dart';
import '../../data/models/screenshot.dart';
import '../../data/models/tag.dart';
import '../../data/repositories/screenshot_repository.dart';
import '../../data/services/deletion_service.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/folder_picker_sheet.dart';
import '../core/widgets/screenshot_thumbnail.dart';
import '../image_viewer/image_viewer_screen.dart';
import 'category_selector_sheet.dart';
import 'tag_selector_sheet.dart';

/// Screenshot details: image-first preview with a visible "View full image"
/// affordance, category, import date, OCR status, selectable recognized text,
/// labeled copy/share actions and single-item delete with confirmation.
class DetailsScreen extends StatefulWidget {
  const DetailsScreen({
    super.key,
    required this.dependencies,
    required this.screenshotId,
  });

  final AppDependencies dependencies;
  final int screenshotId;

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  Screenshot? _row;
  List<Tag> _tags = const <Tag>[];
  List<Folder> _folderPath = const <Folder>[];
  bool _loading = true;
  bool _fileExists = false;

  @override
  void initState() {
    super.initState();
    widget.dependencies.screenshots.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    widget.dependencies.screenshots.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final Screenshot? row = await widget.dependencies.screenshots.getById(
        widget.screenshotId,
      );
      List<Tag> tags = const <Tag>[];
      List<Folder> folderPath = const <Folder>[];
      if (row != null) {
        try {
          tags = await widget.dependencies.screenshots.tagsForScreenshot(
            widget.screenshotId,
          );
        } catch (_) {
          tags = const <Tag>[];
        }
        if (row.folderId != null) {
          try {
            folderPath = await widget.dependencies.screenshots.folderPath(
              row.folderId!,
            );
          } catch (_) {
            folderPath = const <Folder>[];
          }
        }
      }
      bool exists = false;
      if (row != null && row.lifecycleStatus == LifecycleStatus.ready) {
        try {
          exists = widget.dependencies.storage.existsSync(row.imagePath);
        } catch (_) {
          exists = false;
        }
      }
      if (!mounted) return;
      setState(() {
        _row = row;
        _tags = tags;
        _folderPath = folderPath;
        _fileExists = exists;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _row = null;
        _folderPath = const <Folder>[];
        _fileExists = false;
      });
    }
  }

  Future<void> _moveToFolder(Screenshot row) async {
    final FolderPickerSelection? selection = await showFolderPicker(
      context,
      repository: widget.dependencies.screenshots,
      title: AppStrings.moveToFolder,
      rootLabel: AppStrings.unfiled,
      confirmLabel: AppStrings.moveHere,
      initialFolderId: row.folderId,
    );
    if (selection == null || !mounted) return;
    if (selection.folderId == row.folderId) return;
    try {
      await widget.dependencies.screenshots.moveScreenshotToFolder(
        row.id,
        selection.folderId,
        updatedAt: DateTime.now().toUtc(),
      );
      if (!mounted) return;
      _showSnack(
        selection.folderId == null
            ? AppStrings.folderRemoved
            : AppStrings.folderMovedTo,
      );
      await _reload();
    } catch (_) {
      if (mounted) _showSnack(AppStrings.folderUpdateFailed);
    }
  }

  Future<void> _removeFromFolder(Screenshot row) async {
    if (row.folderId == null) return;
    try {
      await widget.dependencies.screenshots.removeScreenshotFromFolder(
        row.id,
        updatedAt: DateTime.now().toUtc(),
      );
      if (!mounted) return;
      _showSnack(AppStrings.folderRemoved);
      await _reload();
    } catch (_) {
      if (mounted) _showSnack(AppStrings.folderUpdateFailed);
    }
  }

  Future<void> _changeCategory(Screenshot row) async {
    final bool? changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => CategorySelectorSheet(
        screenshotId: row.id,
        currentCategoryId: row.categoryId,
        repository: widget.dependencies.screenshots,
      ),
    );
    if (changed == true && mounted) {
      await _reload();
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _copyText(Screenshot row) async {
    try {
      await Clipboard.setData(ClipboardData(text: row.ocrText));
      _showSnack(AppStrings.textCopied);
    } catch (_) {
      _showSnack(AppStrings.copyFailed);
    }
  }

  Future<void> _share(Screenshot row) async {
    final sharePort = widget.dependencies.sharePort;
    if (sharePort == null) return;
    if (!_fileExists) {
      _showSnack(AppStrings.shareFailed);
      return;
    }
    try {
      await sharePort.shareFile(
        absolutePath: widget.dependencies.storage.absolutePathFor(row.imagePath),
      );
    } catch (_) {
      _showSnack(AppStrings.shareFailed);
    }
  }

  Future<void> _confirmDelete(Screenshot row) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.deleteTitle),
        content: const Text(AppStrings.deleteDialogMessage),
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
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final deletionService = widget.dependencies.deletionService;
    final DeleteResult result = deletionService == null
        ? DeleteResult.failed
        : await deletionService.deleteById(row.id);
    if (result == DeleteResult.deleted) {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.deleteSuccess)),
      );
      if (navigator.canPop()) navigator.pop();
    } else {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.deleteFailed)),
      );
    }
  }

  Future<void> _toggleFavorite(Screenshot row) async {
    final bool next = !row.isFavorite;
    try {
      await widget.dependencies.screenshots.setFavorite(
        row.id,
        next,
        updatedAt: DateTime.now().toUtc(),
      );
      _showSnack(
        next ? AppStrings.addedToFavorites : AppStrings.removedFromFavorites,
      );
      await _reload();
    } catch (_) {
      _showSnack(AppStrings.favoriteUpdateFailed);
    }
  }

  Future<void> _openTagSheet(Screenshot row) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => TagSelectorSheet(
        screenshotId: row.id,
        repository: widget.dependencies.screenshots,
      ),
    );
    if (mounted) await _reload();
  }

  Future<void> _detachTag(Screenshot row, Tag tag) async {
    try {
      await widget.dependencies.screenshots.detachTag(row.id, tag.id);
      await _reload();
    } catch (_) {
      _showSnack(AppStrings.tagUpdateFailed);
    }
  }

  Future<void> _editNote(Screenshot row) async {
    final String? result = await showDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(
        row: row,
        repository: widget.dependencies.screenshots,
      ),
    );
    if (result == 'saved') _showSnack(AppStrings.noteSaved);
    if (result == 'removed') _showSnack(AppStrings.noteRemoved);
  }

  Future<void> _rename(Screenshot row) async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (_) => _RenameDialog(
        row: row,
        repository: widget.dependencies.screenshots,
      ),
    );
    if (saved == true) _showSnack(AppStrings.nameSaved);
  }

  void _openViewer(Screenshot row) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ImageViewerScreen(
          absolutePath: widget.dependencies.storage.absolutePathFor(
            row.imagePath,
          ),
          title: row.displayTitle,
        ),
      ),
    );
  }

  String _formatDate(DateTime utc) {
    final DateTime local = utc.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.detailsTitle),
        actions: _row == null
            ? const <Widget>[]
            : <Widget>[
                IconButton(
                  tooltip: AppStrings.share,
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => _share(_row!),
                ),
                PopupMenuButton<String>(
                  tooltip: AppStrings.archiveActions,
                  onSelected: (String value) {
                    if (value == 'delete') _confirmDelete(_row!);
                  },
                  itemBuilder: (context) => <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.delete_outline,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          const Text(AppStrings.delete),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _row == null
            ? AppEmptyState(
                icon: Icons.image_not_supported_outlined,
                title: AppStrings.imageUnavailable,
                action: AppSecondaryButton(
                  label: AppStrings.backToLibrary,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              )
            : _details(context, _row!),
      ),
    );
  }

  Widget _details(BuildContext context, Screenshot row) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final double horizontal = AppSpacing.pageHorizontal(
      MediaQuery.sizeOf(context).width,
    );
    final String? absolutePath = _fileExists
        ? widget.dependencies.storage.absolutePathFor(row.imagePath)
        : null;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        horizontal,
        AppSpacing.lg,
        horizontal,
        AppSpacing.xxl,
      ),
      children: [
        if (absolutePath != null) ...[
          Semantics(
            button: true,
            label: 'Open full image, ${row.displayTitle}',
            child: GestureDetector(
              key: const ValueKey<String>('open-image'),
              onTap: () => _openViewer(row),
              child: ClipRRect(
                borderRadius: AppRadius.radiusMd,
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: 160,
                    maxHeight: 380,
                  ),
                  color: brand.brandDeepSpace,
                  child: Image.file(
                    File(absolutePath),
                    fit: BoxFit.contain,
                    cacheWidth: 900,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 200,
                      alignment: Alignment.center,
                      color: brand.brandDeepSpace,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white,
                            size: 40,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            AppStrings.imageUnavailable,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _openViewer(row),
              icon: const Icon(Icons.zoom_out_map, size: 20),
              label: const Text(AppStrings.viewFullImage),
            ),
          ),
        ] else
          _MissingImageBox(
            onBack: () => Navigator.of(context).maybePop(),
          ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                row.displayTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: row.isFavorite
                  ? AppStrings.removeFromFavorites
                  : AppStrings.addToFavorites,
              icon: Icon(
                row.isFavorite
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
                color: row.isFavorite
                    ? Theme.of(context).colorScheme.primary
                    : null,
              ),
              onPressed: () => _toggleFavorite(row),
            ),
            IconButton(
              tooltip: AppStrings.renameScreenshot,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _rename(row),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        OcrStatusLabel(status: row.ocrStatus),
        const SizedBox(height: AppSpacing.lg),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Category',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: brand.textSecondary),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          row.categoryName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: () => _changeCategory(row),
                      child: const Text(AppStrings.changeCategory),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Divider(color: brand.divider),
                const SizedBox(height: AppSpacing.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 16,
                      color: brand.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Imported: ${_formatDate(row.importedAt)}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: brand.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const AppSectionHeading(title: AppStrings.recognizedText),
        const SizedBox(height: AppSpacing.md),
        _OcrSection(
          row: row,
          onRetry: widget.dependencies.ocrQueue == null
              ? null
              : () => widget.dependencies.ocrQueue!.retry(row.id),
        ),
        const SizedBox(height: AppSpacing.xl),
        const AppSectionHeading(title: AppStrings.personalNote),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (row.personalNote.trim().isEmpty)
                  Text(
                    AppStrings.noPersonalNote,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: brand.textSecondary,
                    ),
                  )
                else
                  Text(
                    row.personalNote,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                const SizedBox(height: AppSpacing.md),
                AppSecondaryButton(
                  label: row.personalNote.trim().isEmpty
                      ? AppStrings.addNote
                      : AppStrings.editNote,
                  icon: row.personalNote.trim().isEmpty
                      ? Icons.note_add_outlined
                      : Icons.edit_note_outlined,
                  onPressed: () => _editNote(row),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const AppSectionHeading(title: AppStrings.tags),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (_tags.isEmpty)
                  Text(
                    AppStrings.noTagsYet,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: brand.textSecondary,
                    ),
                  )
                else
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: _tags
                        .map(
                          (Tag tag) => TagChip(
                            name: tag.name,
                            onDeleted: () => _detachTag(row, tag),
                          ),
                        )
                        .toList(),
                  ),
                const SizedBox(height: AppSpacing.md),
                AppSecondaryButton(
                  label: AppStrings.addTags,
                  icon: Icons.sell_outlined,
                  onPressed: () => _openTagSheet(row),
                ),
              ],
            ),
          ),
        ),
        if (row.ocrText.trim().isNotEmpty || absolutePath != null) ...[
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              if (row.ocrText.trim().isNotEmpty)
                AppSecondaryButton(
                  label: AppStrings.copyText,
                  icon: Icons.copy_outlined,
                  onPressed: () => _copyText(row),
                ),
              AppSecondaryButton(
                label: AppStrings.share,
                icon: Icons.share_outlined,
                onPressed: () => _share(row),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        const AppSectionHeading(title: AppStrings.folder),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  row.folderId == null
                      ? AppStrings.unfiled
                      : _folderPath.map((Folder f) => f.name).join(' > '),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                AppSecondaryButton(
                  label: AppStrings.moveToFolder,
                  icon: Icons.drive_file_move_outlined,
                  onPressed: () => _moveToFolder(row),
                ),
                if (row.folderId != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  AppSecondaryButton(
                    label: AppStrings.removeFromFolder,
                    icon: Icons.folder_off_outlined,
                    onPressed: () => _removeFromFolder(row),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

class _MissingImageBox extends StatelessWidget {
  const _MissingImageBox({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          children: [
            Icon(
              Icons.image_not_supported_outlined,
              size: 48,
              color: brand.textSecondary,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              AppStrings.imageUnavailable,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            AppSecondaryButton(
              label: AppStrings.backToLibrary,
              onPressed: onBack,
            ),
          ],
        ),
      ),
    );
  }
}

class _OcrSection extends StatelessWidget {
  const _OcrSection({required this.row, this.onRetry});

  final Screenshot row;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    switch (row.ocrStatus) {
      case OcrStatus.recognized:
        if (row.ocrText.trim().isEmpty) {
          return _StatusCard(
            icon: Icons.text_fields_outlined,
            message: AppStrings.noReadableTextHint,
          );
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: SelectableText(
              row.ocrText,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        );
      case OcrStatus.pending:
        return _StatusCard(
          icon: Icons.schedule_outlined,
          message: AppStrings.ocrPending,
        );
      case OcrStatus.processing:
        return _StatusCard(
          icon: Icons.autorenew,
          message: AppStrings.ocrInProgress,
        );
      case OcrStatus.noText:
        return _StatusCard(
          icon: Icons.text_fields_outlined,
          message: AppStrings.noReadableTextHint,
        );
      case OcrStatus.failed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StatusCard(
              icon: Icons.error_outline,
              message: AppStrings.ocrError,
              color: brand.error,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.sm),
              AppSecondaryButton(
                label: AppStrings.retryOcr,
                icon: Icons.refresh,
                onPressed: onRetry,
              ),
            ],
            if (row.ocrText.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Previously recognized text:',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: brand.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.cardPadding),
                  child: SelectableText(
                    row.ocrText,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ),
            ],
          ],
        );
    }
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.icon, required this.message, this.color});

  final IconData icon;
  final String message;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color ?? brand.textSecondary),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.row, required this.repository});

  final Screenshot row;
  final ScreenshotRepository repository;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.row.personalNote,
  );
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String note = normalizePersonalNote(_controller.text);
    final String? validation = validatePersonalNote(note);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.updatePersonalNote(
        widget.row.id,
        note,
        updatedAt: DateTime.now().toUtc(),
      );
      if (mounted) Navigator.of(context).pop('saved');
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = AppStrings.noteSaveFailed;
        });
      }
    }
  }

  Future<void> _remove() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(AppStrings.removeNoteTitle),
        content: const Text(AppStrings.removeNoteMessage),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(AppStrings.removeNote),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.updatePersonalNote(
        widget.row.id,
        '',
        updatedAt: DateTime.now().toUtc(),
      );
      if (mounted) Navigator.of(context).pop('removed');
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = AppStrings.noteSaveFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasNote = widget.row.personalNote.trim().isNotEmpty;
    return AlertDialog(
      title: const Text(AppStrings.personalNote),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: _controller,
              autofocus: true,
              enabled: !_busy,
              minLines: 4,
              maxLines: 8,
              maxLength: personalNoteMaxLength,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: AppStrings.personalNote,
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
            if (hasNote)
              TextButton.icon(
                onPressed: _busy ? null : _remove,
                icon: const Icon(Icons.delete_outline, size: 20),
                label: const Text(AppStrings.removeNote),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop('cancel'),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text(AppStrings.saveNote),
        ),
      ],
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.row, required this.repository});

  final Screenshot row;
  final ScreenshotRepository repository;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.row.displayTitle,
  );
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save(String? name) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.updateDisplayName(
        widget.row.id,
        name,
        updatedAt: DateTime.now().toUtc(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = AppStrings.nameSaveFailed;
        });
      }
    }
  }

  void _saveValidated() {
    final String? validation = validateDisplayName(_controller.text);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    _save(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(AppStrings.renameScreenshot),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              enabled: !_busy,
              maxLength: displayNameMaxLength,
              decoration: InputDecoration(
                labelText: AppStrings.displayNameLabel,
                errorText: _error,
              ),
            ),
            if (widget.row.displayName != null)
              TextButton(
                onPressed: _busy ? null : () => _save(null),
                child: const Text(AppStrings.resetToOriginal),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _saveValidated,
          child: const Text(AppStrings.save),
        ),
      ],
    );
  }
}
