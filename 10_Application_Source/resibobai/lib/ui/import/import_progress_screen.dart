import 'package:flutter/material.dart';

import '../../app/import_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/import_models.dart';
import '../../data/models/screenshot.dart';
import '../../data/repositories/screenshot_repository.dart';
import '../core/widgets/app_widgets.dart';

/// Import progress and summary screen. Starts the picker when opened; pops on
/// cancellation; shows calm real progress, real saved/failed counts and actual
/// OCR status counts.
class ImportProgressScreen extends StatefulWidget {
  const ImportProgressScreen({
    super.key,
    required this.controller,
    required this.repository,
    this.folderId,
  });

  final ImportController controller;
  final ScreenshotRepository repository;

  /// Destination folder for this import, or null for Unfiled.
  final int? folderId;

  @override
  State<ImportProgressScreen> createState() => _ImportProgressScreenState();
}

class _ImportProgressScreenState extends State<ImportProgressScreen> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    if (_started) return;
    _started = true;
    widget.controller.reset();
    final ImportSummary? summary = await widget.controller.importFromPicker(
      folderId: widget.folderId,
    );
    if (!mounted) return;
    if (summary == null && widget.controller.errorMessage == null) {
      // Picker cancelled or zero selection: return without changes.
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Import screenshots')),
      body: SafeArea(
        child: AppPagePadding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[
              widget.controller,
              widget.repository,
            ]),
            builder: (context, _) => _body(context),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final ImportController controller = widget.controller;
    final AppBrandColors brand = AppBrandColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    if (controller.importing) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                alignment: Alignment.center,
                child: Image.asset(
                  'assets/brand/smart-scan-primary.png',
                  width: 56,
                  height: 56,
                  semanticLabel: '${AppStrings.appName} logo',
                  filterQuality: FilterQuality.medium,
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  semanticsLabel: 'Importing',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Importing screenshots…',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Saved: ${controller.saved} · Failed: ${controller.failed}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: brand.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              if (controller.currentName != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  controller.currentName!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: brand.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      );
    }

    if (controller.errorMessage != null) {
      return AppEmptyState(
        icon: Icons.error_outline,
        title: AppStrings.genericError,
        message: controller.errorMessage,
        action: AppPrimaryButton(
          label: 'Close',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      );
    }

    final ImportSummary? summary = controller.summary;
    if (summary == null) {
      return const SizedBox.shrink();
    }

    if (summary.saved == 0 && summary.failed > 0) {
      return AppEmptyState(
        icon: Icons.error_outline,
        title: AppStrings.partialImport,
        message: AppStrings.importFailure,
        action: Column(
          children: [
            _FailedList(items: summary.items),
            const SizedBox(height: AppSpacing.lg),
            AppPrimaryButton(
              label: 'Close',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.lg),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppSpacing.xl),
            ),
            alignment: Alignment.center,
            child: Icon(
              summary.hasFailures
                  ? Icons.error_outline
                  : Icons.check_circle_outline,
              size: 32,
              color: summary.hasFailures ? brand.warning : brand.success,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            summary.hasFailures
                ? AppStrings.partialImport
                : AppStrings.importSuccess,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Saved: ${summary.saved} · Failed: ${summary.failed}'
            '${summary.duplicates > 0 ? ' · Duplicates skipped: ${summary.duplicates}' : ''}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: brand.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          FutureBuilder<OcrStatusCounts>(
            future: widget.repository.ocrStatusCounts(),
            builder: (context, snapshot) {
              final OcrStatusCounts counts =
                  snapshot.data ?? OcrStatusCounts.empty;
              if (counts.total == 0) return const SizedBox.shrink();
              return _OcrStatusCard(counts: counts);
            },
          ),
          if (summary.duplicates > 0) ...[
            const SizedBox(height: AppSpacing.xl),
            const AppSectionHeading(title: AppStrings.duplicatesSkipped),
            const SizedBox(height: AppSpacing.sm),
            _DuplicateList(items: summary.items),
          ],
          if (summary.items.any(
            (ImportItemResult r) => !r.succeeded && !r.isDuplicate,
          )) ...[
            const SizedBox(height: AppSpacing.xl),
            const AppSectionHeading(title: AppStrings.reviewFailedItems),
            const SizedBox(height: AppSpacing.sm),
            _FailedList(items: summary.items),
          ],
          const SizedBox(height: AppSpacing.xxl),
          SizedBox(
            width: double.infinity,
            child: AppPrimaryButton(
              label: 'Done',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    );
  }
}

class _DuplicateList extends StatelessWidget {
  const _DuplicateList({required this.items});

  final List<ImportItemResult> items;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final List<ImportItemResult> duplicates = items
        .where((ImportItemResult r) => r.isDuplicate)
        .toList();
    if (duplicates.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: duplicates
          .map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.originalFilename,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    AppStrings.duplicateSkippedReason,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: brand.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}

class _FailedList extends StatelessWidget {
  const _FailedList({required this.items});

  final List<ImportItemResult> items;

  String _reason(ImportFailureCode? code) => switch (code) {
    ImportFailureCode.storageFull => AppStrings.notEnoughStorage,
    ImportFailureCode.unsupportedFormat =>
      'This file type is not supported. Use PNG or JPEG.',
    ImportFailureCode.unreadableImage =>
      'This image could not be read.',
    ImportFailureCode.readFailed => 'This image could not be opened.',
    _ => AppStrings.importFailure,
  };

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final List<ImportItemResult> failed = items
        .where((ImportItemResult r) => !r.succeeded && !r.isDuplicate)
        .toList();
    if (failed.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: failed
          .map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.originalFilename,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    _reason(r.failure),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: brand.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}

class _OcrStatusCard extends StatelessWidget {
  const _OcrStatusCard({required this.counts});

  final OcrStatusCounts counts;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: brand.intelligenceContainer,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.document_scanner_outlined,
                size: 20,
                color: brand.onIntelligenceContainer,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    counts.processing > 0
                        ? AppStrings.ocrInProgress
                        : counts.pending > 0
                        ? AppStrings.ocrPending
                        : counts.recognized > 0
                        ? AppStrings.ocrComplete
                        : AppStrings.ocrPending,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Recognized: ${counts.recognized} · No text: ${counts.noText} · '
                    'Waiting: ${counts.waiting} · Failed: ${counts.failed}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: brand.textSecondary,
                    ),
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
