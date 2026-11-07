import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';

/// ==============================================================================
/// PSSM ODISHA COORDINATOR HUB - REUSABLE ACCESSIBLE BUTTON
/// ==============================================================================
///
/// What this file does:
/// A standardized button widget used across all forms, dialogs, and navigation cards.
///
/// Why it is needed:
/// - Guarantees a minimum height of 50 screen points so it is easy to tap on mobile.
/// - Automatically shows a neat circular loading spinner when an action is in progress.
/// - Supports both solid saffron primary buttons and outlined secondary buttons.
/// - Protects against text overflow on smaller phone screens using Flexible + ellipsis.
///
/// Who can edit this:
/// Safe to use across any screen. Do NOT decrease button height below 48.0.
/// ==============================================================================

class AppButton extends StatelessWidget {
  /// The text displayed on the button (e.g. "Save Kendra", "Submit Report"):
  final String label;

  /// The action performed when tapped:
  final VoidCallback? onPressed;

  /// When true, displays a loading spinner instead of text (prevents double submissions):
  final bool isLoading;

  /// If true, displays with a saffron border and white background instead of solid saffron:
  final bool isOutlined;

  /// Optional icon placed to the left of the label:
  final IconData? icon;

  /// Custom background color (defaults to saffronPrimary if not specified):
  final Color? backgroundColor;

  /// Custom text color (defaults to white or saffron):
  final Color? textColor;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.isOutlined = false,
    this.icon,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveBg = backgroundColor ?? AppColors.saffronPrimary;
    final effectiveText = textColor ?? (isOutlined ? effectiveBg : Colors.white);

    // Outlined button variation (white background with saffron border)
    if (isOutlined) {
      return SizedBox(
        height: AppDimensions.buttonHeight,
        child: OutlinedButton(
          onPressed: isLoading ? null : onPressed,
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: effectiveBg, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
            ),
          ),
          child: _buildChild(effectiveText),
        ),
      );
    }

    // Solid primary button variation (full saffron fill)
    return SizedBox(
      height: AppDimensions.buttonHeight,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: effectiveBg,
          foregroundColor: effectiveText,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
          ),
        ),
        child: _buildChild(effectiveText),
      ),
    );
  }

  /// Builds the interior content (spinner, icon + label, or plain label):
  Widget _buildChild(Color color) {
    if (isLoading) {
      return SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      );
    }

    if (icon != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.0,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      );
    }

    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 15.0,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    );
  }
}
