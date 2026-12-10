import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../config/env.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/supabase_service.dart';

// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - APP STARTUP SPLASH SCREEN
// ==============================================================================
//
// What this file does:
// Displays a serene opening animation with the PSSM pyramid symbol, app title,
// and a saffron loading spinner while the phone initializes offline storage.
//
// Why it is needed:
// Gives the app time to read local preferences and check whether the coordinator
// has an active login session before opening the dashboard or login page.
//
// Who can edit this:
// Safe to customize display text and pause duration.
// ==============================================================================

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _bootstrapApp();
  }

  /// Handles initial startup pause and route forwarding:
  Future<void> _bootstrapApp() async {
    // -------------------------------------------------------------------------
    // [CUSTOMIZE HERE] Splash Pause Duration
    // -------------------------------------------------------------------------
    // Set to 1400 milliseconds (1.4 seconds) for a smooth visual appearance:
    await Future<void>.delayed(const Duration(milliseconds: 1400));

    if (!mounted) return;

    // In production release builds, if Supabase backend is not configured, show config warning
    if (kReleaseMode && !Env.hasValidSupabaseCredentials) {
      context.go(RoutePaths.configMissing);
      return;
    }

    final isDemo = ref.read(isDemoModeProvider);
    final supabase = ref.read(supabaseClientProvider);
    final hasSession = supabase?.auth.currentSession != null;

    // If live credentials are valid and user has no active session, open Public Discovery Portal (`/`):
    if (Env.hasValidSupabaseCredentials && !hasSession && !isDemo) {
      context.go(RoutePaths.dashboard);
    } else if (Env.hasValidSupabaseCredentials && hasSession && !isDemo) {
      // Check whether the coordinator account is approved before entering dashboard:
      try {
        final profile = await ref.read(currentUserProfileProvider.future);
        if (!mounted) return;
        if (profile != null && !profile.isApproved) {
          if (profile.isDistrictCoordinator) {
            context.go(RoutePaths.districtLeadStatus);
          } else {
            context.go(RoutePaths.unapproved);
          }
          return;
        }
      } catch (_) {
        // If profile load is still pending, proceed to dashboard where router guard checks
      }
      if (!mounted) return;
      context.go(RoutePaths.dashboard);
    } else {
      // Otherwise proceed to dashboard (demo mode)
      context.go(RoutePaths.dashboard);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceLight,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Circular Saffron Pyramid Icon
              Container(
                width: 90,
                height: 90,
                decoration: const BoxDecoration(
                  color: AppColors.saffronContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.change_history_rounded,
                  size: 54,
                  color: AppColors.saffronPrimary,
                ),
              ),
              const SizedBox(height: 24),

              // [CUSTOMIZE HERE] Splash Heading
              const Text(
                AppConstants.appName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppColors.saffronPrimary,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 8),

              // [CUSTOMIZE HERE] Splash Subtitle
              const Text(
                'Pyramid Spiritual Societies Movement • Odisha',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 36),

              // Saffron circular progress indicator
              const SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.saffronPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
