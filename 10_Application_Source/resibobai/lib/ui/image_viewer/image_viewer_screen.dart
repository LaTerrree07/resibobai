import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../core/widgets/app_widgets.dart';

/// Full-image viewer with pinch zoom and pan.
class ImageViewerScreen extends StatelessWidget {
  const ImageViewerScreen({
    super.key,
    required this.absolutePath,
    required this.title,
  });

  final String absolutePath;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Colors.white,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: Image.file(
              File(absolutePath),
              fit: BoxFit.contain,
              semanticLabel: 'Full image: $title',
              errorBuilder: (context, error, stackTrace) => AppEmptyState(
                icon: Icons.image_not_supported_outlined,
                title: AppStrings.imageUnavailable,
                action: AppSecondaryButton(
                  label: AppStrings.backToLibrary,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
