import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_dimens.dart';

/// Shared search field: 56 dp minimum height, clear action, accessible label
/// and focus outline.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.onTap,
    this.readOnly = false,
    this.enabled = true,
    this.autofocus = false,
    this.hintText = AppStrings.searchHint,
    this.textInputAction = TextInputAction.search,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final VoidCallback? onTap;
  final bool readOnly;
  final bool enabled;
  final bool autofocus;
  final String hintText;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      autofocus: autofocus,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      onTap: onTap,
      readOnly: readOnly,
      textInputAction: textInputAction,
      textAlignVertical: TextAlignVertical.center,
      style: text.bodyLarge,
      decoration: InputDecoration(
        constraints: const BoxConstraints(
          minHeight: AppSizes.searchFieldMinHeight,
        ),
        hintText: hintText,
        hintStyle: text.bodyLarge?.copyWith(color: brand.textSecondary),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 22,
          color: brand.textSecondary,
        ),
        suffixIcon: controller != null && controller!.text.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close),
                onPressed: onClear,
              )
            : readOnly && onTap != null
            ? Icon(
                Icons.arrow_forward_rounded,
                size: AppSizes.iconCompact,
                color: brand.textSecondary,
              )
            : null,
        helperStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: brand.textSecondary,
        ),
      ),
    );
  }
}
