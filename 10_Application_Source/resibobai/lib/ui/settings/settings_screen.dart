import 'package:flutter/material.dart';

import '../../app/app_dependencies.dart';
import '../../app/settings_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/utils/byte_format.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/resibobai_wordmark.dart';

/// Settings: persisted theme choice, theme-aware local storage usage, privacy
/// information, OCR information, About and bundled licenses.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int? _archiveBytes;
  int? _savedCount;
  bool _storageError = false;

  SettingsController get _settings => widget.dependencies.settings;

  @override
  void initState() {
    super.initState();
    widget.dependencies.screenshots.addListener(_loadStorage);
    _loadStorage();
  }

  @override
  void dispose() {
    widget.dependencies.screenshots.removeListener(_loadStorage);
    super.dispose();
  }

  Future<void> _loadStorage() async {
    try {
      final int bytes = await widget.dependencies.screenshots.archiveBytesSum();
      final int count = await widget.dependencies.screenshots.countReady();
      if (!mounted) return;
      setState(() {
        _archiveBytes = bytes;
        _savedCount = count;
        _storageError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _storageError = true;
      });
    }
  }

  Future<void> _setTheme(ThemeMode mode) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await _settings.setThemeMode(mode);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.genericError)),
      );
    }
  }

  void _openLicenses() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LicensePage(
          applicationName: AppStrings.appName,
          applicationVersion: AppStrings.appVersion,
          applicationLegalese: AppStrings.aboutDescription,
        ),
      ),
    );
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
              listenable: _settings,
              builder: (context, _) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppSectionHeading(title: AppStrings.theme),
                    const SizedBox(height: AppSpacing.md),
                    _ThemeOption(
                      label: AppStrings.themeLight,
                      icon: Icons.light_mode_outlined,
                      selected: _settings.themeMode == ThemeMode.light,
                      onTap: () => _setTheme(ThemeMode.light),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _ThemeOption(
                      label: AppStrings.themeDark,
                      icon: Icons.dark_mode_outlined,
                      selected: _settings.themeMode == ThemeMode.dark,
                      onTap: () => _setTheme(ThemeMode.dark),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _ThemeOption(
                      label: AppStrings.themeSystem,
                      icon: Icons.brightness_auto_outlined,
                      selected: _settings.themeMode == ThemeMode.system,
                      onTap: () => _setTheme(ThemeMode.system),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeading(
                      title: AppStrings.storagePrivacy,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _InfoCard(
                      children: <Widget>[
                        if (_storageError)
                          const _BodyText(AppStrings.storageUnavailable)
                        else ...<Widget>[
                          _InfoRow(
                            label: AppStrings.archiveStorageUsed,
                            value: _archiveBytes == null
                                ? '…'
                                : formatBytes(_archiveBytes!),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          _InfoRow(
                            label: AppStrings.savedScreenshots,
                            value: _savedCount == null ? '…' : '$_savedCount',
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const _InfoCard(
                      children: <Widget>[
                        _BodyText(AppStrings.privacySummary),
                        SizedBox(height: AppSpacing.sm),
                        _BodyText(AppStrings.privacyPermissions),
                        SizedBox(height: AppSpacing.sm),
                        _BodyText(AppStrings.privacyDeletion),
                        SizedBox(height: AppSpacing.sm),
                        _BodyText(AppStrings.privacyUninstall),
                        SizedBox(height: AppSpacing.sm),
                        _BodyText(AppStrings.privacyBackup),
                        SizedBox(height: AppSpacing.sm),
                        _BodyText(AppStrings.privacyNetwork),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeading(
                      title: AppStrings.ocrInformation,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const _InfoCard(
                      children: <Widget>[
                        _BodyText(AppStrings.ocrInfo),
                        SizedBox(height: AppSpacing.sm),
                        _BodyText(AppStrings.offlineNote),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeading(title: AppStrings.aboutApp),
                    const SizedBox(height: AppSpacing.md),
                    const _InfoCard(
                      children: <Widget>[
                        Center(child: ResiboBaiWordmark(showTagline: true)),
                        SizedBox(height: AppSpacing.md),
                        _BodyText(AppStrings.aboutDescription),
                        SizedBox(height: AppSpacing.sm),
                        _InfoRow(
                          label: AppStrings.appName,
                          value: AppStrings.appVersion,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Card(
                      child: ListTile(
                        minTileHeight: AppSizes.minTouchTarget + 8,
                        leading: const Icon(Icons.article_outlined),
                        title: const Text(AppStrings.licensesTitle),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openLicenses,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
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

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: brand.textSecondary),
        ),
        Text(value, style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}

class _BodyText extends StatelessWidget {
  const _BodyText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: Theme.of(context).textTheme.bodyMedium);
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
