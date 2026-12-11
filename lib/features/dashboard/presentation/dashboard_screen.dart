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
import '../../../core/constants/app_dimensions.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/district_lead_service.dart';
import '../../../services/feed_service.dart';
import '../../../services/prachar_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/role_badge.dart';
import '../../feed/presentation/widgets/feed_stream_section.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDemo = ref.watch(isDemoModeProvider);
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final user = userProfileAsync.valueOrNull;

    // Unauthenticated visitors see the Public Discovery Portal at `/`
    if (user == null && !isDemo) {
      return _buildPublicDiscoveryPortal(context, ref);
    }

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

    // Pending District Lead applications count for State Admin
    final pendingDistrictLeadsCount = isStateAdmin
        ? (ref.watch(pendingDistrictLeadAppsCountProvider).valueOrNull ?? 0)
        : 0;

    return AppScaffold(
      // [CUSTOMIZE HERE] Top Bar Screen Title
      title: 'PSSM Odisha Dhyan Pracharak',
      showBackButton: false,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(pracharStatsProvider);
          if (isStateAdmin) {
            ref.invalidate(pendingDistrictLeadAppsCountProvider);
          }
          await ref.read(feedControllerProvider.notifier).refresh();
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
            // First-Time Pending District Coordinator Access Banner & Status Card
            // -------------------------------------------------------------------
            if (user?.isPendingDistrictCoordinator == true) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade400, width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.hourglass_top_rounded, color: Colors.amber.shade900, size: 24),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Application Pending State Admin Approval',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.amber.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your District Coordinator application is awaiting State Admin approval. You can use basic PSSM features while your application is being reviewed. District management permissions will become available after approval.',
                      style: TextStyle(fontSize: 13, color: Colors.brown.shade900, height: 1.4),
                    ),
                  ],
                ),
              ),
              Card(
                color: AppColors.surfaceLight,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Application Details (ଆବେଦନ ବିବରଣୀ)',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 16, color: AppColors.textSecondary),
                          const SizedBox(width: 6),
                          Text('Requested District: $userDistrict', style: const TextStyle(fontSize: 13)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Row(
                        children: [
                          Icon(Icons.info_outline, size: 16, color: Colors.amber),
                          SizedBox(width: 6),
                          Text(
                            'Status: PENDING_APPROVAL',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.amber),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          icon: const Icon(Icons.history_edu, size: 16),
                          label: const Text('Track Application Status'),
                          onPressed: () => context.go(RoutePaths.districtLeadStatus),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // -------------------------------------------------------------------
            // State Admin "Pending District Leads" Alert Card
            // -------------------------------------------------------------------
            if (isStateAdmin && pendingDistrictLeadsCount > 0) ...[
              Card(
                color: const Color(0xFFFFF3E0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.saffronPrimary, width: 1.2),
                ),
                child: InkWell(
                  onTap: () => context.go(RoutePaths.adminDistrictLeads),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: const BoxDecoration(
                            color: AppColors.saffronContainer,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.verified_user_rounded, color: AppColors.saffronPrimary, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$pendingDistrictLeadsCount District Lead Application(s) Pending Review',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.saffronDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Tap to open the District Lead Console, assign districts, and activate leads.',
                                style: TextStyle(fontSize: 12, color: Colors.brown),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.saffronDark),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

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
            // Role-Specific Operations & Services Section
            // -------------------------------------------------------------------
            _buildRoleSpecificOperations(context, userRole, isStateAdmin, userDistrict, user),
            const SizedBox(height: 24),

            // -------------------------------------------------------------------
            // Community Feed Preview
            // -------------------------------------------------------------------
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  ref.watch(appStringsProvider).communityFeed,
                  style: const TextStyle(
                    fontSize: 16.0,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => context.go(RoutePaths.feed),
                  icon: const Icon(Icons.dynamic_feed_rounded, size: 16),
                  label: Text(ref.watch(appStringsProvider).viewFullFeed),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const FeedStreamSection(maxPreviewItems: 5),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildPublicDiscoveryPortal(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    return AppScaffold(
      title: s.appTitle,
      showBackButton: false,
      child: RefreshIndicator(
        onRefresh: () => ref.read(feedControllerProvider.notifier).refresh(),
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            Card(
              color: AppColors.saffronContainer,
              child: Padding(
                padding: AppDimensions.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.portalHeadline,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.onSaffronContainer,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.portalDescription,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.onSaffronContainer,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        AppButton(
                          label: s.browseKendras,
                          icon: Icons.temple_buddhist_rounded,
                          onPressed: () => context.go(RoutePaths.centers),
                        ),
                        AppButton(
                          label: s.upcomingEvents,
                          icon: Icons.event_rounded,
                          isOutlined: true,
                          onPressed: () => context.go(RoutePaths.events),
                        ),
                        AppButton(
                          label: s.navDistricts,
                          icon: Icons.map_rounded,
                          isOutlined: true,
                          onPressed: () => context.go(RoutePaths.districts),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              s.communityFeed,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            const FeedStreamSection(),
            const SizedBox(height: 16),
            Card(
              color: AppColors.surfaceLight,
              child: Padding(
                padding: AppDimensions.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Are you a Pyramid Master or Coordinator?',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Sign in or register to submit field Prachar reports, manage your Kendra, or coordinate district activities.',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: 'Coordinator Sign In',
                            icon: Icons.login_rounded,
                            onPressed: () => context.go(RoutePaths.login),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppButton(
                            label: 'Sign Up',
                            icon: Icons.person_add_alt_1_rounded,
                            isOutlined: true,
                            onPressed: () => context.go(RoutePaths.signup),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  /// Builds tailored operation buttons and service links depending on the user's role
  Widget _buildRoleSpecificOperations(
    BuildContext context,
    UserRole role,
    bool isStateAdmin,
    String district, [
    dynamic user,
  ]) {
    if (isStateAdmin) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'State Administrator Operations (ରାଜ୍ୟ ପ୍ରଶାସକ କାର୍ଯ୍ୟ)',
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
                  label: 'Districts Hub',
                  icon: Icons.map,
                  onPressed: () => context.go(RoutePaths.districts),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'District Leads',
                  icon: Icons.verified_user,
                  onPressed: () => context.go(RoutePaths.adminDistrictLeads),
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
                  label: 'Review Queue',
                  icon: Icons.rate_review,
                  isOutlined: true,
                  onPressed: () => context.go(RoutePaths.admin),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Log Prachar',
                  icon: Icons.add_chart,
                  isOutlined: true,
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
                  label: 'Manage Users',
                  icon: Icons.manage_accounts,
                  isOutlined: true,
                  onPressed: () => context.go(RoutePaths.adminUsers),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'Post Notice',
                  icon: Icons.campaign,
                  isOutlined: true,
                  onPressed: () => context.go(RoutePaths.addAnnouncement),
                ),
              ),
            ],
          ),
        ],
      );
    }

    // Pending District Coordinator: basic operational features without administrative controls
    if (role == UserRole.districtCoordinator && (user?.isPendingDistrictCoordinator == true)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Basic Features & Outreach (ମୌଳିକ ସେବା)',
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
                  label: 'Kendras Directory',
                  icon: Icons.temple_buddhist,
                  onPressed: () => context.go(RoutePaths.centers),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'Events Directory',
                  icon: Icons.event,
                  onPressed: () => context.go(RoutePaths.events),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Log Prachar',
                  icon: Icons.add_chart,
                  isOutlined: true,
                  onPressed: () => context.go(RoutePaths.addPrachar),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'My Profile',
                  icon: Icons.person_outline,
                  isOutlined: true,
                  onPressed: () => context.go(RoutePaths.profile),
                ),
              ),
            ],
          ),
        ],
      );
    }

    if (role == UserRole.districtCoordinator) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'District Lead Operations ($district)',
            style: const TextStyle(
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
                  label: 'My District',
                  icon: Icons.map,
                  onPressed: () => context.go(RoutePaths.districts),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'District Kendras',
                  icon: Icons.temple_buddhist,
                  onPressed: () => context.go(RoutePaths.centers),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Log Prachar',
                  icon: Icons.add_chart,
                  isOutlined: true,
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
                  label: 'Add Kendra',
                  icon: Icons.add_business,
                  isOutlined: true,
                  onPressed: () => context.go(RoutePaths.addCenter),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'Masters Directory',
                  icon: Icons.people,
                  isOutlined: true,
                  onPressed: () => context.go(RoutePaths.people),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'In-charges',
                  icon: Icons.manage_accounts,
                  isOutlined: true,
                  onPressed: () => context.go(RoutePaths.adminUsers),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'Post Notice',
                  icon: Icons.campaign,
                  isOutlined: true,
                  onPressed: () => context.go(RoutePaths.addAnnouncement),
                ),
              ),
            ],
          ),
        ],
      );
    }

    if (role == UserRole.centerIncharge) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Centre In-Charge Operations (କେନ୍ଦ୍ର ଦାୟିତ୍ୱ)',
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
                  label: 'Log Kendra Prachar',
                  icon: Icons.add_chart,
                  onPressed: () => context.go(RoutePaths.addPrachar),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'Plan Kendra Event',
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
                  label: 'My PSSM ID Card',
                  icon: Icons.badge,
                  isOutlined: true,
                  onPressed: () => context.go(RoutePaths.idCard),
                ),
              ),
            ],
          ),
        ],
      );
    }

    // Default: Master / Volunteer
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Master & Volunteer Operations (ଧ୍ୟାନ ପ୍ରଚାରକ ସେବା)',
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
                label: 'Log Prachar Report',
                icon: Icons.campaign,
                onPressed: () => context.go(RoutePaths.addPrachar),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                label: 'Browse Kendras',
                icon: Icons.temple_buddhist,
                isOutlined: true,
                onPressed: () => context.go(RoutePaths.centers),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Districts Hub',
                icon: Icons.map,
                isOutlined: true,
                onPressed: () => context.go(RoutePaths.districts),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                label: 'Meditation Events',
                icon: Icons.calendar_month,
                isOutlined: true,
                onPressed: () => context.go(RoutePaths.events),
              ),
            ),
          ],
        ),
      ],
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
