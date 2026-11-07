// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - DIGITAL ID CARD SCREEN
// ==============================================================================
//
// What this file does:
// Renders the official "My PSSM ID Card" for authenticated, approved members:
// - Photo placeholder / avatar
// - Full Name
// - Unique Member ID (format: PSSM-OD-000001)
// - Role Badge & Odia role description
// - Assigned District and Center (Kendra)
// - Contact phone number and address (governed by role permissions)
// - Preferred language and seva focus
// - Active account verification status
// - App Name: PSSM Odisha Dhyan Pracharak
//
// Visibility Rules:
// 1. A user can always view their own ID card with all fields.
// 2. State Admins can view any user's ID card statewide in full.
// 3. District Coordinators can view ID cards only for members in their assigned district.
// 4. Masters / Volunteers can only view their own ID card; attempts to view
//    another person's card are blocked.
// 5. Unauthenticated or unapproved users cannot view any ID card.
// 6. No card sharing or public export is permitted at this stage.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/app_user.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/people_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/role_badge.dart';
import '../../../shared/widgets/secure_image_widget.dart';

class IdCardScreen extends ConsumerWidget {
  /// Optional target user to inspect (e.g. when viewed by State Admin or District Coordinator)
  final AppUser? targetUser;

  /// Optional target user ID (loaded from Supabase / demo state if targetUser is null)
  final String? targetUserId;

