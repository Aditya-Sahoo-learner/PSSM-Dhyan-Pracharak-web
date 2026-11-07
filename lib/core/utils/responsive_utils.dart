import 'package:flutter/material.dart';

/// ==============================================================================
/// PSSM ODISHA COORDINATOR HUB - RESPONSIVE SCREEN UTILITIES
/// ==============================================================================
///
/// What this file does:
/// Automatically detects whether a coordinator is opening the app on an Android phone,
/// an iPad/tablet, or a desktop computer web browser.
///
/// Why it is needed:
/// On small phones, the app shows a convenient bottom navigation bar for one-handed
/// thumb use. On wider laptop screens, it expands cleanly with comfortable margins.
///
/// Who can edit this:
/// Safe to adjust breakpoint numbers if a specific tablet size needs custom layout.
/// ==============================================================================

abstract class ResponsiveUtils {
  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Screen Width Breakpoints (in pixels)
  // ---------------------------------------------------------------------------
  // Screens smaller than 600px are treated as mobile phones:
  static const double mobileBreakpoint = 600.0;
  // Screens between 600px and 900px are treated as tablets:
  static const double tabletBreakpoint = 900.0;

  /// Returns true if the app is currently running on a mobile phone:
  static bool isMobile(BuildContext context) {
    return MediaQuery.of(context).size.width < mobileBreakpoint;
  }

  /// Returns true if running on a tablet:
  static bool isTablet(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= mobileBreakpoint && width < tabletBreakpoint;
  }

  /// Returns true if running on a laptop or desktop monitor:
  static bool isDesktop(BuildContext context) {
    return MediaQuery.of(context).size.width >= tabletBreakpoint;
  }

  /// Sets maximum width for cards on wide desktop screens to prevent awkward wide stretching:
  static double contentMaxWidth(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width > 800) return 720.0;
    return width;
  }
}
