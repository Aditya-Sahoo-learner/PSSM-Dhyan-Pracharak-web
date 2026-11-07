import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';

/// ==============================================================================
/// PSSM ODISHA COORDINATOR HUB - EMPTY STATE & INFO CARD WIDGET
/// ==============================================================================
///
/// What this file does:
/// Displays a polite, friendly explanatory box when a list is currently empty
/// (for example: "No prachar reports recorded yet" or "Select a district").
///
/// Why it is needed:
/// Blank white screens confuse users. This card explains why the area is empty
/// and tells the coordinator what action they can take next.
///
/// Who can edit this:
/// Safe to use on any screen.
/// ==============================================================================

class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0.5,
      color: AppColors.surfaceLight,
      margin: const EdgeInsets.symmetric(vertical: 12.0),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Centered circular icon with saffron tint
            Container(
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: AppColors.saffronContainer.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 40.0, color: AppColors.saffronPrimary),
            ),
            const SizedBox(height: 16.0),
            // Title text
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18.0,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8.0),
            // Explanatory message
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14.0,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            // Optional action button below the explanation
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20.0),
              SizedBox(
                height: AppDimensions.buttonHeight,
                child: FilledButton.tonal(
                  onPressed: onAction,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.saffronContainer,
                    foregroundColor: AppColors.saffronDark,
                  ),
                  child: Text(
                    actionLabel!,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
