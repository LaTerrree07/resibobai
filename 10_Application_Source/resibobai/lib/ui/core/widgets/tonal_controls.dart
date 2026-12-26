import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_dimens.dart';

/// One option inside a [TonalSegmentedControl].
class TonalSegment<T> {
  const TonalSegment({
    required this.value,
    required this.label,
    this.icon,
    this.key,
  });

  final T value;
  final String label;
  final IconData? icon;
  final Key? key;
}

/// Single-choice row with a tonal selected state. Uses a soft tonal
/// background, rounded corners and emphasized typography instead of a check
/// mark or radio icon. Semantics expose button and selected state; the row
/// keeps a minimum 48 dp touch target.
class TonalChoiceTile extends StatelessWidget {
  const TonalChoiceTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.semanticLabel,
    this.trailing,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final String? semanticLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color foreground = selected
        ? scheme.onPrimaryContainer
        : brand.textPrimary;
    final Duration motion = AppMotion.resolve(
      context,
      const Duration(milliseconds: 180),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: onTap,
          child: AnimatedContainer(
            duration: motion,
            curve: Curves.easeOut,
            constraints: const BoxConstraints(
              minHeight: AppSizes.minTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: selected ? scheme.primaryContainer : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(
                    icon,
                    size: AppSizes.iconAction,
                    color: selected ? foreground : brand.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: AnimatedDefaultTextStyle(
                    duration: motion,
                    curve: Curves.easeOut,
                    style:
                        (Theme.of(context).textTheme.titleMedium ??
                                const TextStyle())
                            .copyWith(
                              color: foreground,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                    child: Text(label),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tonal single-choice segmented control. Selected items use a soft tonal
/// background, rounded corners and emphasized typography instead of a check
/// mark. Semantics expose button and selected state; each segment keeps a
/// minimum 48 dp touch target.
class TonalSegmentedControl<T> extends StatelessWidget {
  const TonalSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final List<TonalSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Duration motion = AppMotion.resolve(
      context,
      const Duration(milliseconds: 180),
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.max,
        children: segments.map((TonalSegment<T> segment) {
          final bool isSelected = segment.value == selected;
          return Expanded(
            child: Semantics(
            button: true,
            selected: isSelected,
            label: segment.label,
            excludeSemantics: true,
            onTap: () {
              if (!isSelected) onChanged(segment.value);
            },
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: segment.key,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                onTap: () {
                  if (!isSelected) onChanged(segment.value);
                },
                child: AnimatedContainer(
                  duration: motion,
                  curve: Curves.easeOut,
                  constraints: const BoxConstraints(
                    minHeight: AppSizes.minTouchTarget,
                    minWidth: AppSizes.minTouchTarget,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? scheme.primaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      if (segment.icon != null) ...<Widget>[
                        Icon(
                          segment.icon,
                          size: AppSizes.iconCompact,
                          color: isSelected
                              ? scheme.onPrimaryContainer
                              : brand.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                      Flexible(
                        child: Text(
                          segment.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(
                              color: isSelected
                                  ? scheme.onPrimaryContainer
                                  : brand.textSecondary,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                      ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        }).toList(growable: false),
      ),
    );
  }
}
