import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../core/widgets/app_widgets.dart';

/// M05 Library foundation with an enabled import action. Real ready records,
/// categories, sorting and grid/list views are wired in M06.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key, required this.onImport});

  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: AppPagePadding(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: AppSpacing.sm),
            Semantics(
              header: true,
              child: Text(
                AppStrings.libraryTitle,
                style: Theme.of(context).textTheme.headlineLarge,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppPrimaryButton(
              label: AppStrings.importScreenshots,
              icon: Icons.add_photo_alternate_outlined,
              onPressed: onImport,
            ),
            const Expanded(
              child: AppEmptyState(
                icon: Icons.photo_library_outlined,
                title: AppStrings.emptyLibrary,
                message: AppStrings.emptyLibraryHint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
