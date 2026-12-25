import 'package:flutter/material.dart';

import '../../app/app_dependencies.dart';
import '../../app/settings_controller.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/utils/byte_format.dart';
import '../core/widgets/app_widgets.dart';
import '../core/widgets/resibobai_wordmark.dart';
import 'manage_categories_screen.dart';
import 'manage_tags_screen.dart';

/// Settings: grouped surface sections for Appearance (persisted theme),
/// Archive (real storage usage and count), Privacy and intelligence (local
/// OCR, privacy explanations) and About (name, version, licenses).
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

  Future<void> _setSearchHistoryEnabled(bool enabled) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await _settings.setSearchHistoryEnabled(enabled);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text(AppStrings.genericError)),
      );
    }
  }

  void _openManageCategories() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ManageCategoriesScreen(
          dependencies: widget.dependencies,
        ),
      ),
    );
  }

  void _openManageTags() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ManageTagsScreen(dependencies: widget.dependencies),
      ),
    );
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
    final AppBrandColors brand = AppBrandColors.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.settings)),
      body: SafeArea(
        child: AppPagePadding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontal(
              MediaQuery.sizeOf(context).width,
            ),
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
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        child: Column(
                          children: <Widget>[
                            _ThemeOption(
                              label: AppStrings.themeLight,
                              icon: Icons.light_mode_outlined,
                              selected:
                                  _settings.themeMode == ThemeMode.light,
                              onTap: () => _setTheme(ThemeMode.light),
                            ),
                            Divider(color: brand.divider, height: 1),
                            _ThemeOption(
                              label: AppStrings.themeDark,
                              icon: Icons.dark_mode_outlined,
                              selected:
                                  _settings.themeMode == ThemeMode.dark,
                              onTap: () => _setTheme(ThemeMode.dark),
                            ),
                            Divider(color: brand.divider, height: 1),
                            _ThemeOption(
                              label: AppStrings.themeSystem,
                              icon: Icons.brightness_auto_outlined,
                              selected:
                                  _settings.themeMode == ThemeMode.system,
                              onTap: () => _setTheme(ThemeMode.system),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeading(title: AppStrings.archiveSection),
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
                          const SizedBox(height: AppSpacing.md),
                          _InfoRow(
                            label: AppStrings.savedScreenshots,
                            value: _savedCount == null ? '…' : '$_savedCount',
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeading(title: AppStrings.allCategoriesTitle),
                    const SizedBox(height: AppSpacing.md),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        minTileHeight: AppSizes.minTouchTarget + 8,
                        leading: Icon(
                          Icons.folder_outlined,
                          color: scheme.onSurface,
                        ),
                        title: const Text(AppStrings.manageCategories),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openManageCategories,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        minTileHeight: AppSizes.minTouchTarget + 8,
                        leading: Icon(
                          Icons.sell_outlined,
                          color: scheme.onSurface,
                        ),
                        title: const Text(AppStrings.manageTags),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openManageTags,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeading(title: AppStrings.searchSection),
                    const SizedBox(height: AppSpacing.md),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: SwitchListTile(
                        minTileHeight: AppSizes.minTouchTarget + 8,
                        secondary: Icon(
                          Icons.history_rounded,
                          color: scheme.onSurface,
                        ),
                        title: const Text(AppStrings.searchHistory),
                        subtitle: const Text(AppStrings.searchHistorySubtitle),
                        value: _settings.searchHistoryEnabled,
                        onChanged: _setSearchHistoryEnabled,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeading(
                      title: AppStrings.storagePrivacy,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const _InfoCard(
                      children: <Widget>[
                        _PrivacyLine(
                          icon: Icons.lock_outline,
                          text: AppStrings.privacySummary,
                        ),
                        SizedBox(height: AppSpacing.md),
                        _PrivacyLine(
                          icon: Icons.photo_library_outlined,
                          text: AppStrings.privacyPermissions,
                        ),
                        SizedBox(height: AppSpacing.md),
                        _PrivacyLine(
                          icon: Icons.delete_outline,
                          text: AppStrings.privacyDeletion,
                        ),
                        SizedBox(height: AppSpacing.md),
                        _PrivacyLine(
                          icon: Icons.smartphone_outlined,
                          text: AppStrings.privacyUninstall,
                        ),
                        SizedBox(height: AppSpacing.md),
                        _PrivacyLine(
                          icon: Icons.backup_outlined,
                          text: AppStrings.privacyBackup,
                        ),
                        SizedBox(height: AppSpacing.md),
                        _PrivacyLine(
                          icon: Icons.cloud_off_outlined,
                          text: AppStrings.privacyNetwork,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.cardPadding),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: brand.intelligenceContainer,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.document_scanner_outlined,
                                size: 20,
                                color: brand.onIntelligenceContainer,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    AppStrings.ocrInformation,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  const _BodyText(AppStrings.ocrInfo),
                                  const SizedBox(height: AppSpacing.sm),
                                  Row(
                                    children: <Widget>[
                                      Icon(
                                        Icons.offline_bolt_outlined,
                                        size: 16,
                                        color: brand.textSecondary,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Expanded(
                                        child: Text(
                                          AppStrings.offlineNote,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: brand.textSecondary,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    const AppSectionHeading(title: AppStrings.aboutApp),
                    const SizedBox(height: AppSpacing.md),
                    const _InfoCard(
                      children: <Widget>[
                        Center(child: ResiboBaiWordmark(showTagline: true)),
                        SizedBox(height: AppSpacing.md),
                        _BodyText(AppStrings.aboutDescription),
                        SizedBox(height: AppSpacing.md),
                        Divider(height: 1),
                        SizedBox(height: AppSpacing.md),
                        _InfoRow(
                          label: AppStrings.appName,
                          value: AppStrings.appVersion,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        minTileHeight: AppSizes.minTouchTarget + 8,
                        leading: Icon(
                          Icons.article_outlined,
                          color: scheme.onSurface,
                        ),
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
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

class _PrivacyLine extends StatelessWidget {
  const _PrivacyLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: brand.textSecondary),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: _BodyText(text)),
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
      onTap: onTap,
      excludeSemantics: true,
      child: ListTile(
        minTileHeight: 56,
        selected: selected,
        selectedTileColor: scheme.primaryContainer,
        selectedColor: scheme.onPrimaryContainer,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.radiusSm),
        leading: Icon(icon),
        title: Text(label),
        trailing: selected
            ? Icon(Icons.check_circle, color: scheme.onPrimaryContainer)
            : Icon(Icons.circle_outlined, color: scheme.outline),
        onTap: onTap,
      ),
    );
  }
}
