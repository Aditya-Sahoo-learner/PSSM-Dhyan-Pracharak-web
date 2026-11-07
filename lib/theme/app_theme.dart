import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_dimensions.dart';
import '../core/constants/app_typography.dart';

/// ==============================================================================
/// PSSM ODISHA COORDINATOR HUB - MATERIAL 3 THEME DEFINITION
/// ==============================================================================
///
/// What this file does:
/// Combines our colors, fonts, button styles, and card shapes into a single
/// Material 3 theme configuration that styles the entire app.
///
/// Why it is needed:
/// Ensures every screen automatically looks like part of the same peaceful,
/// saffron-accented PSSM platform without manually styling each widget.
///
/// Who can edit this:
/// Safe to tweak elevation numbers or corner curves.
/// Do NOT disable `useMaterial3: true` as modern components rely on Material 3.
/// ==============================================================================

class AppTheme {
  static ThemeData get lightTheme {
    // -------------------------------------------------------------------------
    // [CUSTOMIZE HERE] Color Scheme Mapping
    // -------------------------------------------------------------------------
    // Connects our palette from AppColors into Material 3's standardized slots:
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.saffronPrimary, // Main brand saffron for primary actions
      onPrimary: AppColors.textOnPrimary, // Pure white text on saffron buttons
      primaryContainer: AppColors.saffronContainer, // Soft saffron tint for chips
      onPrimaryContainer: AppColors.onSaffronContainer, // Dark brown text on saffron chips
      secondary: AppColors.meditationGreen, // Green for verified Kendras and active states
      onSecondary: Colors.white,
      secondaryContainer: AppColors.meditationGreenContainer,
      onSecondaryContainer: AppColors.onMeditationGreen,
      tertiary: AppColors.pyramidGold, // Golden accent for retreat highlights
      onTertiary: Colors.black,
      error: AppColors.alertError, // Red for errors and rejections
      onError: Colors.white,
      errorContainer: AppColors.errorContainer,
      onErrorContainer: AppColors.onErrorContainer,
      surface: AppColors.surfaceLight, // Pure white for cards and modals
      onSurface: AppColors.textPrimary, // High-contrast dark text
      surfaceContainerHighest: AppColors.surfaceVariant, // Gentle grey container
      onSurfaceVariant: AppColors.textSecondary, // Medium grey secondary text
      outline: AppColors.outline, // Form input borders
      outlineVariant: AppColors.outlineVariant, // Light divider lines
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.backgroundLight, // Peaceful off-white

      // -----------------------------------------------------------------------
      // Typography: High-contrast legible text scale
      // -----------------------------------------------------------------------
      textTheme: const TextTheme(
        displayLarge: AppTypography.displayLarge,
        headlineMedium: AppTypography.headlineMedium,
        titleLarge: AppTypography.titleLarge,
        titleMedium: AppTypography.titleMedium,
        bodyLarge: AppTypography.bodyLarge,
        bodyMedium: AppTypography.bodyMedium,
        labelLarge: AppTypography.labelLarge,
        bodySmall: AppTypography.caption,
      ),

      // -----------------------------------------------------------------------
      // [CUSTOMIZE HERE] Top App Bar Style
      // -----------------------------------------------------------------------
      appBarTheme: const AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 1.5,
        backgroundColor: AppColors.surfaceLight, // Clean white header
        foregroundColor: AppColors.textPrimary, // High-contrast title text
        centerTitle: false, // Left-aligned title looks modern on mobile
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 18.0,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.15,
        ),
        iconTheme: IconThemeData(
          color: AppColors.textPrimary,
          size: 24.0,
        ),
      ),

      // -----------------------------------------------------------------------
      // [CUSTOMIZE HERE] Primary Elevated Button Style (Solid Saffron)
      // -----------------------------------------------------------------------
      // Guaranteed large touch target (height >= 50dp) for mobile thumbs:
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.saffronPrimary,
          foregroundColor: AppColors.textOnPrimary,
          minimumSize: const Size(double.infinity, AppDimensions.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
          ),
          textStyle: const TextStyle(
            fontSize: 16.0,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),

      // -----------------------------------------------------------------------
      // [CUSTOMIZE HERE] Outlined Button Style (Saffron Border)
      // -----------------------------------------------------------------------
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.saffronPrimary,
          minimumSize: const Size(double.infinity, AppDimensions.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          side: const BorderSide(color: AppColors.saffronPrimary, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
          ),
          textStyle: const TextStyle(
            fontSize: 16.0,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),

      // -----------------------------------------------------------------------
      // [CUSTOMIZE HERE] Mobile Bottom Navigation Bar
      // -----------------------------------------------------------------------
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surfaceLight,
        elevation: 3.0,
        indicatorColor: AppColors.saffronContainer, // Saffron pill behind active tab icon
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: AppColors.saffronPrimary, size: 24);
          }
          return const IconThemeData(color: AppColors.textSecondary, size: 24);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.saffronPrimary,
            );
          }
          return const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          );
        }),
      ),

      // -----------------------------------------------------------------------
      // [CUSTOMIZE HERE] Card Themes (Kendras, Reports, and Events)
      // -----------------------------------------------------------------------
      cardTheme: CardThemeData(
        color: AppColors.surfaceLight,
        elevation: 0.8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
          side: const BorderSide(color: AppColors.outlineVariant, width: 1.0),
        ),
        margin: const EdgeInsets.symmetric(vertical: 6.0),
      ),

      // -----------------------------------------------------------------------
      // [CUSTOMIZE HERE] Form Inputs & Text Fields
      // -----------------------------------------------------------------------
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceLight,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
          borderSide: const BorderSide(color: AppColors.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
          borderSide: const BorderSide(color: AppColors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
          borderSide: const BorderSide(color: AppColors.saffronPrimary, width: 2.0),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
          borderSide: const BorderSide(color: AppColors.alertError),
        ),
        labelStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 15.0,
        ),
      ),

      // Floating Action Button (Round saffron button on bottom-right):
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.saffronPrimary,
        foregroundColor: Colors.white,
        elevation: 2.5,
        shape: CircleBorder(),
      ),

      dividerTheme: const DividerThemeData(
        color: AppColors.outlineVariant,
        thickness: 1.0,
        space: 1.0,
      ),
    );
  }
}
