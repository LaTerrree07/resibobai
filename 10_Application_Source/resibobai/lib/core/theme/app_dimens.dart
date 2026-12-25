import 'package:flutter/material.dart';

/// Approved spacing, radius, size and motion tokens from
/// BRAND_GUIDELINES.md §4, UI_UX_SPECIFICATION.md §2 and the Signature UI v2
/// scale (4/8/12/16/20/24/32 rhythm).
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
  static const double screenPaddingNarrow = 16;
  static const double screenPaddingStandard = 20;
  static const double screenPaddingWide = 24;

  static const double cardPadding = 16;
  static const double cardGap = 12;

  /// Signature UI v2 horizontal screen padding: 20 dp on standard phones,
  /// 16 dp on narrow widths and 24 dp on wider layouts.
  static double pageHorizontal(double width) {
    if (width >= 600) return screenPaddingWide;
    if (width < 360) return screenPaddingNarrow;
    return screenPaddingStandard;
  }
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
  static const double primaryButtonMinHeight = 52;
  static const double buttonMaxHeight = 52;
  static const double searchFieldMinHeight = 56;
  static const double icon = 24;
  static const double borderWidth = 1;
  static const double brandTile = 32;
  static const double brandTileMin = 24;
  static const double maxContentWidth = 720;
  static const double thumbnailMin = 96;
  static const double gridExtent = 176;

  /// Consistent icon sizes for the Signature UI v3 scale.
  static const double iconSmall = 16;
  static const double iconCompact = 18;
  static const double iconAction = 20;
  static const double iconTrailing = 20;

  /// Shared tile/thumbnail sizes.
  static const double folderTile = 44;
  static const double listThumbnail = 72;
  static const double searchThumbnail = 64;
}

abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration standard = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 250);

  /// Returns [Duration.zero] when the platform asks for reduced motion. Use
  /// this for every decorative transition so reduced-motion users get instant
  /// state changes.
  static Duration resolve(BuildContext context, Duration duration) {
    return MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
  }
}

abstract final class AppLayout {
  /// Responsive archive grid columns. Two columns on typical phones, one
  /// column on narrow widths or enlarged text, and more columns when width
  /// permits.
  static int gridColumns({required double width, required double textScale}) {
    if (width >= 900) return 4;
    if (width >= 600) return 3;
    if (textScale >= 1.6 || width < 280) return 1;
    return 2;
  }
}
