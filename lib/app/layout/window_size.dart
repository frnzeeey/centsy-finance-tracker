import 'package:material_ui/material_ui.dart';

/// Layout classes by window width (docs/DESIGN_SYSTEM.md §6).
///
/// Layout follows width, not platform: a narrow Windows window gets the
/// phone layout and an Android tablet the desktop one.
enum WindowSizeClass {
  /// < 600: bottom navigation (phones).
  compact,

  /// 600–1023: navigation rail.
  medium,

  /// 1024–1439: extended sidebar.
  expanded,

  /// ≥ 1440: sidebar; dashboards may add a third column.
  large;

  static const mediumMin = 600.0;
  static const expandedMin = 1024.0;
  static const largeMin = 1440.0;

  static WindowSizeClass fromWidth(double width) {
    if (width < mediumMin) return compact;
    if (width < expandedMin) return medium;
    if (width < largeMin) return expanded;
    return large;
  }

  static WindowSizeClass of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  bool get isCompact => this == compact;
  bool get hasSidebar => this == expanded || this == large;
}
