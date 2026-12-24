import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../core/widgets/app_search_field.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/resibobai_wordmark.dart';

/// M03 Home foundation: brand header, headline, search entry, import action
/// placeholder and an honest empty-library state. Real counts, recent items
/// and category shortcuts are wired in M05/M06.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onOpenSettings,
    required this.onOpenSearch,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onOpenSearch;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return SafeArea(
      bottom: false,
      child: AppPagePadding(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: ResiboBaiWordmark(showTagline: true)),
                  IconButton(
                    tooltip: AppStrings.settings,
                    onPressed: onOpenSettings,
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              Text(
                AppStrings.homeHeadline,
                style: Theme.of(context).textTheme.displayLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                AppStrings.homeSubtitle,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: brand.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              AppSearchField(
                readOnly: true,
                onTap: onOpenSearch,
              ),
              const SizedBox(height: AppSpacing.lg),
              const AppPrimaryButton(
                label: AppStrings.importScreenshots,
                icon: Icons.add_photo_alternate_outlined,
                onPressed: null,
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppEmptyState(
                icon: Icons.photo_library_outlined,
                title: AppStrings.emptyLibrary,
                message: AppStrings.emptyLibraryHint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
