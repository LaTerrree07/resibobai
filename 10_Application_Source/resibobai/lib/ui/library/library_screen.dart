import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../core/widgets/app_widgets.dart';

/// M03 Library foundation. Real ready records, categories, sorting and
/// grid/list views are wired in M06.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: const AppPagePadding(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 8),
            Text(
              AppStrings.libraryTitle,
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 36 / 28),
            ),
            Expanded(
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
