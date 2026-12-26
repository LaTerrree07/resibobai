import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/theme/app_typography.dart';

/// Brand lockup: approved C1 tile from the bundled PNG export followed by the
/// Manrope 800 wordmark. `Resibo` uses the theme text color and `Bai` uses the
/// approved primary color for the current theme.
class ResiboBaiWordmark extends StatelessWidget {
  const ResiboBaiWordmark({
    super.key,
    this.showTagline = false,
    this.tileSize = AppSizes.brandTile,
    this.wordmarkStyle,
  });

  final bool showTagline;
  final double tileSize;
  final TextStyle? wordmarkStyle;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final TextStyle base = (wordmarkStyle ?? AppTypography.wordmark).copyWith(
      color: brand.textPrimary,
    );
    final TextStyle accent = base.copyWith(color: Theme.of(context).colorScheme.primary);

    final Widget lockup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/brand/smart-scan-primary.png',
          width: tileSize,
          height: tileSize,
          semanticLabel: '${AppStrings.appName} logo',
          filterQuality: FilterQuality.medium,
        ),
        SizedBox(width: tileSize * 0.25),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'Resibo', style: base),
                TextSpan(text: 'Bai', style: accent),
              ],
            ),
            semanticsLabel: AppStrings.appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    if (!showTagline) {
      return Semantics(container: true, label: AppStrings.appName, child: lockup);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        lockup,
        const SizedBox(height: AppSpacing.xs),
        Text(
          AppStrings.tagline,
          style: AppTypography.tagline.copyWith(color: brand.textSecondary),
        ),
      ],
    );
  }
}
