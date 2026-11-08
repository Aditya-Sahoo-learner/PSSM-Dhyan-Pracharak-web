import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/responsive_utils.dart';
import '../../models/app_user.dart';
import '../../routing/route_paths.dart';
import '../../services/auth_service.dart';
import '../../services/connectivity_service.dart';
import 'offline_indicator.dart';
import 'role_badge.dart';

/// ==============================================================================
/// PSSM ODISHA DHYAN PRACHARAK - MAIN APP SCAFFOLD & NAVIGATION FRAME
/// ==============================================================================
///
/// What this file does:
/// Serves as the outer framework for almost every screen in the app. It displays:
/// 1. Top App Bar (Header with PSSM branding, title, and network status).
/// 2. Offline Banner (Shows automatically if connection is lost).
/// 3. Bottom Navigation Bar (On mobile phones, gives quick access to the 5 main sections).
/// 4. Side Navigation Drawer (Menu sliding from left with user profile, Admin, and Sign Out).
///
/// Why it is needed:
/// Provides a consistent, mobile-friendly navigation system so coordinators can
/// switch between Kendras, Prachar reports, and events with one thumb.
///
/// Who can edit this:
/// - Safe to customize menu labels, header subtitles, and icons.
/// - Clearly marked `CUSTOMIZE HERE` sections below.
/// - Do NOT change route path calls (like `context.go(...)`) without checking `route_paths.dart`.
/// ==============================================================================

class AppScaffold extends ConsumerWidget {
  /// The main screen content to show inside this frame:
  final Widget child;

  /// Header title shown at top:
  final String title;

  /// Optional extra buttons on top-right:
  final List<Widget>? actions;

  /// Optional round button on bottom-right:
  final Widget? floatingActionButton;

  /// Optional leading widget in the top app bar
  final Widget? leading;

  /// Whether to show a consistent back button (defaults to true on all screens except dashboard)
  final bool? showBackButton;

  /// Optional callback invoked when the back button is pressed
  final VoidCallback? onBack;

  const AppScaffold({
    super.key,
    required this.child,
    this.title = AppConstants.appShortName,
    this.actions,
    this.floatingActionButton,
    this.leading,
    this.showBackButton,
    this.onBack,
  });

