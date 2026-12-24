import 'package:flutter/material.dart';

import '../../app/settings_controller.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../core/widgets/app_widgets.dart';

/// Settings screen. Theme choice is persisted through [SettingsController].
/// Storage/privacy/about sections are added in M10.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final SettingsController settings;

  Future<void> _setTheme(BuildContext context, ThemeMode mode) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await settings.setThemeMode(mode);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.genericError)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.settings)),
      body: SafeArea(
        child: AppPagePadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenPaddingMin,
            vertical: AppSpacing.lg,
          ),
          child: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: settings,
              builder: (context, _) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppSectionHeading(title: AppStrings.theme),
                    const SizedBox(height: AppSpacing.md),
                    _ThemeOption(
                      label: AppStrings.themeLight,
                      icon: Icons.light_mode_outlined,
                      selected: settings.themeMode == ThemeMode.light,
                      onTap: () => _setTheme(context, ThemeMode.light),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _ThemeOption(
                      label: AppStrings.themeDark,
                      icon: Icons.dark_mode_outlined,
                      selected: settings.themeMode == ThemeMode.dark,
                      onTap: () => _setTheme(context, ThemeMode.dark),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _ThemeOption(
                      label: AppStrings.themeSystem,
                      icon: Icons.brightness_auto_outlined,
                      selected: settings.themeMode == ThemeMode.system,
                      onTap: () => _setTheme(context, ThemeMode.system),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      label: '$label theme',
      child: Card(
        color: selected ? scheme.primaryContainer : null,
        child: ListTile(
          minTileHeight: AppSizes.minTouchTarget + 8,
          leading: Icon(
            icon,
            color: selected ? scheme.onPrimaryContainer : null,
          ),
          title: Text(
            label,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: selected ? scheme.onPrimaryContainer : null,
            ),
          ),
          trailing: selected
              ? Icon(Icons.check_circle, color: scheme.onPrimaryContainer)
              : Icon(Icons.circle_outlined, color: scheme.outline),
          onTap: onTap,
        ),
      ),
    );
  }
}
