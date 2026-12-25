import 'dart:io';

import 'package:flutter/material.dart';

import '../../app/app_dependencies.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/app_enums.dart';
import '../../data/models/screenshot.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/screenshot_thumbnail.dart';
import '../image_viewer/image_viewer_screen.dart';
import 'category_selector_sheet.dart';

/// Screenshot details: actual image preview, category, import date, OCR
/// status and selectable recognized text. Archive actions (copy/share/delete)
/// are wired in M10; OCR retry in M07.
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
        _fileExists = exists;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _row = null;
        _fileExists = false;
      });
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

  void _openViewer(Screenshot row) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ImageViewerScreen(
          absolutePath: widget.dependencies.storage.absolutePathFor(
            row.imagePath,
          ),
          title: row.originalFilename,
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
      appBar: AppBar(title: const Text(AppStrings.detailsTitle)),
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
    final String? absolutePath = _fileExists
        ? widget.dependencies.storage.absolutePathFor(row.imagePath)
        : null;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        if (absolutePath != null)
          Semantics(
            button: true,
            label: 'Open full image, ${row.originalFilename}',
            child: GestureDetector(
              key: const ValueKey<String>('open-image'),
              onTap: () => _openViewer(row),
              child: ClipRRect(
                borderRadius: AppRadius.radiusMd,
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: 160,
                    maxHeight: 360,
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
          )
        else
          _MissingImageBox(
            onBack: () => Navigator.of(context).maybePop(),
          ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          row.originalFilename,
          style: Theme.of(context).textTheme.headlineSmall,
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
                Row(
                  children: [
                    Expanded(
                      child: Column(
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
                    ),
                    TextButton(
                      onPressed: () => _changeCategory(row),
                      child: const Text(AppStrings.changeCategory),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Imported: ${_formatDate(row.importedAt)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: brand.textSecondary,
                  ),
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
        const SizedBox(height: AppSpacing.xxl),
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
              const SizedBox(height: AppSpacing.sm),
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