  const IdCardScreen({
    super.key,
    this.targetUser,
    this.targetUserId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUserAsync = ref.watch(currentUserProfileProvider);

    return AppScaffold(
      title: 'PSSM ID Card (ପରିଚୟ ପତ୍ର)',
      child: currentUserAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.saffronPrimary),
        ),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: AppColors.alertError),
                const SizedBox(height: 12),
                Text('Error loading profile: $err'),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => ref.invalidate(currentUserProfileProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (viewer) {
          // Rule 5: Unauthenticated or unapproved users cannot view any ID card
          if (viewer == null || !viewer.isApproved) {
            return _buildAccessDenied(
              context,
              title: 'Access Restricted (ଅନୁମତି ନାହିଁ)',
              message:
                  'You must be an approved PSSM Odisha member with an active profile to view identity cards.',
            );
          }

          // Resolve target user
          if (targetUser != null) {
            return _evaluateAndBuild(context, viewer, targetUser!);
          }

          if (targetUserId != null && targetUserId != viewer.id) {
            // Load target from people list
            final peopleAsync = ref.watch(
              peopleListProvider(const PeopleFilter()),
            );

            return peopleAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.saffronPrimary),
              ),
              error: (err, _) => Center(child: Text('Error loading member: $err')),
              data: (people) {
                final match = people.cast<AppUser?>().firstWhere(
                      (p) => p?.id == targetUserId,
                      orElse: () => null,
                    );
                if (match == null) {
                  return _buildAccessDenied(
                    context,
                    title: 'Member Not Found (ସଦସ୍ୟ ମିଳିଲା ନାହିଁ)',
                    message:
                        'The requested member profile could not be found or you do not have permission to view it.',
                  );
                }
                return _evaluateAndBuild(context, viewer, match);
              },
            );
          }

          // Default: View own ID card
          return _evaluateAndBuild(context, viewer, viewer);
        },
      ),
    );
  }

  Widget _evaluateAndBuild(BuildContext context, AppUser viewer, AppUser target) {
    final isSelf = viewer.id == target.id;
    final isStateAdmin = viewer.isStateAdmin;
    final isDistrictCoordinator = viewer.role == UserRole.districtCoordinator;

    // Visibility Evaluation:
    // 1. Self sees everything
    // 2. State Admin sees all cards
    // 3. District Coordinator can ONLY see cards in their assigned district
    // 4. Masters / Volunteers can ONLY see their own card
    if (!isSelf && !isStateAdmin) {
      if (isDistrictCoordinator) {
        if (viewer.assignedDistrict == null ||
            target.assignedDistrict != viewer.assignedDistrict) {
          return _buildAccessDenied(
            context,
            title: 'District Scoping Restricted',
            message:
                'District Coordinators can only view identity cards of members assigned to their district (${viewer.assignedDistrict ?? "Unassigned"}).',
          );
        }
      } else {
        // Volunteer / Master or unauthorized role attempting to view someone else's card
        return _buildAccessDenied(
          context,
          title: 'Private Member ID Card',
          message:
              'Masters and Volunteers can only view their own PSSM Odisha identity card.',
        );
      }
    }

    // Determine field visibility:
    // Phone & address are visible to self, State Admin, and District Coordinator (for their district members)
    final canViewContactDetails = isSelf || isStateAdmin || isDistrictCoordinator;

    return SingleChildScrollView(
      padding: AppDimensions.screenPadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              _buildDigitalCard(context, target, isSelf, canViewContactDetails),
              const SizedBox(height: 20),
              // Action buttons
              if (isSelf) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push(RoutePaths.profile),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit My Profile'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => context.go(RoutePaths.dashboard),
                        icon: const Icon(Icons.dashboard_outlined, size: 18),
                        label: const Text('Dashboard'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.saffronPrimary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back to Directory'),
                  ),
                ),
              ],
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDigitalCard(
    BuildContext context,
    AppUser target,
    bool isSelf,
    bool canViewContactDetails,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.saffronPrimary, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // -------------------------------------------------------------------
          // Card Header: Saffron Banner with App Name & Emblem
          // -------------------------------------------------------------------
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.saffronDark, AppColors.saffronPrimary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(Icons.change_history, color: AppColors.saffronPrimary, size: 26),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppConstants.appName,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.3,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'OFFICIAL IDENTITY CARD • ପରିଚୟ ପତ୍ର',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // -------------------------------------------------------------------
          // Card Body: Member Photo Placeholder & Main Identity
          // -------------------------------------------------------------------
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              children: [
                // Member Photo / Avatar via Reusable SecureImageWidget
                SecureImageWidget(
                  storagePath: target.photoPath,
                  fallbackInitials: target.fullName.isNotEmpty ? target.fullName[0].toUpperCase() : 'P',
                  canEdit: false,
                  isCircle: false,
                  width: 100,
                  height: 100,
                  borderRadius: BorderRadius.circular(14),
                  showActiveBadge: target.isActive,
                ),
                const SizedBox(height: 14),

                // Full Name
                Text(
                  target.fullName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),

                // Unique Member ID Highlight Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.saffronContainer,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.verified, size: 16, color: AppColors.saffronDark),
                      const SizedBox(width: 6),
                      Text(
                        target.memberId ?? 'ID: PENDING APPROVAL',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.onSaffronContainer,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Role Badge & Status Tag
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    RoleBadge(role: target.role),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: target.isActive
                            ? AppColors.alertSuccess.withValues(alpha: 0.12)
                            : AppColors.alertError.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: target.isActive ? AppColors.alertSuccess : AppColors.alertError,
                        ),
                      ),
                      child: Text(
                        target.isActive ? 'Active (ସକ୍ରିୟ)' : 'Inactive (ନିଷ୍କ୍ରିୟ)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: target.isActive ? AppColors.alertSuccess : AppColors.alertError,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // Field Details Table
                _buildCardDetailRow(
                  icon: Icons.location_city_outlined,
                  label: 'District (ଜିଲ୍ଲା)',
                  value: target.assignedDistrict ?? 'All 30 Districts (Statewide)',
                ),
                _buildCardDetailRow(
                  icon: Icons.temple_buddhist_outlined,
                  label: 'Center (କେନ୍ଦ୍ର)',
                  value: target.assignedCenterId ?? 'State Operations / Unassigned',
                ),

                if (canViewContactDetails) ...[
                  _buildCardDetailRow(
                    icon: Icons.phone_outlined,
                    label: 'Contact Phone (ଦୂରଭାଷ)',
                    value: (target.phoneNumber != null && target.phoneNumber!.isNotEmpty)
                        ? target.phoneNumber!
                        : 'Not provided',
                  ),
                  if (target.address != null && target.address!.isNotEmpty)
                    _buildCardDetailRow(
                      icon: Icons.home_outlined,
                      label: 'Address (ଠିକଣା)',
                      value: target.address!,
                    ),
                ],

                _buildCardDetailRow(
                  icon: Icons.language_outlined,
                  label: 'Language (ଭାଷା)',
                  value: _formatLanguage(target.preferredLanguage),
                ),

                if (target.bio != null && target.bio!.isNotEmpty)
                  _buildCardDetailRow(
                    icon: Icons.edit_note_outlined,
                    label: 'Seva Focus (ସେବା ରୁଚି)',
                    value: target.bio!,
                  ),
              ],
            ),
          ),

          // -------------------------------------------------------------------
          // Card Footer: Security Stamp & Issuing Authority
          // -------------------------------------------------------------------
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: AppColors.surfaceLight,
            child: Row(
              children: [
                const Icon(Icons.shield_outlined, size: 16, color: AppColors.saffronDark),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Issued by PSSM Odisha Trust • Non-transferable Digital ID',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  'ODISHA',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: AppColors.saffronPrimary.withValues(alpha: 0.6),
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.saffronPrimary),
          const SizedBox(width: 10),
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const Text(': ', style: TextStyle(color: AppColors.textSecondary)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatLanguage(String? lang) {
    switch (lang?.toLowerCase()) {
      case 'odia':
        return 'ଓଡ଼ିଆ (Odia)';
      case 'hindi':
        return 'हिन्दी (Hindi)';
      case 'english':
        return 'English';
      default:
        return 'ଓଡ଼ିଆ (Odia)';
    }
  }

  Widget _buildAccessDenied(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_person_outlined, size: 54, color: AppColors.alertError),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => context.go(RoutePaths.dashboard),
                    child: const Text('Return to Dashboard'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
