import 'package:flutter/material.dart';
import 'app_colors.dart';

/// ==============================================================================
/// PSSM ODISHA COORDINATOR HUB - TYPOGRAPHY & FONT SIZES
/// ==============================================================================
///
/// What this file does:
/// Defines font sizes, weights (bold/normal), and line heights for all titles,
/// headings, body text, and button labels in the app.
///
/// Why it is needed:
/// Ensures text is consistently sized, easy on the eyes, and legible on mobile screens
/// under direct sunlight.
///
/// Who can edit this:
/// Safe to adjust font sizes (e.g. changing 16.0 to 17.0 for larger text).
/// Do NOT make body text smaller than 14.0 as it will become hard to read for field volunteers.
/// ==============================================================================

abstract class AppTypography {
  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Headings & Section Titles
  // ---------------------------------------------------------------------------
  // Largest title used on splash screen and main app banner:
  static const TextStyle displayLarge = TextStyle(
    fontSize: 28.0,
    fontWeight: FontWeight.bold,
    letterSpacing: -0.25,
    color: AppColors.textPrimary,
    height: 1.25,
  );

  // Screen header title (e.g. "Dhyana Kendras", "Prachar Reports"):
  static const TextStyle headlineMedium = TextStyle(
    fontSize: 22.0,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    color: AppColors.textPrimary,
    height: 1.3,
  );

  // Card header title:
  static const TextStyle titleLarge = TextStyle(
    fontSize: 18.0,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.15,
    color: AppColors.textPrimary,
    height: 1.35,
  );

  // Subsections inside cards:
  static const TextStyle titleMedium = TextStyle(
    fontSize: 16.0,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.15,
    color: AppColors.textPrimary,
    height: 1.35,
  );

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Body Text & Descriptions
  // ---------------------------------------------------------------------------
  // Main readable paragraph text (accessible 16sp):
  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16.0,
    fontWeight: FontWeight.normal,
    letterSpacing: 0.25,
    color: AppColors.textPrimary,
    height: 1.45,
  );

  // Secondary descriptions and card body text:
  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14.0,
    fontWeight: FontWeight.normal,
    letterSpacing: 0.25,
    color: AppColors.textSecondary,
    height: 1.4,
  );

  // Button text labels:
  static const TextStyle labelLarge = TextStyle(
    fontSize: 15.0,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
    height: 1.2,
  );

  // Small timestamps, footnote disclaimers:
  static const TextStyle caption = TextStyle(
    fontSize: 12.0,
    fontWeight: FontWeight.normal,
    letterSpacing: 0.4,
    color: AppColors.textTertiary,
    height: 1.3,
  );
}
