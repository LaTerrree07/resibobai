import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/utils/folder_rules.dart';
import '../../../data/models/folder_models.dart';
import '../../../data/repositories/screenshot_repository.dart';
import '../../settings/category_name_dialog.dart';
import 'app_widgets.dart';

/// Result of the folder picker. Null returned from [showFolderPicker] means
/// the user cancelled; a selection with a null [folderId] means Unfiled (for
/// screenshots) or Top level (for moving a folder).
class FolderPickerSelection {
  const FolderPickerSelection(this.folderId);

  final int? folderId;
}

Future<FolderPickerSelection?> showFolderPicker(
  BuildContext context, {
  required ScreenshotRepository repository,
  required String title,
  required String rootLabel,
  required String confirmLabel,
  int? initialFolderId,
  Set<int> excludedFolderIds = const <int>{},
}) {
  return showModalBottomSheet<FolderPickerSelection>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => FolderPickerSheet(
      repository: repository,
      title: title,
      rootLabel: rootLabel,
      confirmLabel: confirmLabel,
      initialFolderId: initialFolderId,
      excludedFolderIds: excludedFolderIds,
    ),
  );
}

/// Nested folder picker. The folder currently shown is the destination; the
/// destination path is always visible above the confirm button. Folder
/// changes use the same repository validation as every other folder action.
class FolderPickerSheet extends StatefulWidget {
  const FolderPickerSheet({
    super.key,
    required this.repository,
    required this.title,
    required this.rootLabel,
    required this.confirmLabel,
    this.initialFolderId,
    this.excludedFolderIds = const <int>{},
  });

  final ScreenshotRepository repository;
  final String title;
  final String rootLabel;
  final String confirmLabel;
  final int? initialFolderId;
  final Set<int> excludedFolderIds;

  @override
  State<FolderPickerSheet> createState() => _FolderPickerSheetState();
}

class _FolderPickerSheetState extends State<FolderPickerSheet> {
  int? _currentFolderId;
  List<Folder> _path = const <Folder>[];
  List<Folder> _children = const <Folder>[];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _currentFolderId = widget.excludedFolderIds.contains(widget.initialFolderId)
        ? null
        : widget.initialFolderId;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      List<Folder> path = const <Folder>[];
      if (_currentFolderId != null) {
        path = await widget.repository.folderPath(_currentFolderId!);
        if (path.isEmpty ||
            path.any((Folder f) => widget.excludedFolderIds.contains(f.id))) {
          _currentFolderId = null;
          path = const <Folder>[];
        }
      }
      final List<Folder> children =
          (await widget.repository.childFolders(_currentFolderId))
              .where((Folder f) => !widget.excludedFolderIds.contains(f.id))
              .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _path = path;
        _children = children;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = AppStrings.genericError;
      });
    }
  }

  Future<void> _navigate(int? folderId) async {
    if (_busy || _loading) return;
    if (folderId != null && widget.excludedFolderIds.contains(folderId)) return;
    setState(() => _currentFolderId = folderId);
    await _load();
  }

  Future<void> _createFolder() async {
    if (_busy || _loading) return;
    if (_path.length >= maxFolderDepth) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text(AppStrings.folderDepthLimit)),
        );
      return;
    }
    Folder? created;
    final bool? ok = await showDialog<bool>(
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
          created = await widget.repository.createFolder(
            name: name,
            parentId: _currentFolderId,
          );
        },
      ),
    );
    if (ok != true || created == null || !mounted) return;
    setState(() {
      _currentFolderId = created!.id;
      _busy = true;
    });
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  String get _destinationLabel => _path.isEmpty
      ? widget.rootLabel
      : _path.map((Folder f) => f.name).join(' > ');

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      widget.title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: AppStrings.close,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        AppStrings.destination,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: brand.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        _destinationLabel,
                        key: const ValueKey<String>('folder_picker_destination'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    TextButton(
                      onPressed: _busy || _currentFolderId == null
                          ? null
                          : () => _navigate(null),
                      child: Text(widget.rootLabel),
                    ),
                    for (int i = 0; i < _path.length; i++) ...<Widget>[
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: brand.textSecondary,
                      ),
                      if (i == _path.length - 1)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                          ),
                          child: Text(
                            _path[i].name,
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        )
                      else
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _navigate(_path[i].id),
                          child: Text(_path[i].name),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Flexible(
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(AppSpacing.xl),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : _error != null
                    ? AppEmptyState(
                        icon: Icons.error_outline,
                        title: AppStrings.genericError,
                        message: _error,
                        action: AppSecondaryButton(
                          label: AppStrings.retry,
                          onPressed: _load,
                        ),
                      )
                    : SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (_children.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.lg,
                                ),
                                child: Text(
                                  AppStrings.noSubfolders,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(color: brand.textSecondary),
                                ),
                              )
                            else
                              Card(
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  children: <Widget>[
                                    for (int i = 0; i < _children.length; i++)
                                      ...<Widget>[
                                        if (i > 0)
                                          Divider(
                                            color: brand.divider,
                                            height: 1,
                                          ),
                                        ListTile(
                                          minTileHeight: AppSizes.minTouchTarget,
                                          leading: const Icon(
                                            Icons.folder_outlined,
                                          ),
                                          title: Text(_children[i].name),
                                          trailing: const Icon(
                                            Icons.chevron_right_rounded,
                                          ),
                                          onTap: _busy
                                              ? null
                                              : () => _navigate(
                                                  _children[i].id,
                                                ),
                                        ),
                                      ],
                                  ],
                                ),
                              ),
                            const SizedBox(height: AppSpacing.md),
                            AppSecondaryButton(
                              label: AppStrings.folderPickerNewFolder,
                              icon: Icons.create_new_folder_outlined,
                              onPressed: _busy ? null : _createFolder,
                            ),
                            if (_path.length >= maxFolderDepth) ...<Widget>[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                AppStrings.folderDepthLimit,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: brand.textSecondary),
                              ),
                            ],
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppPrimaryButton(
                label: widget.confirmLabel,
                onPressed: _loading || _error != null
                    ? null
                    : () => Navigator.of(
                        context,
                      ).pop(FolderPickerSelection(_currentFolderId)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
