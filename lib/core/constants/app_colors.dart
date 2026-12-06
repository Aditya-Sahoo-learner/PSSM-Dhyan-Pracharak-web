import 'package:flutter/material.dart';

/// ==============================================================================
/// PSSM ODISHA DHYAN PRACHARAK - THEME COLORS & PALETTE
/// ==============================================================================
///
/// What this file does:
/// Defines all visual colors used throughout the app (buttons, cards, text, badges).
///
/// Why it is needed:
/// Keeps the app looking consistent, serene, and professional. Colors are written
/// in hex format: `0xFF` followed by the 6-character color code (e.g. `E65100` for Saffron).
///
/// Design philosophy:
/// - Peaceful white backgrounds: evoke meditation, spiritual purity, and calm.
/// - Saffron / warm orange accents: represent spiritual energy, pyramid wisdom, and service.
/// - High-contrast near-black text: ensures text is readable under bright Odisha sunlight.
///
/// Who can edit this:
/// Safe to tweak color hex codes. Do NOT rename the variable names without developer help.
/// ==============================================================================

abstract class AppColors {
  // ---------------------------------------------------------------------------
  // PSSM-Inspired Blue Palette (Authentication & Modern UI)
  // ---------------------------------------------------------------------------
  static const Color pssmBluePrimary = Color(0xFF1565C0); // Deep PSSM Royal Blue
  static const Color pssmBlueDark = Color(0xFF0D47A1); // High-contrast navy blue
  static const Color pssmBlueLight = Color(0xFF1E88E5); // Accent sky blue
  static const Color pssmBlueContainer = Color(0xFFE3F2FD); // Soft blue tint for selected role cards
  static const Color pssmBlueBorder = Color(0xFF90CAF9); // Subtle blue border
  static const Color pssmBlueSurface = Color(0xFFF5F9FF); // Clean light blue-tinted background

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Primary Saffron & Spiritual Accents
  // ---------------------------------------------------------------------------
  // To change the primary saffron shade, replace the 6 characters after 0xFF.
  // Example: 0xFFE65100 is deep saffron, 0xFFFF7A00 is bright orange.
  static const Color saffronPrimary = Color(0xFFE65100); // Main brand color for top buttons & active tabs
  static const Color saffronLight = Color(0xFFFF8F00); // Warm morning sunrise amber for highlights
  static const Color saffronDark = Color(0xFFBF360C); // Deep rust for high-contrast borders
  static const Color saffronContainer = Color(0xFFFFE0B2); // Soft saffron tint for card chips & tags
  static const Color onSaffronContainer = Color(0xFF4E1A00); // Dark brown text on soft saffron chips

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Meditation Background Surfaces (Serene & Peaceful)
  // ---------------------------------------------------------------------------
  // Clean whites and off-whites that prevent eye strain during daily use.
  static const Color backgroundLight = Color(0xFFFAF9F6); // Soft serene off-white for page background
  static const Color surfaceLight = Color(0xFFFFFFFF); // Pure white for cards, sheets, and dialogs
  static const Color surfaceVariant = Color(0xFFF3F1ED); // Light warm grey for informational banners

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] High-Contrast Typography (Accessibility & Outdoor Field Use)
  // ---------------------------------------------------------------------------
  // Very dark text ensures coordinators can read lists easily even outdoors.
  static const Color textPrimary = Color(0xFF1A1C1E); // Main titles and primary text (crisp near-black)
  static const Color textSecondary = Color(0xFF49454F); // Descriptions, subtitles, and labels (medium grey)
  static const Color textTertiary = Color(0xFF79747E); // Timestamps and small footnotes
  static const Color textOnPrimary = Color(0xFFFFFFFF); // Text on top of saffron buttons (pure white)

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Status & Harmony Accents
  // ---------------------------------------------------------------------------
  // Used for Kendra status (active/pending), approvals, and positive milestones.
  static const Color meditationGreen = Color(0xFF2E7D32); // Forest green for approved & active Kendras
  static const Color meditationGreenDark = Color(0xFF1B5E20); // Deep forest green for high contrast text
  static const Color meditationGreenContainer = Color(0xFFD4ECD5); // Light green background for success pills
  static const Color onMeditationGreen = Color(0xFF0F3813); // Deep green text

  static const Color pyramidGold = Color(0xFFF9A825); // Golden yellow for special events & full-moon camps
  static const Color alertError = Color(0xFFBA1A1A); // High-contrast red for errors, warnings, and rejections
  static const Color alertSuccess = Color(0xFF2E7D32); // Success green for confirmed actions & active status
  static const Color alertWarning = Color(0xFFF57C00); // Amber warning for restricted permissions & alerts
  static const Color errorContainer = Color(0xFFFFDAD6); // Light red container for warning cards
  static const Color onErrorContainer = Color(0xFF410002); // Deep red text

  // ---------------------------------------------------------------------------
  // Borders, Outlines & Subtle Dividers
  // ---------------------------------------------------------------------------
  static const Color outline = Color(0xFFCAC4D0); // Form field outline when not active
  static const Color outlineVariant = Color(0xFFE7E0EC); // Thin divider lines between list items

  // ---------------------------------------------------------------------------
  // Offline & Connectivity Banners
  // ---------------------------------------------------------------------------
  static const Color offlineBannerBg = Color(0xFF322F35); // Dark slate banner when internet is lost
  static const Color offlineBannerText = Color(0xFFF5EFF7); // White text inside offline banner
  static const Color weakConnectionAmber = Color(0xFFE65100); // Saffron bar when internet is weak
}
