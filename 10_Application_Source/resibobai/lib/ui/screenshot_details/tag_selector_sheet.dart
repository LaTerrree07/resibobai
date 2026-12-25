import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_dimens.dart';
import '../../core/utils/category_rules.dart';
import '../../core/utils/text_normalizer.dart';
import '../../data/models/tag.dart';
import '../../data/repositories/screenshot_repository.dart';
import '../settings/category_name_dialog.dart';

/// Details > Add tags sheet. Search existing tags, create a new tag and
/// attach or detach tags for one screenshot. Changes apply immediately.
class TagSelectorSheet extends StatefulWidget {
  const TagSelectorSheet({
    super.key,
    required this.screenshotId,
    required this.repository,
  });

  final int screenshotId;
  final ScreenshotRepository repository;

  @override
  State<TagSelectorSheet> createState() => _TagSelectorSheetState();
}

class _TagSelectorSheetState extends State<TagSelectorSheet> {
  List<Tag> _allTags = const <Tag>[];
  final Set<int> _attached = <int>{};
  String _query = '';
  bool _loading = true;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final List<Tag> tags = await widget.repository.tags();
      final List<Tag> attached = await widget.repository.tagsForScreenshot(
        widget.screenshotId,
      );
      if (!mounted) return;
      setState(() {
        _allTags = tags;
        _attached
          ..clear()
          ..addAll(attached.map((t) => t.id));
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = AppStrings.tagUpdateFailed;
      });
    }
  }

  Future<void> _toggle(Tag tag) async {
    if (_busy) return;
    final bool isAttached = _attached.contains(tag.id);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (isAttached) {
        await widget.repository.detachTag(widget.screenshotId, tag.id);
        _attached.remove(tag.id);
      } else {
        await widget.repository.attachTag(widget.screenshotId, tag.id);
        _attached.add(tag.id);
      }
      if (mounted) setState(() => _busy = false);
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = error.message == 'Tag limit reached'
            ? AppStrings.tagLimitReached
            : AppStrings.tagUpdateFailed;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = AppStrings.tagUpdateFailed;
      });
    }
  }

  Future<void> _createTag() async {
    if (_busy) return;
    Tag? created;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (_) => CategoryNameDialog(
        title: AppStrings.newTag,
        confirmLabel: AppStrings.create,
        labelText: AppStrings.tagNameLabel,
        validator: validateTagName,
        maxLength: tagNameMaxLength,
        onSave: (String name) async {
          created = await widget.repository.createTag(name);
        },
      ),
    );
    if (ok != true || created == null || !mounted) return;
    await _load();
    if (!mounted) return;
    if (_attached.contains(created!.id)) return;
    await _toggle(created!);
  }

  @override
  Widget build(BuildContext context) {
    final AppBrandColors brand = AppBrandColors.of(context);
    final String normalized = normalizeText(_query);
    final List<Tag> visible = _allTags
        .where(
          (Tag t) =>
              normalized.isEmpty || normalizeText(t.name).contains(normalized),
        )
        .toList(growable: false);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    AppStrings.addTags,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                Text(
                  AppStrings.tagsUsedCount(_attached.length, 20),
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: brand.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              enabled: !_busy,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: AppStrings.searchTagsHint,
              ),
              onChanged: (String value) => setState(() => _query = value),
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: SingleChildScrollView(
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(AppSpacing.xl),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (visible.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.lg,
                              ),
                              child: Text(
                                AppStrings.noTagsYet,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          for (final Tag tag in visible)
                            CheckboxListTile(
                              value: _attached.contains(tag.id),
                              onChanged: _busy ? null : (_) => _toggle(tag),
                              title: Text(tag.name),
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                            ),
                        ],
                      ),
              ),
            ),
            if (_message != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _message!,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: brand.error),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                TextButton.icon(
                  onPressed: _busy ? null : _createTag,
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text(AppStrings.newTag),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(AppStrings.close),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable wrapping chip for one tag in Details.
class TagChip extends StatelessWidget {
  const TagChip({super.key, required this.name, this.onDeleted});

  final String name;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    return InputChip(
      label: Text(name),
      onDeleted: onDeleted,
      deleteButtonTooltipMessage: 'Remove $name',
      visualDensity: VisualDensity.compact,
    );
  }
}
