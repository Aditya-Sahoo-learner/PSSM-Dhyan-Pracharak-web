import 'package:flutter/material.dart';

/// ==============================================================================
/// PSSM ODISHA COORDINATOR HUB - APP DIMENSIONS & TOUCH TARGETS
/// ==============================================================================
///
/// What this file does:
/// Defines button heights, touch target minimum sizes, spacings, and rounded corner
/// curves used across the mobile app.
///
/// Why it is needed:
/// Many PSSM coordinators and senior meditation masters use mid-range or small Android
/// phones. Keeping buttons at least 48 pixels tall ensures thumbs can tap them easily
/// without accidental mis-clicks.
///
/// Who can edit this:
/// Safe to tweak margin sizes slightly (e.g. changing 16.0 to 18.0).
/// Do NOT make `minTouchTarget` smaller than 48.0 to maintain mobile accessibility.
/// ==============================================================================

abstract class AppDimensions {
  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Mobile Minimum Touch Target Size
  // ---------------------------------------------------------------------------
  // Standard accessibility recommendation: minimum 48x48 screen points.
  static const double minTouchTarget = 48.0;

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Spacing & Margins (in screen points)
  // ---------------------------------------------------------------------------
  static const double xs = 4.0; // Extra small spacing between closely linked text
  static const double s = 8.0; // Small space between icons and labels
  static const double m = 12.0; // Medium spacing between card elements
  static const double l = 16.0; // Standard screen padding from edges
  static const double xl = 20.0; // Large spacing between major sections
  static const double xxl = 24.0; // Extra large spacing between card groups
  static const double xxxl = 32.0; // Generous breathing room for headings

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Corner Rounding (Curves on cards and buttons)
  // ---------------------------------------------------------------------------
  static const double radiusSmall = 8.0; // Gentle rounding for small chips
  static const double radiusMedium = 12.0; // Default rounding for Kendra cards
  static const double radiusLarge = 16.0; // Rounding for modal sheets
  static const double radiusRound = 28.0; // Pill-shaped badges and status tags

  // ---------------------------------------------------------------------------
  // Common Screen & Card Padding Presets
  // ---------------------------------------------------------------------------
  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: 16.0,
    vertical: 12.0,
  );

  static const EdgeInsets cardPadding = EdgeInsets.all(16.0);

  // ---------------------------------------------------------------------------
  // Standard Button & Icon Sizes
  // ---------------------------------------------------------------------------
  static const double buttonHeight = 50.0; // Large, easy-to-tap button height
  static const double iconSizeMedium = 24.0; // Standard navigation icon size
  static const double iconSizeLarge = 32.0; // Large action icon size
}
