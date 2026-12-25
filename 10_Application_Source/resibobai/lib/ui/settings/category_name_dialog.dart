import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/utils/category_rules.dart';

/// Dialog for creating or renaming a custom category (or tag). Validates the
/// name locally and keeps the input open when saving fails.
class CategoryNameDialog extends StatefulWidget {
  const CategoryNameDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    required this.onSave,
    this.initialName,
    this.labelText = AppStrings.categoryNameLabel,
    this.validator = validateCategoryName,
    this.maxLength = categoryNameMaxLength,
    this.duplicateMessage = AppStrings.categoryNameDuplicate,
    this.saveFailedMessage = AppStrings.categorySaveFailed,
  });

  final String title;
  final String confirmLabel;
  final Future<void> Function(String name) onSave;
  final String? initialName;
  final String labelText;
  final String? Function(String input) validator;
  final int maxLength;
  final String duplicateMessage;
  final String saveFailedMessage;

  @override
  State<CategoryNameDialog> createState() => _CategoryNameDialogState();
}

class _CategoryNameDialogState extends State<CategoryNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName ?? '',
  );
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String trimmed = _controller.text.trim();
    final String? validation = widget.validator(trimmed);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(trimmed);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      final bool duplicate =
          error is StateError &&
          (error.message == 'Duplicate category name' ||
              error.message == 'Duplicate folder name' ||
              error.message == 'Duplicate tag name');
      setState(() {
        _busy = false;
        _error = duplicate ? widget.duplicateMessage : widget.saveFailedMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: TextField(
          controller: _controller,
          autofocus: true,
          enabled: !_busy,
          maxLength: widget.maxLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: widget.labelText,
            errorText: _error,
            errorMaxLines: 3,
          ),
          onSubmitted: (_) => _busy ? null : _save(),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
