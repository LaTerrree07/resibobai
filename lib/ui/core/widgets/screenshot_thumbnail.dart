import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_dimens.dart';
import 'package:resibobai/data/models/app_enums.dart';

/// Bounded thumbnail for an archive image. The whole source image is kept in
/// a consistent preview frame (contain, never a destructive crop) with a
/// missing-file fallback.
class ScreenshotThumbnail extends StatelessWidget {
  const ScreenshotThumbnail({
    super.key,
    required this.absolutePath,
    this.width,
    this.height,
    this.borderRadius = AppRadius.radiusSm,
    this.cacheWidth = 320,
  });

  final String absolutePath;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return ClipRRect(
      borderRadius: borderRadius,
      child: Container(
        width: width,
        height: height,
        color: brand.brandDeepSpace,
        child: Image.file(
          File(absolutePath),
          fit: BoxFit.contain,
          cacheWidth: cacheWidth,
          filterQuality: FilterQuality.low,
          errorBuilder: (context, error, stackTrace) => _MissingImage(
            brand: brand,
            compact: width != null && width! < 96,
          ),
        ),
      ),
    );
  }
}

class _MissingImage extends StatelessWidget {
  const _MissingImage({required this.brand, required this.compact});

  final AppBrandColors brand;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    // Deep space is a dark surface for the fallback icon even in light theme.
    const Color foreground = Colors.white;
    return Container(
      color: brand.brandDeepSpace,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.broken_image_outlined,
            color: foreground,
            size: compact ? 20 : 32,
          ),
          if (!compact) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              AppStrings.imageUnavailable,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: foreground,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// OCR status indicator with icon and text, never color alone.
class OcrStatusLabel extends StatelessWidget {
  const OcrStatusLabel({super.key, required this.status, this.compact = false});

  final OcrStatus status;
  final bool compact;

  static String labelFor(OcrStatus status) => switch (status) {
    OcrStatus.pending => AppStrings.ocrPending,
    OcrStatus.processing => AppStrings.ocrInProgress,
    OcrStatus.recognized => 'Text recognized',
    OcrStatus.noText => AppStrings.noReadableText,
    OcrStatus.failed => 'Text recognition failed',
  };

  static IconData iconFor(OcrStatus status) => switch (status) {
    OcrStatus.pending => Icons.schedule_outlined,
    OcrStatus.processing => Icons.autorenew,
    OcrStatus.recognized => Icons.text_snippet_outlined,
    OcrStatus.noText => Icons.text_fields_outlined,
    OcrStatus.failed => Icons.error_outline,
  };

  Color _color(AppBrandColors brand) => switch (status) {
    OcrStatus.recognized => brand.textSecondary,
    OcrStatus.failed => brand.error,
    OcrStatus.pending || OcrStatus.processing => brand.information,
    OcrStatus.noText => brand.textSecondary,
  };

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final String label = labelFor(status);
    if (compact) {
      return Semantics(
        label: label,
        child: Tooltip(
          message: label,
          child: Icon(iconFor(status), size: 18, color: _color(brand)),
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(iconFor(status), size: 16, color: _color(brand)),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _color(brand),
            ),
          ),
        ),
      ],
    );
  }
}
