import 'package:flutter/material.dart';

/// Window/panel size classes, following the Material 3 window size classes.
///
/// Every responsive decision in the console goes through [AppBreakpoints] so
/// layouts switch at the same widths everywhere instead of the per-file
/// magic numbers (520/620/640/760/900/960/1080/1100/1280) they replaced.
enum AppWidthClass { compact, medium, expanded, large }

class AppBreakpoints {
  const AppBreakpoints._();

  /// Phones in portrait, and any panel narrow enough to need a stacked layout.
  static const double compact = 600;

  /// Large phones in landscape and small tablets.
  static const double medium = 905;

  /// Tablets in landscape and desktop windows — wide enough for a nav rail.
  static const double expanded = 1240;

  /// Minimum *content* width for a master/detail two-pane layout (chat history
  /// + workspace, schedule list + detail). Deliberately not one of the window
  /// size classes: this is measured on the pane's own constraints, which are
  /// already reduced by the nav rail and page gutter.
  static const double splitView = 1080;

  static AppWidthClass classify(double width) {
    if (width < compact) return AppWidthClass.compact;
    if (width < medium) return AppWidthClass.medium;
    if (width < expanded) return AppWidthClass.expanded;
    return AppWidthClass.large;
  }

  /// Size class of the whole window. Use this for navigation chrome and touch
  /// targets; use [classify] on `LayoutBuilder` constraints for panel-local
  /// decisions so an embedded narrow panel still stacks on a wide screen.
  static AppWidthClass of(BuildContext context) =>
      classify(MediaQuery.sizeOf(context).width);

  static bool isCompactWindow(BuildContext context) =>
      of(context) == AppWidthClass.compact;

  /// True on phone-sized windows and coarse pointers, where controls need the
  /// full 48dp touch target and tooltips are not discoverable.
  static bool isTouchLayout(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.shortestSide < AppBreakpoints.medium;
  }
}

/// The 4dp spacing scale. Prefer these over ad-hoc `SizedBox(height: 11)`.
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;

  /// Padding between the app chrome and page content.
  static double gutter(AppWidthClass widthClass) => switch (widthClass) {
    AppWidthClass.compact => sm,
    AppWidthClass.medium => md,
    _ => lg,
  };

  /// Padding inside a card/panel.
  static double panel(AppWidthClass widthClass) =>
      widthClass == AppWidthClass.compact ? md : lg;
}

class AppRadius {
  const AppRadius._();

  static const double sm = 8;

  /// Buttons, inputs and other interactive controls.
  static const double control = 10;
  static const double md = 12;
  static const double lg = 16;
  static const double pill = 999;

  static final BorderRadius smAll = BorderRadius.circular(sm);
  static final BorderRadius mdAll = BorderRadius.circular(md);
  static final BorderRadius lgAll = BorderRadius.circular(lg);
  static final BorderRadius pillAll = BorderRadius.circular(pill);
}

class AppSizes {
  const AppSizes._();

  /// Minimum comfortable touch target (Android accessibility guidance).
  static const double touchTarget = 48;

  /// Compact target used where controls sit inside a dense toolbar.
  static const double denseTarget = 40;

  /// Height of the top app bar, per size class.
  static double appBar(AppWidthClass widthClass) =>
      widthClass == AppWidthClass.compact ? 56 : 72;
}
