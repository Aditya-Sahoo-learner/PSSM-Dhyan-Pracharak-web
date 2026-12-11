import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/localization/app_localizations.dart';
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
  int _calculateSelectedIndex(BuildContext context, {bool isPublic = false}) {
    try {
      if (GoRouter.maybeOf(context) == null) return 0;
      final location = GoRouterState.of(context).uri.toString();
      if (isPublic) {
        if (location.startsWith(RoutePaths.centers)) return 1;
        if (location.startsWith(RoutePaths.events)) return 2;
        if (location.startsWith(RoutePaths.districts)) return 3;
        return 0;
      }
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
  void _onItemTapped(int index, BuildContext context, {bool isPublic = false}) {
    if (isPublic) {
      switch (index) {
        case 0:
          context.go(RoutePaths.dashboard);
          break;
        case 1:
          context.go(RoutePaths.centers);
          break;
        case 2:
          context.go(RoutePaths.events);
          break;
        case 3:
          context.go(RoutePaths.districts);
          break;
      }
      return;
    }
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
    final isDemo = ref.watch(isDemoModeProvider);
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final isPublicVisitor = currentUser == null && !isDemo;
    final selectedIndex = _calculateSelectedIndex(context, isPublic: isPublicVisitor);
    final isMobile = ResponsiveUtils.isMobile(context);
    final netState = ref.watch(networkStateProvider);
    final s = ref.watch(appStringsProvider);
    final currentLang = ref.watch(appLanguageProvider);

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
          // 3-Language Switcher (EN / ଓଡ଼ିଆ / हिन्दी)
          PopupMenuButton<AppLanguage>(
            tooltip: s.languageLabel,
            initialValue: currentLang,
            onSelected: (lang) => ref.read(appLanguageProvider.notifier).setLanguage(lang),
            itemBuilder: (context) => AppLanguage.values
                .map(
                  (lang) => PopupMenuItem<AppLanguage>(
                    value: lang,
                    child: Row(
                      children: [
                        if (lang == currentLang)
                          const Icon(Icons.check, size: 16, color: AppColors.saffronPrimary)
                        else
                          const SizedBox(width: 16),
                        const SizedBox(width: 8),
                        Text(lang.displayName),
                      ],
                    ),
                  ),
                )
                .toList(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.saffronContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.translate_rounded, size: 15, color: AppColors.saffronDark),
                    const SizedBox(width: 4),
                    Text(
                      currentLang.shortLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.saffronDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (isPublicVisitor)
            TextButton.icon(
              onPressed: () => context.go(RoutePaths.login),
              icon: const Icon(Icons.login_rounded, size: 18, color: AppColors.saffronPrimary),
              label: Text(
                s.signIn,
                style: const TextStyle(color: AppColors.saffronPrimary, fontWeight: FontWeight.w600),
              ),
            ),
          if (actions != null) ...actions!,
          const SizedBox(width: 8),
        ],
      ),

      // Left slide-out navigation menu
      drawer: _buildAppDrawer(context, ref, currentUser, isPublicVisitor: isPublicVisitor),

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
              onDestinationSelected: (idx) => _onItemTapped(idx, context, isPublic: isPublicVisitor),
              destinations: isPublicVisitor
                  ? [
                      NavigationDestination(
                        icon: const Icon(Icons.explore_outlined),
                        selectedIcon: const Icon(Icons.explore_rounded),
                        label: s.navDiscover,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.temple_buddhist_outlined),
                        selectedIcon: const Icon(Icons.temple_buddhist_rounded),
                        label: s.navKendras,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.event_outlined),
                        selectedIcon: const Icon(Icons.event_rounded),
                        label: s.navEvents,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.map_outlined),
                        selectedIcon: const Icon(Icons.map_rounded),
                        label: s.navDistricts,
                      ),
                    ]
                  : [
                      NavigationDestination(
                        icon: const Icon(Icons.dashboard_outlined),
                        selectedIcon: const Icon(Icons.dashboard_rounded),
                        label: s.navHome,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.temple_buddhist_outlined),
                        selectedIcon: const Icon(Icons.temple_buddhist_rounded),
                        label: s.navKendras,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.campaign_outlined),
                        selectedIcon: const Icon(Icons.campaign_rounded),
                        label: s.navPrachar,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.event_outlined),
                        selectedIcon: const Icon(Icons.event_rounded),
                        label: s.navEvents,
                      ),
                      NavigationDestination(
                        icon: const Icon(Icons.groups_outlined),
                        selectedIcon: const Icon(Icons.groups_rounded),
                        label: s.navPeople,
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
  Widget _buildAppDrawer(
    BuildContext context,
    WidgetRef ref,
    AppUser? currentUser, {
    bool isPublicVisitor = false,
  }) {
    final s = ref.watch(appStringsProvider);
    final effectiveRole = currentUser?.role;
    final displayName = isPublicVisitor
        ? s.appTitle
        : (currentUser?.fullName ?? 'PSSM Coordinator');
    final subtitle = isPublicVisitor
        ? s.publicPortalSubtitle
        : (currentUser?.email ?? s.appTitle);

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

          // Menu Option: Community Feed
          ListTile(
            leading: const Icon(Icons.dynamic_feed_rounded, color: AppColors.saffronPrimary),
            title: Text(s.communityFeed),
            onTap: () {
              Navigator.pop(context);
              context.go(RoutePaths.feed);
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

          // Menu Option: Prachar & Reports (Coordinators & Volunteers only)
          if (!isPublicVisitor) ...[
            ListTile(
              leading: const Icon(Icons.campaign_outlined, color: AppColors.saffronPrimary),
              title: const Text('Prachar & Reports'),
              onTap: () {
                Navigator.pop(context);
                context.go(RoutePaths.prachar);
              },
            ),
          ],

          // Menu Option: Events & Workshops
          ListTile(
            leading: const Icon(Icons.event_outlined, color: AppColors.saffronPrimary),
            title: const Text('Events & Workshops'),
            onTap: () {
              Navigator.pop(context);
              context.go(RoutePaths.events);
            },
          ),

          if (!isPublicVisitor) ...[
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
          ],

          // -------------------------------------------------------------------
          // Administrative & District Lead Operations Area
          // -------------------------------------------------------------------
          if (currentUser != null && currentUser.canApproveCenterIncharges) ...[
            const Divider(),
            ListTile(
              leading: const Icon(Icons.campaign_rounded, color: AppColors.saffronPrimary),
              title: const Text('Post Announcement'),
              subtitle: const Text('Publish notice to Community Feed'),
              onTap: () {
                Navigator.pop(context);
                context.go(RoutePaths.addAnnouncement);
              },
            ),
            if (currentUser.role?.canApproveReports == true) ...[
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.alertError),
                title: Text(currentUser.isStateAdmin ? 'State Admin Queue' : 'Prachar Approval Queue'),
                subtitle: Text(currentUser.isStateAdmin ? 'Approvals, roles & analytics' : 'Review reports in your district'),
                onTap: () {
                  Navigator.pop(context);
                  context.go(RoutePaths.admin);
                },
              ),
            ],
            if (currentUser.isStateAdmin) ...[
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
              leading: const Icon(Icons.manage_accounts_outlined, color: AppColors.saffronDark),
              title: Text(
                currentUser.isStateAdmin
                    ? 'Manage Users & Roles'
                    : 'Manage Centre In-charges',
              ),
              subtitle: Text(
                currentUser.isStateAdmin
                    ? 'Roles, districts & approvals'
                    : 'Approve & assign In-charges in your district',
              ),
              onTap: () {
                Navigator.pop(context);
                context.go(RoutePaths.adminUsers);
              },
            ),
          ],

          const Divider(),

          if (isPublicVisitor) ...[
            ListTile(
              leading: const Icon(Icons.login_rounded, color: AppColors.saffronPrimary),
              title: const Text('Coordinator Sign In'),
              subtitle: const Text('Sign in to manage Kendras & reports'),
              onTap: () {
                Navigator.pop(context);
                context.go(RoutePaths.login);
              },
            ),
            ListTile(
              leading: const Icon(Icons.person_add_alt_1_outlined, color: AppColors.meditationGreen),
              title: const Text('Join as Volunteer / Lead'),
              subtitle: const Text('Register a new coordinator account'),
              onTap: () {
                Navigator.pop(context);
                context.go(RoutePaths.signup);
              },
            ),
          ] else ...[
            // Sign Out Action
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: AppColors.alertError),
              title: const Text('Sign Out'),
              subtitle: const Text('Clear session and return to public portal'),
              onTap: () async {
                Navigator.pop(context);
                await ref.read(authServiceProvider).signOut();
                if (context.mounted) {
                  context.go(RoutePaths.dashboard);
                }
              },
            ),
          ],

          const Divider(),

          // Footer version notice
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Text(
              'PSSM Odisha Dhyan Pracharak\n${AppConstants.appVersion}',
              style: TextStyle(fontSize: 11, color: AppColors.textTertiary),
            ),
          ),
        ],
      ),
    );
  }
}
