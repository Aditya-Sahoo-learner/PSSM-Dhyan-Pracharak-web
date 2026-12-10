import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/localization/app_localizations.dart';
import '../../models/user_role.dart';

/// ==============================================================================
/// PSSM ODISHA COORDINATOR HUB - ROLE BADGE WIDGET
/// ==============================================================================
///
/// What this file does:
/// A visual pill badge showing a person's role (e.g. "District Coordinator • ଜିଲ୍ଲା ସଂଯୋଜକ")
/// in distinct colors so coordinators can quickly identify member permissions.
///
/// Color meanings:
/// - State Admin: Red tint (High administrative authority)
/// - District Coordinator: Saffron tint (Regional leader)
/// - Center In-charge: Green tint (Meditation center caretaker)
/// - Volunteer / Master: Blue tint (Field pracharak)
///
/// Who can edit this:
/// Safe to customize badge colors or padding.
/// ==============================================================================

class RoleBadge extends ConsumerWidget {
  final UserRole? role;
  final bool showOdia;

  const RoleBadge({
    super.key,
    required this.role,
    this.showOdia = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    Color bg;
    Color fg;
    String label;

    // -------------------------------------------------------------------------
    // [CUSTOMIZE HERE] Badge Color Assignments per Role
    // -------------------------------------------------------------------------
    if (role == null) {
      bg = const Color(0xFFF5F5F5); // Soft neutral grey
      fg = const Color(0xFF616161); // Medium grey text
      label = showOdia ? 'Pending Approval • ଅନୁମୋଦନ ବାକି' : 'Pending Approval';
    } else {
      label = s.roleLabel(role!);
      switch (role!) {
        case UserRole.stateAdmin:
          bg = const Color(0xFFFFEBEE); // Soft red background
          fg = const Color(0xFFC62828); // Deep red text
          break;
        case UserRole.districtCoordinator:
          bg = AppColors.saffronContainer; // Soft saffron background
          fg = AppColors.saffronDark; // Deep saffron text
          break;
        case UserRole.centerInCharge:
          bg = const Color(0xFFE8F5E9); // Soft green background
          fg = const Color(0xFF2E7D32); // Deep forest green text
          break;
        case UserRole.volunteerMaster:
          bg = const Color(0xFFE3F2FD); // Soft sky-blue background
          fg = const Color(0xFF1565C0); // Deep blue text
          break;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppDimensions.radiusRound),
        border: Border.all(color: fg.withValues(alpha: 0.3), width: 1.0),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 12.0,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
