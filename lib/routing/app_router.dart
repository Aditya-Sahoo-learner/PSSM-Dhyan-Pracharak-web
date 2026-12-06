// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - DECLARATIVE GO_ROUTER CONFIGURATION
// ==============================================================================
//
// What this file does:
// Configures `go_router`, the declarative navigation engine that maps web URLs
// to Flutter screen widgets.
//
// Why it is needed:
// Handles page transitions, web browser address bar navigation, and enforces
// authentication guards (redirecting unauthenticated users to `/login` when
// live Supabase is active).
//
// Effect of changing this file:
// Breaking routing configuration can cause white screens, broken back buttons,
// or accidental bypass of login screens.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../config/env.dart';
import '../core/constants/app_constants.dart';
import '../features/admin/presentation/admin_applications_screen.dart';
import '../features/admin/presentation/admin_district_leads_screen.dart';
import '../features/admin/presentation/admin_screen.dart';
import '../features/admin/presentation/admin_users_screen.dart';
import '../features/auth/presentation/access_restricted_screen.dart';
import '../features/auth/presentation/district_lead_status_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/signup_screen.dart';
import '../features/auth/presentation/unapproved_access_screen.dart';
import '../features/public/presentation/join_pssm_screen.dart';
import '../features/centers/presentation/center_detail_screen.dart';
import '../features/centers/presentation/center_form_screen.dart';
import '../features/centers/presentation/centers_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/districts/presentation/district_detail_screen.dart';
import '../features/districts/presentation/district_form_screen.dart';
import '../features/districts/presentation/districts_screen.dart';
import '../features/events/presentation/event_detail_screen.dart';
import '../features/events/presentation/event_form_screen.dart';
import '../features/events/presentation/events_screen.dart';
import '../features/people/presentation/people_screen.dart';
import '../features/prachar/presentation/prachar_form_screen.dart';
import '../features/prachar/presentation/prachar_screen.dart';
import '../features/profile/presentation/id_card_screen.dart';
import '../features/profile/presentation/my_profile_screen.dart';
import '../features/splash/presentation/missing_configuration_screen.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../features/materials/presentation/materials_catalogue_screen.dart';
import '../features/materials/presentation/material_stock_screen.dart';
import '../features/materials/presentation/material_request_form_screen.dart';
import '../features/materials/presentation/material_requests_screen.dart';
import '../features/materials/presentation/material_transactions_screen.dart';
import '../models/app_user.dart';
import '../models/center_model.dart';
import '../models/district_model.dart';
import '../models/event_model.dart';
import '../models/material_model.dart';
import '../models/prachar_report_model.dart';
import '../services/auth_service.dart';
import '../services/supabase_service.dart';
import 'route_paths.dart';

