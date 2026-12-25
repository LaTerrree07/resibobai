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
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: brand.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: segments.map((TonalSegment<T> segment) {
          final bool isSelected = segment.value == selected;
          return Semantics(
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
                  duration: const Duration(milliseconds: 180),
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
                        ? scheme.secondaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (segment.icon != null) ...<Widget>[
                        Icon(
                          segment.icon,
                          size: 18,
                          color: isSelected
                              ? scheme.onSecondaryContainer
                              : brand.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                      Text(
                        segment.label,
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(
                              color: isSelected
                                  ? scheme.onSecondaryContainer
                                  : brand.textSecondary,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                      ),
                    ],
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
