import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../core/widgets/app_search_field.dart';
import '../core/widgets/app_widgets.dart';

/// M03 Search foundation with the shared search field and empty-query
/// guidance. Local text retrieval is wired in M09.
class SearchScreen extends StatelessWidget {
  const SearchScreen({super.key});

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
                AppStrings.searchHint,
                style: Theme.of(context).textTheme.headlineLarge,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const AppSearchField(enabled: false),
            const Expanded(
              child: AppEmptyState(
                icon: Icons.search,
                title: AppStrings.searchEmpty,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
