// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - ACCESS NOT YET APPROVED SCREEN
// ==============================================================================
//
// What this file does:
// Displays a friendly, reassuring notification screen when an authenticated user
// has signed in with an email address that does NOT have a valid, pending
// invitation in `coordinator_invitations`.
//
// Why it is needed:
// To ensure that unregistered or unauthorized visitors cannot view centers,
// meditation field reports, master directories, or volunteer contact info.
// Only coordinators invited and verified by a PSSM Odisha State Admin are
// granted access to real app data.
//
// What can safely be customized:
// - Friendly Odia and English help text and guidance notes.
// - Contact phone number and email display.
//
// What should NOT be changed without developer help:
// - The call to `claimPendingInvitation()` which safely invokes the PostgreSQL
//   RPC function `claim_my_invitation()`.
// - The sign-out and navigation flow.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';

class UnapprovedAccessScreen extends ConsumerStatefulWidget {
  const UnapprovedAccessScreen({super.key});

  @override
  ConsumerState<UnapprovedAccessScreen> createState() => _UnapprovedAccessScreenState();
}

class _UnapprovedAccessScreenState extends ConsumerState<UnapprovedAccessScreen> {
  bool _isCheckingStatus = false;

  /// Checks if an invitation was recently added by a State Admin for this user
  Future<void> _handleCheckStatus() async {
    setState(() => _isCheckingStatus = true);

    try {
      final authService = ref.read(authServiceProvider);
      final result = await authService.claimPendingInvitation();

      if (!mounted) return;

      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.saffronPrimary,
            content: Text(
              result['message'] as String? ?? 'Invitation claimed! Welcome to PSSM Odisha Dhyan Pracharak.',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        );
        // Refresh and navigate to dashboard
        ref.invalidate(currentUserProfileProvider);
        context.go(RoutePaths.dashboard);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.textSecondary,
            content: Text(
              result['message'] as String? ??
                  'No active coordinator invitation found yet. Please contact a State Admin.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.alertError,
            content: Text('Failed to check status: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCheckingStatus = false);
      }
    }
  }

  /// Safely signs out the unapproved user and returns them to the login screen
  Future<void> _handleSignOut() async {
    final authService = ref.read(authServiceProvider);
    await authService.signOut();
    if (mounted) {
      context.go(RoutePaths.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(currentUserProfileProvider);
    final userEmail = profileAsync.valueOrNull?.email ??
        ref.watch(authServiceProvider).currentAuthUser?.email ??
        'your registered email';

    return Scaffold(
      backgroundColor: AppColors.surfaceLight,
      appBar: AppBar(
        leading: IconButton(
          key: const Key('unapproved_back_button'),
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Sign Out / Return to Login (ଲଗ୍ ଇନ୍ କୁ ଫେରନ୍ତୁ)',
          onPressed: _handleSignOut,
        ),
        title: const Text('Access Pending (ପ୍ରବେଶ ଅନୁମୋଦନ)'),
        backgroundColor: AppColors.surfaceLight,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Sign Out (ଲଗ୍ ଆଉଟ୍)',
            icon: const Icon(Icons.logout, color: AppColors.textSecondary),
            onPressed: _handleSignOut,
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Serene Icon
                Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: AppColors.saffronContainer.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      size: 48,
                      color: AppColors.saffronPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Main Heading (Bilingual English & Odia)
                const Text(
                  'Access Not Yet Approved',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'ପ୍ରବେଶ ଅନୁମୋଦିତ ହୋଇନାହିଁ',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppColors.saffronPrimary,
                  ),
                ),
                const SizedBox(height: 20),

                // Notice Card explaining why they cannot enter
                Card(
                  elevation: 0,
                  color: AppColors.surfaceVariant.withValues(alpha: 0.4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: AppColors.saffronPrimary.withValues(alpha: 0.2)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.account_circle_outlined,
                                color: AppColors.textPrimary, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Signed in as: $userEmail',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        const Text(
                          'Your account was registered successfully, but it has not been assigned an active role by a PSSM Odisha State Admin.\n\n'
                          'To protect coordinator and field meditation records, app access is restricted exclusively to authorized coordinators.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Support Contact Card
                Card(
                  elevation: 0,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: Colors.grey.shade300),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'How to get access:',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Contact your District Coordinator or PSSM Odisha State Admin to add your email address to the coordinator list.',
                          style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary),
                        ),
                        SizedBox(height: 16),
                        Row(
                          children: [
                            Icon(Icons.phone_outlined, size: 18, color: AppColors.saffronPrimary),
                            SizedBox(width: 8),
                            Text(
                              'Phone / WhatsApp: ',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                            Text(
                              AppConstants.supportPhone,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.saffronPrimary,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(Icons.email_outlined, size: 18, color: AppColors.saffronPrimary),
                            SizedBox(width: 8),
                            Text(
                              'Email: ',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                            Text(
                              AppConstants.supportEmail,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                // Action Button 1: Check Approval Status
                ElevatedButton.icon(
                  onPressed: _isCheckingStatus ? null : _handleCheckStatus,
                  icon: _isCheckingStatus
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.refresh),
                  label: Text(_isCheckingStatus
                      ? 'Checking Status...'
                      : 'Check Approval Status (ସ୍ଥିତି ଯାଞ୍ଚ କରନ୍ତୁ)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.saffronPrimary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Action Button 2: Sign Out
                OutlinedButton.icon(
                  onPressed: _handleSignOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign Out (ଲଗ୍ ଆଉଟ୍)'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    side: BorderSide(color: Colors.grey.shade400),
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
