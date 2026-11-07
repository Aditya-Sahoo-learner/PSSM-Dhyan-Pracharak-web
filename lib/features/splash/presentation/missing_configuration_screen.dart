// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - MISSING CONFIGURATION WARNING SCREEN
// ==============================================================================
//
// What this file does:
// Displays a friendly, informative error screen if a production / release build
// was compiled or launched without SUPABASE_URL and SUPABASE_ANON_KEY.
//
// Why it is needed:
// In release builds, Demo Mode is permanently locked out to prevent test data
// from masquerading as live data. If backend credentials are missing, this screen
// explains the exact parameters needed instead of crashing or showing a blank page.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../config/env.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../routing/route_paths.dart';
import '../../../shared/widgets/app_button.dart';

class MissingConfigurationScreen extends StatelessWidget {
  const MissingConfigurationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: Center(
        child: SingleChildScrollView(
          padding: AppDimensions.screenPadding,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              color: AppColors.surfaceLight,
              child: Padding(
                padding: const EdgeInsets.all(28.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Warning Icon in Saffron circle
                    Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                        color: AppColors.saffronContainer,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.cloud_off_rounded,
                        size: 40,
                        color: AppColors.saffronPrimary,
                      ),
                    ),
                    const SizedBox(height: 20),

                    const Text(
                      'Backend Configuration Required',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),

                    const Text(
                      'PSSM Odisha Dhyan Pracharak requires active Supabase backend credentials to operate securely in production mode.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Technical guidance card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
                        border: Border.all(color: AppColors.outlineVariant),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Required Build Parameters (--dart-define):',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 8),
                          SelectableText(
                            '--dart-define=SUPABASE_URL=https://<your-project>.supabase.co\n'
                            '--dart-define=SUPABASE_ANON_KEY=<your-anon-key>\n'
                            '--dart-define=APP_ENV=production',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontFamily: 'monospace',
                              color: AppColors.saffronDark,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    const Text(
                      'Please contact the PSSM Odisha State Administration or Technical Team to obtain the official project credentials.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Retry button
                    AppButton(
                      label: 'Check Again / Refresh',
                      icon: Icons.refresh_rounded,
                      onPressed: () {
                        if (Env.hasValidSupabaseCredentials) {
                          context.go(RoutePaths.splash);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Backend credentials are still not configured.'),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
