// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - ACCESS RESTRICTED SCREEN
// ==============================================================================
//
// What this file does:
// Displays a clear, respectful access-denied page when a user attempts to
// navigate to an administrative or restricted URL for which their account lacks
// necessary permissions.
//
// Why it is needed:
// Because this is a Progressive Web App (PWA), users can type URLs directly into
// the browser address bar. This screen ensures direct URL bypass is safely intercepted.
//
// Who can edit this:
// Safe to customize explanation text and return buttons.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../routing/route_paths.dart';
import '../../../shared/widgets/app_scaffold.dart';

class AccessRestrictedScreen extends ConsumerWidget {
  final String? customMessage;

  const AccessRestrictedScreen({
    super.key,
    this.customMessage,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppScaffold(
      title: 'Access Restricted',
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              color: AppColors.surfaceLight,
              elevation: 0.5,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: Colors.grey.shade300),
              ),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                        color: AppColors.errorContainer,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.security_outlined,
                        size: 42,
                        color: AppColors.alertError,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Access Restricted',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'ଅନୁମତି ନାହିଁ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.alertError,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      customMessage ??
                          'This section requires higher administrative permissions. '
                          'Your current coordinator role does not grant access to this operations tool.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 28),
                    ElevatedButton.icon(
                      onPressed: () => context.go(RoutePaths.dashboard),
                      icon: const Icon(Icons.dashboard_outlined),
                      label: const Text('Return to Dashboard (ଡ୍ୟାସବୋର୍ଡ ଫେରନ୍ତୁ)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.saffronPrimary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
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

