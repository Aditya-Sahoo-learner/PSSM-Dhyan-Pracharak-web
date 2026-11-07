// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PASSWORDLESS AUTHENTICATION SCREEN
// ==============================================================================
//
// What this file does:
// Provides the primary coordinator sign-in interface:
// 1. Passwordless Email Magic Link sign-in (`supabase.auth.signInWithOtp`).
// 2. Safe Demo Mode entry with role preview when testing offline.
// 3. Clear documentation explaining Phone OTP as a future enhancement.
// 4. Loading indicators and clear, friendly error messages.
//
// Why it is needed:
// Eliminates forgotten passwords for field workers while securing district
// data with verified cryptographic links.
//
// Who can edit this:
// Safe to customize card headings, help text, and instructions.
// Do NOT remove form validation or auth provider calls without technical help.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../config/env.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/errors/failure.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/role_badge.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  bool _isLoading = false;
  bool _magicLinkSent = false;
  String? _errorMessage;
  UserRole _demoRole = UserRole.districtCoordinator;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  /// Sends the passwordless magic link to the provided email address
  Future<void> _handleSendMagicLink() async {
    final email = _emailController.text.trim();

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _magicLinkSent = false;
    });

    try {
      final authService = ref.read(authServiceProvider);
      await authService.signInWithMagicLink(email: email);

      if (mounted) {
        setState(() {
          _magicLinkSent = true;
          _isLoading = false;
        });

        // If in demo mode, auto-forward to dashboard with feedback
        if (!authService.isLiveSupabaseAvailable) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.saffronPrimary,
              content: Text(
                'Demo Mode: Simulating sign-in. Add live Supabase keys to .env for real email links.',
              ),
            ),
          );
          context.go(RoutePaths.dashboard);
        }
      }
    } on Failure catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'An unexpected error occurred. Please try again.';
          _isLoading = false;
        });
      }
    }
  }

  /// Fast-track entry into Demo Mode for developers and reviewers (Debug/Testing only)
  void _handleEnterDemoMode() {
    if (kReleaseMode) return;
    ref.read(authServiceProvider).enterDemoMode(_demoRole);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Exploring in Demo Mode as ${_demoRole.displayName}.'),
      ),
    );
    context.go(RoutePaths.dashboard);
  }

  @override
  Widget build(BuildContext context) {
    final isLiveAvailable = Env.hasValidSupabaseCredentials;

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: const Text('PSSM Odisha Dhyan Pracharak'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(RoutePaths.dashboard),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: AppDimensions.screenPadding,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              color: AppColors.surfaceLight,
              child: Padding(
                padding: AppDimensions.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Brand Icon & Header
                    Center(
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: AppColors.saffronContainer.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.mail_outline_rounded,
                          size: 32,
                          color: AppColors.saffronPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // [CUSTOMIZE HERE] Sign In Heading & Subtitle
                    const Text(
                      'PSSM Odisha Dhyan Pracharak',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Enter your registered email address. We will send you a passwordless sign-in link.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                    ),
                    const SizedBox(height: 20),

                    // Error Alert Banner (if any)
                    if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorContainer,
                          borderRadius: BorderRadius.circular(AppDimensions.radiusSmall),
                          border: Border.all(color: AppColors.alertError.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: AppColors.alertError, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: AppColors.onErrorContainer,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Success Confirmation Banner
                    if (_magicLinkSent) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.meditationGreenContainer,
                          borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
                          border: Border.all(color: AppColors.meditationGreen.withValues(alpha: 0.4)),
                        ),
                        child: const Column(
                          children: [
                            Icon(Icons.mark_email_read_outlined, color: AppColors.meditationGreen, size: 36),
                            SizedBox(height: 8),
                            Text(
                              'Magic Link Sent!',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.onMeditationGreen,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Please check your inbox and tap the secure link to open your coordinator dashboard.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12.5, color: AppColors.onMeditationGreen),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // Email Input Field
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      enabled: !_isLoading,
                      decoration: const InputDecoration(
                        labelText: 'Official Email Address',
                        hintText: 'coordinator@pssm-odisha.org',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Primary Action: Send Magic Link
                    AppButton(
                      label: _magicLinkSent ? 'Resend Magic Link' : 'Send Magic Sign-In Link',
                      icon: Icons.send_rounded,
                      isLoading: _isLoading,
                      onPressed: _handleSendMagicLink,
                    ),

                    const SizedBox(height: 12),

                    // Public Seeker & Volunteer Expression of Interest Button
                    OutlinedButton.icon(
                      onPressed: () => context.go(RoutePaths.join),
                      icon: const Icon(Icons.volunteer_activism_outlined, size: 18),
                      label: const Text('New to PSSM? Join / Express Interest (ଯୋଗଦାନ)'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.saffronDark,
                        side: const BorderSide(color: AppColors.saffronPrimary),
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Phone OTP Future Roadmap Notice
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(AppDimensions.radiusSmall),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.smartphone_outlined, size: 18, color: AppColors.textSecondary),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Phone OTP Notice: Mobile SMS login is architected for field workers and will be enabled in a future phase once SMS gateway credentials are provided.',
                              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ---------------------------------------------------------
                    // Demo Mode Section (Active when evaluating or offline in Debug)
                    // ---------------------------------------------------------
                    if (!kReleaseMode) ...[
                      const Divider(height: 32),
                      Row(
                        children: [
                          Icon(
                            isLiveAvailable ? Icons.toggle_on_outlined : Icons.info_outline,
                            size: 16,
                            color: AppColors.saffronPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isLiveAvailable ? 'Live Backend Connected' : 'Offline Demo Mode Active',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Preview the portal with different coordinator permissions:',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 10),

                      // Role selector chips for demo mode
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: UserRole.values.map((role) {
                          final isSelected = role == _demoRole;
                          return ChoiceChip(
                            label: Text(role.displayName),
                            selected: isSelected,
                            selectedColor: AppColors.saffronContainer,
                            onSelected: (val) {
                              if (val) setState(() => _demoRole = role);
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      RoleBadge(role: _demoRole),
                      const SizedBox(height: 16),

                      AppButton(
                        label: 'Continue in Demo Mode',
                        isOutlined: true,
                        icon: Icons.login_rounded,
                        onPressed: _handleEnterDemoMode,
                      ),
                    ],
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