  bool _isDashboardLocation(BuildContext context) {
    try {
      if (GoRouter.maybeOf(context) == null) return false;
      final path = GoRouterState.of(context).uri.path;
      return path == RoutePaths.dashboard || path.isEmpty || path == '/';
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // DEVELOPER AREA - Change carefully!
  // ---------------------------------------------------------------------------
  // Purpose: Determines which bottom navigation icon should light up as active
  // based on the current web URL / screen location.
  int _calculateSelectedIndex(BuildContext context) {
    try {
      if (GoRouter.maybeOf(context) == null) return 0;
      final location = GoRouterState.of(context).uri.toString();
      if (location.startsWith(RoutePaths.centers)) return 1;
      if (location.startsWith(RoutePaths.prachar)) return 2;
      if (location.startsWith(RoutePaths.events)) return 3;
      if (location.startsWith(RoutePaths.people)) return 4;
      return 0; // Default to Dashboard (index 0)
    } catch (_) {
      return 0;
    }
  }

  // Purpose: Navigates to the appropriate section when a bottom tab is tapped.
  void _onItemTapped(int index, BuildContext context) {
    switch (index) {
      case 0:
        context.go(RoutePaths.dashboard);
        break;
      case 1:
        context.go(RoutePaths.centers);
        break;
      case 2:
        context.go(RoutePaths.prachar);
        break;
      case 3:
        context.go(RoutePaths.events);
        break;
      case 4:
        context.go(RoutePaths.people);
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIndex = _calculateSelectedIndex(context);
    final isMobile = ResponsiveUtils.isMobile(context);
    final netState = ref.watch(networkStateProvider);
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;

    final shouldShowBack = showBackButton ?? !_isDashboardLocation(context);
    Widget? effectiveLeading = leading;
    if (effectiveLeading == null && shouldShowBack) {
      effectiveLeading = IconButton(
        key: const Key('app_scaffold_back_button'),
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Back (ଫେରନ୍ତୁ)',
        onPressed: () {
          if (onBack != null) {
            onBack!();
          } else if (context.canPop()) {
            context.pop();
          } else {
            context.go(RoutePaths.dashboard);
          }
        },
      );
    }

    return Scaffold(
      // -----------------------------------------------------------------------
      // [CUSTOMIZE HERE] Top App Bar (Header)
      // -----------------------------------------------------------------------
      appBar: AppBar(
        leading: effectiveLeading,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18.0,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            // Header subtitle with active district context:
            Text(
              currentUser?.assignedDistrict != null
                  ? 'District: ${currentUser!.assignedDistrict}'
                  : 'PSSM Odisha Dhyan Pracharak',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        actions: [
          // Network status simulation button (safe for testing)
          IconButton(
            tooltip: 'Simulate Network (${netState.name.toUpperCase()})',
            icon: Icon(
              netState == NetworkState.online
                  ? Icons.wifi_rounded
                  : Icons.wifi_off_rounded,
              color: netState == NetworkState.online
                  ? AppColors.meditationGreen
                  : AppColors.saffronPrimary,
            ),
            onPressed: () {
              ref.read(networkStateProvider.notifier).toggleOfflineSimulator();
            },
          ),
          if (actions != null) ...actions!,
          const SizedBox(width: 8),
        ],
      ),

      // Left slide-out navigation menu
      drawer: _buildAppDrawer(context, ref, currentUser),

      // Main content body with offline banner at the very top
      body: Column(
        children: [
          const OfflineIndicatorBanner(),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: ResponsiveUtils.contentMaxWidth(context),
                ),
                child: child,
              ),
            ),
          ),
        ],
      ),

      // -----------------------------------------------------------------------
      // [CUSTOMIZE HERE] Bottom Navigation Bar (Mobile Phones Only)
      // -----------------------------------------------------------------------
      // You can safely customize the text labels ("Home", "Kendras", etc.)
      // and choose different icons if needed.
      bottomNavigationBar: isMobile
          ? NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: (idx) => _onItemTapped(idx, context),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.temple_buddhist_outlined),
                  selectedIcon: Icon(Icons.temple_buddhist_rounded),
                  label: 'Kendras',
                ),
                NavigationDestination(
                  icon: Icon(Icons.campaign_outlined),
                  selectedIcon: Icon(Icons.campaign_rounded),
                  label: 'Prachar',
                ),
                NavigationDestination(
                  icon: Icon(Icons.event_outlined),
                  selectedIcon: Icon(Icons.event_rounded),
                  label: 'Events',
                ),
                NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups_rounded),
                  label: 'People',
                ),
              ],
            )
          : null,
      floatingActionButton: floatingActionButton,
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Left Side Navigation Drawer
  // ---------------------------------------------------------------------------
  Widget _buildAppDrawer(BuildContext context, WidgetRef ref, AppUser? currentUser) {
    final effectiveRole = currentUser?.role;
    final displayName = currentUser?.fullName ?? 'PSSM Coordinator';
    final subtitle = currentUser?.email ?? 'PSSM Odisha';

    return Drawer(
      backgroundColor: AppColors.surfaceLight,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Drawer Header with PSSM Logo and Coordinator Profile
          DrawerHeader(
            decoration: const BoxDecoration(
              color: AppColors.saffronContainer,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: AppColors.saffronPrimary,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(Icons.change_history, color: Colors.white, size: 28),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.onSaffronContainer,
                            ),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.onSaffronContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                RoleBadge(role: effectiveRole),
              ],
            ),
          ),

          // Menu Option: Dashboard
          ListTile(
            leading: const Icon(Icons.dashboard_outlined, color: AppColors.saffronPrimary),
            title: const Text('Dashboard'),
            onTap: () {
              Navigator.pop(context);
              context.go(RoutePaths.dashboard);
            },
          ),

          // Menu Option: Centers / Kendras
          ListTile(
            leading: const Icon(Icons.temple_buddhist_outlined, color: AppColors.saffronPrimary),
            title: const Text('Dhyana Kendras (Centers)'),
            onTap: () {
              Navigator.pop(context);
              context.go(RoutePaths.centers);
            },
          ),

          // Menu Option: Districts (Phase 2.1)
          ListTile(
            leading: const Icon(Icons.map_outlined, color: AppColors.saffronPrimary),
            title: const Text('Districts (ଜିଲ୍ଲା ସଂଯୋଜନା)'),
            subtitle: const Text('30 districts & coordination'),
            onTap: () {
              Navigator.pop(context);
              context.go(RoutePaths.districts);
            },
          ),

          // Menu Option: Prachar & Reports
          ListTile(
            leading: const Icon(Icons.campaign_outlined, color: AppColors.saffronPrimary),
            title: const Text('Prachar & Reports'),
            onTap: () {
              Navigator.pop(context);
              context.go(RoutePaths.prachar);
            },
          ),

          // Menu Option: Events & Workshops
          ListTile(
            leading: const Icon(Icons.event_outlined, color: AppColors.saffronPrimary),
            title: const Text('Events & Workshops'),
            onTap: () {
              Navigator.pop(context);
              context.go(RoutePaths.events);
            },
          ),

          // Menu Option: Masters & Volunteers
          ListTile(
            leading: const Icon(Icons.people_outline, color: AppColors.saffronPrimary),
            title: const Text('Masters & Volunteers'),
            onTap: () {
              Navigator.pop(context);
              context.go(RoutePaths.people);
            },
          ),

          // Menu Option: My Profile
          ListTile(
            leading: const Icon(Icons.person_outline, color: AppColors.saffronPrimary),
            title: const Text('My Profile (ପ୍ରୋଫାଇଲ୍)'),
            subtitle: const Text('Edit personal details & seva info'),
            onTap: () {
              Navigator.pop(context);
              context.go(RoutePaths.profile);
            },
          ),

          // Menu Option: My PSSM ID Card
          ListTile(
            leading: const Icon(Icons.badge_outlined, color: AppColors.saffronPrimary),
            title: const Text('My PSSM ID Card (ପରିଚୟ ପତ୍ର)'),
            subtitle: const Text('Digital member identity card'),
            onTap: () {
              Navigator.pop(context);
              context.go(RoutePaths.idCard);
            },
          ),

          // -------------------------------------------------------------------
          // Phase 8: Materials, Literature & Distribution Area
          // Controlled by feature flag AppConstants.materialsModuleEnabled
          // -------------------------------------------------------------------
          if (AppConstants.materialsModuleEnabled) ...[
            const Divider(),
            ListTile(
              leading: const Icon(Icons.library_books_outlined, color: AppColors.saffronPrimary),
              title: const Text('Materials Catalogue (ସାମଗ୍ରୀ)'),
              subtitle: const Text('Books, pamphlets, caps, banners'),
              onTap: () {
                Navigator.pop(context);
                context.go(RoutePaths.materials);
              },
            ),
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined, color: AppColors.saffronPrimary),
              title: const Text('Inventory & Stock Levels (ମହଜୁଦ)'),
              subtitle: const Text('State, district & kendra stock'),
              onTap: () {
                Navigator.pop(context);
                context.go(RoutePaths.materialStock);
              },
            ),
            ListTile(
              leading: const Icon(Icons.outbox_outlined, color: AppColors.saffronPrimary),
              title: const Text('Requisitions & Dispatches (ଅନୁରୋଧ)'),
              subtitle: const Text('Submit & track material requests'),
              onTap: () {
                Navigator.pop(context);
                context.go(RoutePaths.materialRequests);
              },
            ),
            ListTile(
              leading: const Icon(Icons.history_outlined, color: AppColors.saffronPrimary),
              title: const Text('Movement History (ଚଳନ ବିବରଣୀ)'),
              subtitle: const Text('Dispatches, receipts & adjustments'),
              onTap: () {
                Navigator.pop(context);
                context.go(RoutePaths.materialTransactions);
              },
            ),
          ],

          // -------------------------------------------------------------------
          // Core-Team & Administrative Operations Area
          // STRICT RULE: Only visible to State Admins or permitted Reviewers
          // -------------------------------------------------------------------
          if (currentUser != null && (currentUser.isStateAdmin || currentUser.canReviewApplications)) ...[
            const Divider(),
            if (currentUser.isStateAdmin) ...[
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.alertError),
                title: const Text('State Admin Queue'),
                subtitle: const Text('Approvals, roles & analytics'),
                onTap: () {
                  Navigator.pop(context);
                  context.go(RoutePaths.admin);
                },
              ),
              ListTile(
                leading: const Icon(Icons.manage_accounts_outlined, color: AppColors.saffronDark),
                title: const Text('Manage Users & Roles'),
                subtitle: const Text('Roles, districts & onboarding'),
                onTap: () {
                  Navigator.pop(context);
                  context.go(RoutePaths.adminUsers);
                },
              ),
              ListTile(
                leading: const Icon(Icons.verified_user_outlined, color: AppColors.saffronPrimary),
                title: const Text('District Lead Management'),
                subtitle: const Text('Approve, assign & verify District Leads'),
                onTap: () {
                  Navigator.pop(context);
                  context.go(RoutePaths.adminDistrictLeads);
                },
              ),
            ],
            ListTile(
              leading: const Icon(Icons.inbox_outlined, color: AppColors.saffronPrimary),
              title: const Text('Public Applications (ଅନୁରୋଧ)'),
              subtitle: const Text('Review public interest enquiries'),
              onTap: () {
                Navigator.pop(context);
                context.go(RoutePaths.adminApplications);
              },
            ),
          ],

          const Divider(),

          // Sign Out Action
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: AppColors.alertError),
            title: const Text('Sign Out'),
            subtitle: const Text('Clear session and return to login'),
            onTap: () async {
              Navigator.pop(context);
              await ref.read(authServiceProvider).signOut();
              if (context.mounted) {
                context.go(RoutePaths.login);
              }
            },
          ),

          const Divider(),

          // Footer version notice
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Text(
              'Phase 8: Materials & Distribution Management\n${AppConstants.appVersion}',
              style: TextStyle(fontSize: 11, color: AppColors.textTertiary),
            ),
          ),
        ],
      ),
    );
  }
}
