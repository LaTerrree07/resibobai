import 'package:flutter/material.dart';

/// Approved spacing, radius, size and motion tokens from
/// BRAND_GUIDELINES.md §4 and UI_UX_SPECIFICATION.md §2.
abstract final class AppSpacing {
  /// 4 dp base grid.
  static const double grid = 4;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Screen horizontal padding range: 16–24 dp.
  static const double screenPaddingMin = 16;
  static const double screenPaddingMax = 24;
  static const double cardPadding = 16;
  static const double cardGap = 12;
}

abstract final class AppRadius {
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;

  static const radiusXs = BorderRadius.all(Radius.circular(xs));
  static const radiusSm = BorderRadius.all(Radius.circular(sm));
  static const radiusMd = BorderRadius.all(Radius.circular(md));
  static const radiusLg = BorderRadius.all(Radius.circular(lg));
}

abstract final class AppSizes {
  static const double minTouchTarget = 48;
  static const double buttonMinHeight = 48;
  static const double buttonMaxHeight = 52;
  static const double icon = 24;
  static const double borderWidth = 1;
  static const double brandTile = 32;
  static const double brandTileMin = 24;
  static const double maxContentWidth = 720;
  static const double thumbnailMin = 96;
  static const double gridExtent = 176;
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration standard = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 250);
}
