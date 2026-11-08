// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MAIN DASHBOARD SCREEN
// ==============================================================================
//
// What this file does:
// The primary home screen shown after login. Displays:
// 1. Greeting banner with coordinator name, district, and role badge.
// 2. State Admin "Awaiting Review" callout card with live count of pending reports.
// 3. Dynamic monthly metrics powered by `pracharStatsProvider`:
//    - Reports submitted this month
//    - Approved field reports
//    - Total meditators reached
//    - First-time meditators taught anapanasati
// 4. Quick operation buttons for submitting prachar reports, scheduling events, and browsing kendras.
// 5. Phase 4 feature status summary.
//
// Why it is needed:
// Gives district leaders and state admins immediate visibility into meditation outreach
// across Odisha without manual tallying.
//
// What may safely be changed:
// - Headings, greetings, and labels marked with `[CUSTOMIZE HERE]`.
//
// What should NOT be changed without developer help:
// - Provider subscriptions, role checks, and routing paths.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/materials_service.dart';
import '../../../services/prachar_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/role_badge.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final user = userProfileAsync.valueOrNull;

    final userName = user?.fullName ?? 'Coordinator';
    final userDistrict = user?.assignedDistrict ?? 'All Odisha (State Level)';
    final userRole = user?.role ?? UserRole.districtCoordinator;
    final isStateAdmin = userRole == UserRole.stateAdmin;

    // Live dynamic metrics from prachar reports
    final statsAsync = ref.watch(pracharStatsProvider);
    final stats = statsAsync.valueOrNull ??
        const PracharDashboardStats(
          reportsThisMonth: 0,
          approvedReports: 0,
          totalParticipants: 0,
          firstTimeMeditators: 0,
          awaitingReviewCount: 0,
        );

    // Low-stock counter is strictly watched only when Phase 8 module is enabled
    final lowStockCount = AppConstants.materialsModuleEnabled
        ? (ref.watch(lowStockCountProvider).valueOrNull ?? 0)
        : 0;

    return AppScaffold(
      // [CUSTOMIZE HERE] Top Bar Screen Title
      title: 'PSSM Odisha Dhyan Pracharak',
      showBackButton: false,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(pracharStatsProvider);
          if (AppConstants.materialsModuleEnabled) {
            ref.invalidate(lowStockCountProvider);
          }
        },
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            // -------------------------------------------------------------------
            // [CUSTOMIZE HERE] District & Role Header Card
            // -------------------------------------------------------------------
            Card(
              color: AppColors.surfaceLight,
              child: Padding(
                padding: AppDimensions.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Namaste, $userName',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18.0,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'District: $userDistrict',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.0,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Meditation Lotus Icon
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.saffronContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.spa_rounded,
                            color: AppColors.saffronPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    RoleBadge(role: userRole),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // -------------------------------------------------------------------
            // State Admin "Awaiting Review" Alert Card
            // -------------------------------------------------------------------
            if (isStateAdmin && stats.awaitingReviewCount > 0) ...[
              Card(
                color: Colors.amber.shade50,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.amber.shade400, width: 1.2),
                ),
                child: InkWell(
                  onTap: () => context.go(RoutePaths.admin),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade200,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.rate_review, color: Colors.amber.shade900, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${stats.awaitingReviewCount} Reports Awaiting Approval (ଅନୁମୋଦନ)',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.amber.shade900,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tap to open the State Admin review queue and verify field activities.',
                                style: TextStyle(fontSize: 12, color: Colors.brown.shade800),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios, size: 14, color: Colors.amber.shade900),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // -------------------------------------------------------------------
            // State Admin "Low-Stock Alert" Card (Phase 8 - Feature Flag Protected)
            // -------------------------------------------------------------------
            if (AppConstants.materialsModuleEnabled && isStateAdmin && lowStockCount > 0) ...[
              Card(
                color: Colors.red.shade50,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.red.shade400, width: 1.2),
                ),
                child: InkWell(
                  onTap: () => context.go(RoutePaths.materialStock),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.red.shade200,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.inventory_2_outlined, color: Colors.red.shade900, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$lowStockCount Material(s) Below Minimum Stock Level (ନ୍ୟୁନତମ ମହଜୁଦ ସୀମା)',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red.shade900,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tap to inspect inventory levels and replenish literature, caps, or banners.',
                                style: TextStyle(fontSize: 12, color: Colors.brown.shade800),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios, size: 14, color: Colors.red.shade900),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // -------------------------------------------------------------------
            // [CUSTOMIZE HERE] Dynamic Monthly Metrics (Row 1)
            // -------------------------------------------------------------------
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    title: 'Reports This Month',
                    value: stats.reportsThisMonth.toString(),
                    subtitle: 'Field submissions',
                    icon: Icons.campaign_rounded,
                    color: AppColors.saffronPrimary,
                    onTap: () => context.go(RoutePaths.prachar),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricCard(
                    title: 'Approved Reports',
                    value: stats.approvedReports.toString(),
                    subtitle: 'Verified outreach',
                    icon: Icons.verified_rounded,
                    color: AppColors.meditationGreen,
                    onTap: () => context.go(RoutePaths.prachar),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // -------------------------------------------------------------------
            // [CUSTOMIZE HERE] Dynamic Monthly Metrics (Row 2)
            // -------------------------------------------------------------------
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    title: 'Total Meditators',
                    value: stats.totalParticipants.toString(),
                    subtitle: 'Participants reached',
                    icon: Icons.groups_rounded,
                    color: const Color(0xFF1565C0),
                    onTap: () => context.go(RoutePaths.prachar),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricCard(
                    title: 'First-Timers',
                    value: stats.firstTimeMeditators.toString(),
                    subtitle: 'New to meditation',
                    icon: Icons.self_improvement_rounded,
                    color: const Color(0xFF6A1B9A),
                    onTap: () => context.go(RoutePaths.prachar),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // -------------------------------------------------------------------
            // [CUSTOMIZE HERE] Quick Operations Section
            // -------------------------------------------------------------------
            const Text(
              'Quick Operations (ଦ୍ରୁତ କାର୍ଯ୍ୟ)',
              style: TextStyle(
                fontSize: 16.0,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Log Prachar',
                    icon: Icons.add_chart,
                    onPressed: () => context.go(RoutePaths.addPrachar),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: 'Plan Event',
                    icon: Icons.event_available,
                    isOutlined: true,
                    onPressed: () => context.go(RoutePaths.addEvent),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Kendras Directory',
                    icon: Icons.temple_buddhist,
                    isOutlined: true,
                    onPressed: () => context.go(RoutePaths.centers),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: 'Calendar',
                    icon: Icons.calendar_month,
                    isOutlined: true,
                    onPressed: () => context.go(RoutePaths.events),
                  ),
                ),
              ],
            ),
            if (AppConstants.materialsModuleEnabled) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Materials Catalogue',
                      icon: Icons.library_books,
                      isOutlined: true,
                      onPressed: () => context.go(RoutePaths.materials),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppButton(
                      label: 'Inventory Stock',
                      icon: Icons.inventory_2,
                      isOutlined: true,
                      onPressed: () => context.go(RoutePaths.materialStock),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 20),

            // Informational card summarizing Phase 8 Features (Controlled by flag)
            if (AppConstants.materialsModuleEnabled) ...[
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.check_circle_rounded, color: AppColors.meditationGreen, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Phase 8: Materials & Distribution Active',
                          style: TextStyle(
                            fontSize: 14.0,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 6),
                    Text(
                      '• Meditation books, pamphlets, caps, posters, and banners catalogue.\n'
                      '• Multi-tier inventory tracking across State HQ, District, and Kendras.\n'
                      '• Non-negative stock enforced atomically via PostgreSQL RPCs.\n'
                      '• Requisitions approval queue and dispatch/receipt confirmation workflow.\n'
                      '• Low-stock alert cards and permanent movement audit logging.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.45),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ],
        ),
      ),
    );
  }

  /// Helper that formats a summary metric card:
  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 0.8,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: color, size: 24),
                  const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppColors.textTertiary),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style: TextStyle(
                  fontSize: 22.0,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.0,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
