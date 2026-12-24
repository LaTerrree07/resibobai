import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/constants/app_strings.dart';
import '../core/theme/app_dimens.dart';
import '../core/theme/app_theme.dart';
import '../ui/core/widgets/app_widgets.dart';
import '../ui/core/widgets/resibobai_wordmark.dart';

/// Root application widget. M02 provides the approved Material 3 theme,
/// Light/Dark/System theme mode selection (persisted in M04) and the visual
/// foundation screen.
class ResiboBaiApp extends StatefulWidget {
  const ResiboBaiApp({super.key, this.initialThemeMode = ThemeMode.system});

  final ThemeMode initialThemeMode;

  @override
  State<ResiboBaiApp> createState() => _ResiboBaiAppState();
}

class _ResiboBaiAppState extends State<ResiboBaiApp> {
  late ThemeMode _themeMode = widget.initialThemeMode;

  @override
  void didUpdateWidget(covariant ResiboBaiApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialThemeMode != widget.initialThemeMode) {
      _themeMode = widget.initialThemeMode;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode,
      home: Builder(
        builder: (context) {
          final AppBrandColors brand = AppBrandColors.of(context);
          return Scaffold(
            body: SafeArea(
              child: AppPagePadding(
                child: SingleChildScrollView(
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ResiboBaiWordmark(showTagline: true),
                    const SizedBox(height: AppSpacing.xxxl),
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
                    const SizedBox(height: AppSpacing.xxl),
                    AppPrimaryButton(
                      label: AppStrings.importScreenshots,
                      icon: Icons.add_photo_alternate_outlined,
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Import is added in M05.'),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeading(title: AppStrings.theme),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        _ThemeChoice(
                          label: AppStrings.themeLight,
                          selected: _themeMode == ThemeMode.light,
                          onSelected: () =>
                              setState(() => _themeMode = ThemeMode.light),
                        ),
                        _ThemeChoice(
                          label: AppStrings.themeDark,
                          selected: _themeMode == ThemeMode.dark,
                          onSelected: () =>
                              setState(() => _themeMode = ThemeMode.dark),
                        ),
                        _ThemeChoice(
                          label: AppStrings.themeSystem,
                          selected: _themeMode == ThemeMode.system,
                          onSelected: () =>
                              setState(() => _themeMode = ThemeMode.system),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxxl),
                  ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ThemeChoice extends StatelessWidget {
  const _ThemeChoice({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }
}