/// Riverpod provider managing the GoRouter router instance:
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: RoutePaths.splash,
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final isSplash = state.uri.path == RoutePaths.splash;
      final isLogin = state.uri.path == RoutePaths.login;
      final isSignup = state.uri.path == RoutePaths.signup;
      final isUnapproved = state.uri.path == RoutePaths.unapproved;
      final isDistrictLeadStatus = state.uri.path == RoutePaths.districtLeadStatus;
      final isJoin = state.uri.path == RoutePaths.join;
      final isRestricted = state.uri.path == RoutePaths.restricted;
      final isConfigMissing = state.uri.path == RoutePaths.configMissing;

      // Allow missing configuration screen without redirect loops
      if (isConfigMissing) return null;

      // In production release builds, if Supabase backend is not configured, block app and show config screen
      if (kReleaseMode && !Env.hasValidSupabaseCredentials) {
        return RoutePaths.configMissing;
      }

      // Allow splash screen to execute its initial check uninterrupted
      if (isSplash) return null;

      // Allow public "Join PSSM Odisha" screen without authentication
      if (isJoin) return null;

      // Allow restricted screen without redirect loops
      if (isRestricted) return null;

      final isDemo = ref.read(isDemoModeProvider);
      final supabase = ref.read(supabaseClientProvider);
      final isAuthenticated = (supabase?.auth.currentSession != null) || isDemo;

      // When live Supabase is configured:
      if (Env.hasValidSupabaseCredentials) {
        // If not authenticated and attempting to view protected pages, redirect to login:
        if (!isAuthenticated && !isLogin && !isSignup) {
          return RoutePaths.login;
        }

        // If authenticated with real Supabase (not demo mode), verify approval status:
        if (isAuthenticated && !isDemo) {
          final profileAsync = ref.read(currentUserProfileProvider);
          final profile = profileAsync.valueOrNull;

          // If the profile has loaded and the user is NOT approved:
          if (profile != null && !profile.isApproved) {
            // District Leads (pending, rejected, suspended, revoked) are strictly
            // confined to the status screen and NEVER allowed into protected pages.
            if (profile.isDistrictCoordinator) {
              if (!isDistrictLeadStatus) {
                return RoutePaths.districtLeadStatus;
              }
              return null;
            } else if (profile.isRejected || profile.isSuspended || profile.isRevoked) {
              return RoutePaths.restricted;
            } else {
              // Safe fallback for accounts with role IS NULL (incomplete setup or legacy)
              if (!isUnapproved && !isSignup) {
                return RoutePaths.unapproved;
              }
              return null;
            }
          }

          // If an approved user visits auth/status screens, take them to dashboard:
          if (profile != null &&
              profile.isApproved &&
              (isLogin || isSignup || isUnapproved || isDistrictLeadStatus)) {
            return RoutePaths.dashboard;
          }
        }

        // If authenticated and visiting login or signup page:
        if (isAuthenticated && (isLogin || isSignup)) {
          if (isDemo) return RoutePaths.dashboard;
          final profileAsync = ref.read(currentUserProfileProvider);
          final profile = profileAsync.valueOrNull;
          if (profile != null) {
            if (profile.isApproved) {
              return RoutePaths.dashboard;
            }
            if (profile.isDistrictCoordinator) {
              return RoutePaths.districtLeadStatus;
            }
            if (isSignup && profile.role == null) {
              return null;
            }
            return RoutePaths.unapproved;
          }
          // Profile is still loading; do not prematurely redirect to dashboard
          return null;
        }
      }

      // -----------------------------------------------------------------------
      // Role-based Route Protection for Administrative Operations:
      // Prevents direct URL bypass (e.g. typing /admin/users or /admin/applications)
      // -----------------------------------------------------------------------
      if (state.uri.path.startsWith('/admin')) {
        final profileAsync = ref.read(currentUserProfileProvider);
        final profile = profileAsync.valueOrNull;

        // If profile is not loaded or user is not active/approved, block direct access
        if (profile == null || !profile.isApproved) {
          return RoutePaths.restricted;
        }

        if (state.uri.path == RoutePaths.adminApplications) {
          final canViewApps = profile.isStateAdmin ||
              (profile.isDistrictCoordinator && profile.canReviewDistrictApplications);
          if (!canViewApps) {
            return RoutePaths.restricted;
          }
        } else if (state.uri.path == RoutePaths.adminDistrictLeads) {
          // District Lead Management console is exclusively for State Administrator
          if (!profile.isStateAdmin) {
            return RoutePaths.restricted;
          }
        } else {
          // General admin routes (/admin, /admin/users) require State Administrator role
          if (!profile.isStateAdmin) {
            return RoutePaths.restricted;
          }
        }
      }

      // -----------------------------------------------------------------------
      // Role-based Route Protection for District Management (Phase 2.1):
      // - /districts/new requires State Administrator role.
      // - /districts/edit requires State Admin or District Lead role.
      // -----------------------------------------------------------------------
      if (state.uri.path == RoutePaths.addDistrict) {
        final profileAsync = ref.read(currentUserProfileProvider);
        final profile = profileAsync.valueOrNull;
        if (profile == null || !profile.isApproved || !profile.isStateAdmin) {
          return RoutePaths.restricted;
        }
      } else if (state.uri.path == RoutePaths.editDistrict) {
        final profileAsync = ref.read(currentUserProfileProvider);
        final profile = profileAsync.valueOrNull;
        if (profile == null ||
            !profile.isApproved ||
            (!profile.isStateAdmin && !profile.isDistrictCoordinator)) {
          return RoutePaths.restricted;
        }
      }

      // -----------------------------------------------------------------------
      // Phase 8 Materials Module Deactivation Guard:
      // When AppConstants.materialsModuleEnabled is false:
      // Redirect all material routes to the dashboard for EVERY role,
      // including State Admin, so direct URLs cannot reach them.
      // -----------------------------------------------------------------------
      if (!AppConstants.materialsModuleEnabled) {
        final path = state.uri.path;
        if (path == RoutePaths.materials ||
            path.startsWith('/materials') ||
            path == '/material-stock' ||
            path == '/material-requests' ||
            path == '/material-request-new' ||
            path == '/material-transactions' ||
            path.startsWith('/material-')) {
          return RoutePaths.dashboard;
        }
      }

      return null;
    },
    routes: [
      // 1. Startup Splash Screen
      GoRoute(
        path: RoutePaths.splash,
        builder: (context, state) => const SplashScreen(),
      ),

      // 2. Authentication / Sign In Screen
      GoRoute(
        path: RoutePaths.login,
        builder: (context, state) => const LoginScreen(),
      ),

      // 2b. Role-Based Sign Up Screen
      GoRoute(
        path: RoutePaths.signup,
        builder: (context, state) => const SignUpScreen(),
      ),

      // 2a. Unapproved / Pending State Admin Approval Screen
      GoRoute(
        path: RoutePaths.unapproved,
        builder: (context, state) => const UnapprovedAccessScreen(),
      ),

      // 2a-2. District Lead Application Status Screen
      GoRoute(
        path: RoutePaths.districtLeadStatus,
        builder: (context, state) => const DistrictLeadStatusScreen(),
      ),

      // 2b. Public "Join PSSM Odisha" Screen (No sign-in required)
      GoRoute(
        path: RoutePaths.join,
        builder: (context, state) => const JoinPssmScreen(),
      ),

      // 2c. Access Restricted Screen (Direct URL bypass prevention)
      GoRoute(
        path: RoutePaths.restricted,
        builder: (context, state) => const AccessRestrictedScreen(),
      ),

      // 2d. Missing Backend Configuration Screen (Release mode when credentials absent)
      GoRoute(
        path: RoutePaths.configMissing,
        builder: (context, state) => const MissingConfigurationScreen(),
      ),

      // 3. Central Coordinator Dashboard
      GoRoute(
        path: RoutePaths.dashboard,
        builder: (context, state) => const DashboardScreen(),
      ),

      // 4. Dhyana Kendras & Centers Directory
      GoRoute(
        path: RoutePaths.centers,
        builder: (context, state) => const CentersScreen(),
      ),

      // 4a. Add New Kendra
      GoRoute(
        path: RoutePaths.addCenter,
        builder: (context, state) => const CenterFormScreen(),
      ),

      // 4b. Edit Existing Kendra
      GoRoute(
        path: RoutePaths.editCenter,
        builder: (context, state) => CenterFormScreen(
          initialCenter: state.extra as CenterModel?,
        ),
      ),

      // 4c. Kendra Details & Photo Gallery
      GoRoute(
        path: RoutePaths.centerDetail,
        builder: (context, state) => CenterDetailScreen(
          center: state.extra as CenterModel?,
          centerId: state.uri.queryParameters['centerId'],
        ),
      ),

      // 4d. Districts Directory & Management (Phase 2.1)
      GoRoute(
        path: RoutePaths.districts,
        builder: (context, state) => const DistrictsScreen(),
      ),

      // 4e. District Details & Associated Centers
      GoRoute(
        path: RoutePaths.districtDetail,
        builder: (context, state) => DistrictDetailScreen(
          district: state.extra as DistrictModel?,
          districtId: state.uri.queryParameters['districtId'],
        ),
      ),

      // 4f. Add New District (State Admin)
      GoRoute(
        path: RoutePaths.addDistrict,
        builder: (context, state) => const DistrictFormScreen(),
      ),

      // 4g. Edit District (State Admin & District Lead)
      GoRoute(
        path: RoutePaths.editDistrict,
        builder: (context, state) => DistrictFormScreen(
          initialDistrict: state.extra as DistrictModel?,
        ),
      ),

      // 5. Prachar & Field Activity Reports
      GoRoute(
        path: RoutePaths.prachar,
        builder: (context, state) => const PracharScreen(),
      ),

      // 5a. Submit New Prachar Report
      GoRoute(
        path: RoutePaths.addPrachar,
        builder: (context, state) => const PracharFormScreen(),
      ),

      // 5b. Edit / Resubmit Prachar Report
      GoRoute(
        path: RoutePaths.editPrachar,
        builder: (context, state) => PracharFormScreen(
          initialReport: state.extra as PracharReportModel?,
        ),
      ),

      // 6. Events & Meditation Workshops
      GoRoute(
        path: RoutePaths.events,
        builder: (context, state) => const EventsScreen(),
      ),

      // 6a. Schedule New Event
      GoRoute(
        path: RoutePaths.addEvent,
        builder: (context, state) => const EventFormScreen(),
      ),

      // 6b. Edit Scheduled Event
      GoRoute(
        path: RoutePaths.editEvent,
        builder: (context, state) => EventFormScreen(
          initialEvent: state.extra as EventModel?,
        ),
      ),

      // 6c. Event Details & Photo Gallery
      GoRoute(
        path: RoutePaths.eventDetail,
        builder: (context, state) => EventDetailScreen(
          event: state.extra as EventModel?,
          eventId: state.uri.queryParameters['eventId'],
        ),
      ),

      // 7. Masters, Volunteers & Members Directory
      GoRoute(
        path: RoutePaths.people,
        builder: (context, state) => const PeopleScreen(),
      ),

      // 7a. My Profile Management (Edit personal details)
      GoRoute(
        path: RoutePaths.profile,
        builder: (context, state) => const MyProfileScreen(),
      ),

      // 7b. My PSSM Digital ID Card
      GoRoute(
        path: RoutePaths.idCard,
        builder: (context, state) => IdCardScreen(
          targetUser: state.extra as AppUser?,
          targetUserId: state.uri.queryParameters['userId'],
        ),
      ),

      // 8. State Admin Operations Queue
      GoRoute(
        path: RoutePaths.admin,
        builder: (context, state) => const AdminScreen(),
      ),

      // 8a. State Admin User Management & Coordinator Onboarding
      GoRoute(
        path: RoutePaths.adminUsers,
        builder: (context, state) => const AdminUsersScreen(),
      ),

      // 8b. Core-Team Public Interest Applications Review
      GoRoute(
        path: RoutePaths.adminApplications,
        builder: (context, state) => const AdminApplicationsScreen(),
      ),

      // 8c. State Admin District Lead Management Console
      GoRoute(
        path: RoutePaths.adminDistrictLeads,
        builder: (context, state) => const AdminDistrictLeadsScreen(),
      ),

      // 9. Materials, Literature & Distribution Management (Phase 8)
      GoRoute(
        path: RoutePaths.materials,
        builder: (context, state) => const MaterialsCatalogueScreen(),
      ),
      GoRoute(
        path: RoutePaths.materialStock,
        builder: (context, state) => const MaterialStockScreen(),
      ),
      GoRoute(
        path: RoutePaths.materialRequests,
        builder: (context, state) => const MaterialRequestsScreen(),
      ),
      GoRoute(
        path: RoutePaths.addMaterialRequest,
        builder: (context, state) => MaterialRequestFormScreen(
          initialMaterial: state.extra as MaterialModel?,
        ),
      ),
      GoRoute(
        path: RoutePaths.materialTransactions,
        builder: (context, state) => const MaterialTransactionsScreen(),
      ),

      // Direct URL aliases for Phase 8 paths
      GoRoute(
        path: '/material-stock',
        redirect: (context, state) => RoutePaths.materialStock,
      ),
      GoRoute(
        path: '/material-requests',
        redirect: (context, state) => RoutePaths.materialRequests,
      ),
      GoRoute(
        path: '/material-request-new',
        redirect: (context, state) => RoutePaths.addMaterialRequest,
      ),
      GoRoute(
        path: '/material-transactions',
        redirect: (context, state) => RoutePaths.materialTransactions,
      ),
    ],

    // Fallback 404 screen shown if a user types an invalid URL in the web browser:
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page Not Found')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.orange),
            const SizedBox(height: 16),
            Text('Route not found: ${state.uri}'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => context.go(RoutePaths.dashboard),
              child: const Text('Return to Dashboard'),
            ),
          ],
        ),
      ),
    ),
  );
});
