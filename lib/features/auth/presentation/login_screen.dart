// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - AUTHENTICATION & LOGIN SCREEN
// ==============================================================================
//
// What this file does:
// Provides the primary coordinator sign-in interface:
// 1. Email & Password sign-in (`supabase.auth.signInWithPassword`) as the PRIMARY method.
// 2. Passwordless Magic Link sign-in (`supabase.auth.signInWithOtp`) as SECONDARY.
// 3. Password reset via email (`supabase.auth.resetPasswordForEmail`).
// 4. Coordinator account creation (min 8+ password, lands on Unapproved Access screen).
// 5. Password visibility toggle and clear, friendly error messages.
// 6. Safe Demo Mode entry with role preview when testing in Debug.
//
// Why it is needed:
// Gives field coordinators a reliable, familiar email+password login while
// preserving passwordless magic links as a backup, securing district data
// with database-level approval checks.
// ==============================================================================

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

enum LoginAuthMode {
  password,
  magicLink,
  signUp,
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _fullNameController = TextEditingController();

  LoginAuthMode _authMode = LoginAuthMode.password;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isLoading = false;
  bool _magicLinkSent = false;
  String? _errorMessage;
  String? _successMessage;
  UserRole _demoRole = UserRole.districtCoordinator;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _fullNameController.dispose();
    super.dispose();
  }

  void _switchAuthMode(LoginAuthMode mode) {
    setState(() {
      _authMode = mode;
      _errorMessage = null;
      _successMessage = null;
      _magicLinkSent = false;
    });
  }

  /// Primary Sign-In: Email + Password
  Future<void> _handlePasswordSignIn() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      await authService.signInWithPassword(email: email, password: password);

      if (mounted) {
        if (!authService.isLiveSupabaseAvailable) {
          // Demo Mode navigation
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.saffronPrimary,
              content: Text('Exploring in Demo Mode as ${_demoRole.displayName}.'),
            ),
          );
          context.go(RoutePaths.dashboard);
          return;
        }

        // Verify coordinator approval status before routing to dashboard
        try {
          final profile = await ref.read(currentUserProfileProvider.future);
          if (!mounted) return;
          if (profile != null && !profile.isApproved) {
            context.go(RoutePaths.unapproved);
            return;
          }
        } catch (_) {
          // If error loading profile, route to unapproved access for safety
          if (mounted) {
            context.go(RoutePaths.unapproved);
            return;
          }
        }

        if (mounted) {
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

  /// Coordinator Account Registration (Enforces 8+ chars and lands on unapproved screen)
  Future<void> _handleSignUp() async {
    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (password.length < 8) {
      setState(() {
        _errorMessage = 'Password must be at least 8 characters long.';
      });
      return;
    }

    if (password != confirmPassword) {
      setState(() {
        _errorMessage = 'Passwords do not match. Please verify both fields.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      final response = await authService.signUpWithPassword(
        email: email,
        password: password,
        fullName: fullName,
      );

      if (mounted) {
        if (!authService.isLiveSupabaseAvailable) {
          context.go(RoutePaths.unapproved);
          return;
        }

        // If session was immediately granted, check approval status
        if (response?.session != null) {
          try {
            final profile = await ref.read(currentUserProfileProvider.future);
            if (!mounted) return;
            if (profile != null && profile.isApproved) {
              context.go(RoutePaths.dashboard);
              return;
            }
          } catch (_) {}

          if (mounted) {
            context.go(RoutePaths.unapproved);
          }
        } else {
          // Email confirmation is required by Supabase
          setState(() {
            _isLoading = false;
            _successMessage =
                'Account registered! Please check your email to confirm your address, then sign in.\n\n'
                'Important: Full app access requires verification by a PSSM Odisha State Admin.';
            _authMode = LoginAuthMode.password;
          });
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
          _errorMessage = 'Failed to register account. Please try again.';
          _isLoading = false;
        });
      }
    }
  }

  /// Secondary Sign-In: Passwordless Magic Link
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

  /// Sends password reset email using Supabase resetPasswordForEmail
  Future<void> _handleForgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() {
        _errorMessage = 'Please enter your registered official email address first to reset your password.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      await authService.sendPasswordResetEmail(email: email);
      if (mounted) {
        setState(() {
          _successMessage = 'Password reset email sent to $email. Please check your inbox and spam folder.';
          _isLoading = false;
        });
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
          _errorMessage = 'Failed to send password reset email. Please try again.';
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
                        child: Icon(
                          _authMode == LoginAuthMode.signUp
                              ? Icons.person_add_alt_1_outlined
                              : (_authMode == LoginAuthMode.magicLink
                                  ? Icons.mail_outline_rounded
                                  : Icons.lock_outline_rounded),
                          size: 32,
                          color: AppColors.saffronPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // App Title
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

                    // Subtitle depending on active mode
                    Text(
                      _authMode == LoginAuthMode.signUp
                          ? 'Register coordinator account. Access to app data requires State Admin activation.'
                          : (_authMode == LoginAuthMode.magicLink
                              ? 'Enter your registered email address to receive a secure sign-in link.'
                              : 'Sign in with your registered email and password to access coordinator tools.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                    ),
                    const SizedBox(height: 20),

                    // Error Alert Banner
                    if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorContainer,
                          borderRadius: BorderRadius.circular(AppDimensions.radiusSmall),
                          border: Border.all(color: AppColors.alertError.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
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
                    if (_successMessage != null || _magicLinkSent) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.meditationGreenContainer,
                          borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
                          border: Border.all(color: AppColors.meditationGreen.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.check_circle_outline, color: AppColors.meditationGreen, size: 24),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _successMessage ??
                                    'Magic link sent! Please check your email inbox and tap the secure link to log in.',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.onMeditationGreen,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // 1. Full Name Field (Sign Up mode only)
                    if (_authMode == LoginAuthMode.signUp) ...[
                      TextField(
                        controller: _fullNameController,
                        textCapitalization: TextCapitalization.words,
                        enabled: !_isLoading,
                        decoration: const InputDecoration(
                          labelText: 'Full Name (ପୂର୍ଣ୍ଣ ନାମ)',
                          hintText: 'e.g. Ramesh Mohapatra',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // 2. Email Address Field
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

                    // 3. Password Field (Password & Sign Up modes)
                    if (_authMode != LoginAuthMode.magicLink) ...[
                      TextField(
                        controller: _passwordController,
                        obscureText: !_isPasswordVisible,
                        enabled: !_isLoading,
                        decoration: InputDecoration(
                          labelText: _authMode == LoginAuthMode.signUp
                              ? 'Password (Minimum 8 characters)'
                              : 'Password',
                          hintText: '••••••••',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _isPasswordVisible ? Icons.visibility_off : Icons.visibility,
                              color: AppColors.textSecondary,
                            ),
                            tooltip: _isPasswordVisible ? 'Hide password' : 'Show password',
                            onPressed: () {
                              setState(() {
                                _isPasswordVisible = !_isPasswordVisible;
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // 4. Confirm Password Field (Sign Up mode only)
                    if (_authMode == LoginAuthMode.signUp) ...[
                      TextField(
                        controller: _confirmPasswordController,
                        obscureText: !_isConfirmPasswordVisible,
                        enabled: !_isLoading,
                        decoration: InputDecoration(
                          labelText: 'Confirm Password',
                          hintText: '••••••••',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _isConfirmPasswordVisible ? Icons.visibility_off : Icons.visibility,
                              color: AppColors.textSecondary,
                            ),
                            tooltip: _isConfirmPasswordVisible ? 'Hide password' : 'Show password',
                            onPressed: () {
                              setState(() {
                                _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Self-Registration Strict Warning Banner
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(AppDimensions.radiusSmall),
                          border: Border.all(color: AppColors.outlineVariant),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.security_outlined, size: 18, color: AppColors.saffronPrimary),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Security Notice: New accounts start in an unapproved state. You will not have access to centers, prachar reports, or directories until a State Admin approves your role.',
                                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.35),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Forgot Password Link (Password Mode only)
                    if (_authMode == LoginAuthMode.password) ...[
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _isLoading ? null : _handleForgotPassword,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.saffronDark,
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(50, 30),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Forgot password?',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Primary Action Button
                    AppButton(
                      label: _authMode == LoginAuthMode.signUp
                          ? 'Create Account'
                          : (_authMode == LoginAuthMode.magicLink
                              ? (_magicLinkSent ? 'Resend Magic Link' : 'Send Magic Sign-In Link')
                              : 'Sign In'),
                      icon: _authMode == LoginAuthMode.signUp
                          ? Icons.person_add_rounded
                          : (_authMode == LoginAuthMode.magicLink ? Icons.send_rounded : Icons.login_rounded),
                      isLoading: _isLoading,
                      onPressed: () {
                        if (_authMode == LoginAuthMode.signUp) {
                          _handleSignUp();
                        } else if (_authMode == LoginAuthMode.magicLink) {
                          _handleSendMagicLink();
                        } else {
                          _handlePasswordSignIn();
                        }
                      },
                    ),

                    const SizedBox(height: 10),

                    // Secondary Mode Switchers
                    if (_authMode == LoginAuthMode.password) ...[
                      TextButton.icon(
                        onPressed: _isLoading ? null : () => _switchAuthMode(LoginAuthMode.magicLink),
                        icon: const Icon(Icons.link, size: 18),
                        label: const Text('Send magic link instead'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.saffronPrimary,
                          minimumSize: const Size.fromHeight(40),
                        ),
                      ),
                      TextButton(
                        onPressed: _isLoading ? null : () => _switchAuthMode(LoginAuthMode.signUp),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.textSecondary,
                          minimumSize: const Size.fromHeight(36),
                        ),
                        child: const Text(
                          'New coordinator? Create an account',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ] else if (_authMode == LoginAuthMode.magicLink) ...[
                      TextButton.icon(
                        onPressed: _isLoading ? null : () => _switchAuthMode(LoginAuthMode.password),
                        icon: const Icon(Icons.lock_outline, size: 18),
                        label: const Text('Sign in with password instead'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.saffronPrimary,
                          minimumSize: const Size.fromHeight(40),
                        ),
                      ),
                    ] else if (_authMode == LoginAuthMode.signUp) ...[
                      TextButton.icon(
                        onPressed: _isLoading ? null : () => _switchAuthMode(LoginAuthMode.password),
                        icon: const Icon(Icons.arrow_back, size: 18),
                        label: const Text('Already have an account? Sign in'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.saffronPrimary,
                          minimumSize: const Size.fromHeight(40),
                        ),
                      ),
                    ],

                    const SizedBox(height: 8),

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
