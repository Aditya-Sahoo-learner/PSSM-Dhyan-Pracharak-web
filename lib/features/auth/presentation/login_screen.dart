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
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/errors/failure.dart';
import '../../../models/app_user.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/centers_service.dart';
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
  final _phoneController = TextEditingController();
  final _centerNameController = TextEditingController();
  final _centerAddressController = TextEditingController();
  final _experienceController = TextEditingController();
  final _reasonController = TextEditingController();
  final _visionController = TextEditingController();
  final _additionalInfoController = TextEditingController();

  LoginAuthMode _authMode = LoginAuthMode.password;
  UserRole _selectedRegistrationRole = UserRole.volunteerMaster;
  String _selectedDistrict = AppConstants.odishaDistricts.first;
  String? _selectedCenterId;
  bool _isExistingCenter = false;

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
    _phoneController.dispose();
    _centerNameController.dispose();
    _centerAddressController.dispose();
    _experienceController.dispose();
    _reasonController.dispose();
    _visionController.dispose();
    _additionalInfoController.dispose();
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

        // Verify user approval status before routing to dashboard
        try {
          final profile = await ref.read(currentUserProfileProvider.future);
          if (!mounted) return;
          if (profile != null) {
            if (profile.isPendingDistrictCoordinator) {
              context.go(RoutePaths.dashboard);
              return;
            } else if (profile.accountStatus == AccountStatus.pendingApproval || (!profile.isActive && profile.role != null)) {
              context.go(RoutePaths.unapproved);
              return;
            } else if (profile.accountStatus == AccountStatus.rejected || profile.accountStatus == AccountStatus.suspended) {
              if (profile.isDistrictCoordinator) {
                context.go(RoutePaths.districtLeadStatus);
                return;
              }
              context.go(RoutePaths.restricted);
              return;
            }
          }
        } catch (_) {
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

  /// Four-Role Account Registration
  Future<void> _handleSignUp() async {
    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (_selectedRegistrationRole == UserRole.stateAdmin) {
      setState(() {
        _errorMessage = 'State Admin accounts cannot be created via public registration. Administrator accounts are provisioned exclusively through authorized setup or invitation from an existing State Admin.';
      });
      return;
    }

    if (fullName.isEmpty) {
      setState(() => _errorMessage = 'Please enter your full name.');
      return;
    }
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() => _errorMessage = 'Please enter a valid email address.');
      return;
    }
    if (phone.isEmpty) {
      setState(() => _errorMessage = 'Please enter your mobile phone number.');
      return;
    }
    if (password.length < 8) {
      setState(() => _errorMessage = 'Password must be at least 8 characters long.');
      return;
    }
    if (password != confirmPassword) {
      setState(() => _errorMessage = 'Passwords do not match. Please verify both fields.');
      return;
    }

    if (_selectedRegistrationRole == UserRole.centerInCharge) {
      if (_isExistingCenter) {
        if (_selectedCenterId == null || _selectedCenterId!.isEmpty) {
          setState(() => _errorMessage = 'Please select an existing Dhyana Kendra.');
          return;
        }
      } else {
        if (_centerNameController.text.trim().isEmpty) {
          setState(() => _errorMessage = 'Please enter the Kendra / Centre name.');
          return;
        }
        if (_centerAddressController.text.trim().isEmpty) {
          setState(() => _errorMessage = 'Please enter the Kendra address.');
          return;
        }
      }
    } else if (_selectedRegistrationRole == UserRole.districtCoordinator) {
      if (_experienceController.text.trim().isEmpty) {
        setState(() => _errorMessage = 'Please describe your relevant seva experience.');
        return;
      }
      if (_reasonController.text.trim().isEmpty) {
        setState(() => _errorMessage = 'Please share why you want to serve as District Coordinator.');
        return;
      }
      if (_visionController.text.trim().isEmpty) {
        setState(() => _errorMessage = 'Please describe your vision for developing meditation activities in the district.');
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      await authService.signUpWithPassword(
        email: email,
        password: password,
        fullName: fullName,
      );

      if (_selectedRegistrationRole == UserRole.volunteerMaster) {
        await authService.registerMasterVolunteer(
          fullName: fullName,
          phone: phone,
          district: _selectedDistrict,
          centerId: _selectedCenterId,
        );
        if (mounted) {
          context.go(RoutePaths.dashboard);
        }
      } else if (_selectedRegistrationRole == UserRole.centerInCharge) {
        if (_isExistingCenter) {
          await authService.registerCenterIncharge(
            fullName: fullName,
            phone: phone,
            district: _selectedDistrict,
            existingCenterId: _selectedCenterId,
          );
        } else {
          await authService.registerCenterIncharge(
            fullName: fullName,
            phone: phone,
            district: _selectedDistrict,
            centerName: _centerNameController.text.trim(),
            centerAddress: _centerAddressController.text.trim(),
            additionalInfo: _additionalInfoController.text.trim(),
          );
        }
        if (mounted) {
          context.go(RoutePaths.dashboard);
        }
      } else if (_selectedRegistrationRole == UserRole.districtCoordinator) {
        final combinedInfo = 'Vision: ${_visionController.text.trim()}${_additionalInfoController.text.trim().isNotEmpty ? '\n\nNotes: ${_additionalInfoController.text.trim()}' : ''}';
        await authService.submitDistrictLeadApplication(
          fullName: fullName,
          phone: phone,
          requestedDistrict: _selectedDistrict,
          organizationalExperience: _experienceController.text.trim(),
          applicationReason: _reasonController.text.trim(),
          additionalInfo: combinedInfo,
          state: 'Odisha',
        );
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
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to register account: $e';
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
    final centersAsync = ref.watch(centersListProvider(const CentersFilter()));
    final allCenters = centersAsync.valueOrNull ?? [];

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

                    // Role Selection Cards for Sign Up
                    if (_authMode == LoginAuthMode.signUp) ...[
                      const Text(
                        'Select Your Role (ଭୂମିକା ଚୟନ କରନ୍ତୁ):',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildRoleSelectionCard(
                        role: UserRole.volunteerMaster,
                        title: 'Master / Volunteer (ଧ୍ୟାନ ପ୍ରଚାରକ)',
                        subtitle: 'Conduct meditation sessions and submit field reports. Instant account activation.',
                        badgeText: 'Instant Access',
                        badgeColor: AppColors.meditationGreen,
                        icon: Icons.spa_outlined,
                      ),
                      const SizedBox(height: 8),
                      _buildRoleSelectionCard(
                        role: UserRole.centerInCharge,
                        title: 'Centre In-Charge (କେନ୍ଦ୍ର ପ୍ରଭାରୀ)',
                        subtitle: 'Manage local Dhyana Kendra operations, daily timings & programs. Instant account activation.',
                        badgeText: 'Instant Access',
                        badgeColor: AppColors.meditationGreen,
                        icon: Icons.location_city_outlined,
                      ),
                      const SizedBox(height: 8),
                      _buildRoleSelectionCard(
                        role: UserRole.districtCoordinator,
                        title: 'District Coordinator (ଜିଲ୍ଲା ସଂଯୋଜକ)',
                        subtitle: 'Oversee district-wide pyramid centers, volunteers & prachar. State Admin approval mandatory.',
                        badgeText: 'Approval Required',
                        badgeColor: Colors.amber.shade900,
                        icon: Icons.account_balance_outlined,
                      ),
                      const SizedBox(height: 20),
                    ],

                    // Form Fields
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

                    // 3. Mobile Number Field (Sign Up mode only)
                    if (_authMode == LoginAuthMode.signUp) ...[
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        enabled: !_isLoading,
                        decoration: const InputDecoration(
                          labelText: 'Mobile Number (ମୋବାଇଲ୍ ନମ୍ବର) *',
                          hintText: '+91 94370 12345',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // 4. District Selection (Sign Up mode only)
                    if (_authMode == LoginAuthMode.signUp) ...[
                      DropdownButtonFormField<String>(
                        initialValue: _selectedDistrict,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: _selectedRegistrationRole == UserRole.districtCoordinator
                              ? 'Requested District (ଆବେଦିତ ଜିଲ୍ଲା) *'
                              : 'District (ଜିଲ୍ଲା) *',
                          prefixIcon: const Icon(Icons.map_outlined),
                        ),
                        items: AppConstants.odishaDistricts.map((district) {
                          return DropdownMenuItem(
                            value: district,
                            child: Text(district),
                          );
                        }).toList(),
                        onChanged: _isLoading
                            ? null
                            : (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedDistrict = val;
                                    _selectedCenterId = null;
                                  });
                                }
                              },
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Role-Specific Fields: Master / Volunteer
                    if (_authMode == LoginAuthMode.signUp && _selectedRegistrationRole == UserRole.volunteerMaster) ...[
                      DropdownButtonFormField<String?>(
                        initialValue: _selectedCenterId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Meditation Center (କେନ୍ଦ୍ର) - Optional',
                          prefixIcon: Icon(Icons.temple_buddhist_outlined),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('None / Not Attached to a Center'),
                          ),
                          ...allCenters.where((c) => c.district.toLowerCase() == _selectedDistrict.toLowerCase()).map((c) {
                            return DropdownMenuItem<String?>(
                              value: c.id,
                              child: Text(c.name, overflow: TextOverflow.ellipsis),
                            );
                          }),
                        ],
                        onChanged: _isLoading
                            ? null
                            : (val) {
                                setState(() => _selectedCenterId = val);
                              },
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Role-Specific Fields: Centre In-Charge
                    if (_authMode == LoginAuthMode.signUp && _selectedRegistrationRole == UserRole.centerInCharge) ...[
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(child: Text('Existing Kendra')),
                              selected: _isExistingCenter,
                              onSelected: (sel) {
                                if (sel) setState(() => _isExistingCenter = true);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChip(
                              label: const Center(child: Text('Proposed Kendra')),
                              selected: !_isExistingCenter,
                              onSelected: (sel) {
                                if (sel) setState(() => _isExistingCenter = false);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (_isExistingCenter) ...[
                        DropdownButtonFormField<String?>(
                          initialValue: _selectedCenterId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Select Existing Kendra *',
                            prefixIcon: Icon(Icons.temple_buddhist_outlined),
                          ),
                          items: allCenters.where((c) => c.district.toLowerCase() == _selectedDistrict.toLowerCase()).map((c) {
                            return DropdownMenuItem<String?>(
                              value: c.id,
                              child: Text('${c.name} (${c.district})', overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: _isLoading
                              ? null
                              : (val) {
                                  setState(() => _selectedCenterId = val);
                                },
                        ),
                        const SizedBox(height: 16),
                      ] else ...[
                        TextField(
                          controller: _centerNameController,
                          enabled: !_isLoading,
                          decoration: const InputDecoration(
                            labelText: 'Centre / Kendra Name (କେନ୍ଦ୍ର ନାମ) *',
                            hintText: 'e.g. Maitreya Dhyana Kendra',
                            prefixIcon: Icon(Icons.home_work_outlined),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _centerAddressController,
                          enabled: !_isLoading,
                          decoration: const InputDecoration(
                            labelText: 'Centre Address (କେନ୍ଦ୍ର ଠିକଣା) *',
                            hintText: 'e.g. Near Jagannath Temple, Plot 42',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _additionalInfoController,
                          maxLines: 2,
                          enabled: !_isLoading,
                          decoration: const InputDecoration(
                            labelText: 'Additional Kendra Information (optional)',
                            hintText: 'Seating capacity, daily timings, facilities...',
                            prefixIcon: Icon(Icons.info_outline),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],

                    // Role-Specific Fields: District Coordinator
                    if (_authMode == LoginAuthMode.signUp && _selectedRegistrationRole == UserRole.districtCoordinator) ...[
                      TextField(
                        controller: _experienceController,
                        maxLines: 3,
                        enabled: !_isLoading,
                        decoration: const InputDecoration(
                          labelText: 'Relevant Seva Experience (ସେବା ଅନୁଭୂତି) *',
                          hintText: 'Years in meditation outreach, workshops conducted, leadership roles...',
                          prefixIcon: Icon(Icons.history_edu_outlined),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _reasonController,
                        maxLines: 3,
                        enabled: !_isLoading,
                        decoration: const InputDecoration(
                          labelText: 'Why do you want to serve as District Coordinator? (କାରଣ) *',
                          hintText: 'Reason for serving, alignment with PSSM Odisha mission...',
                          prefixIcon: Icon(Icons.lightbulb_outline),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _visionController,
                        maxLines: 3,
                        enabled: !_isLoading,
                        decoration: const InputDecoration(
                          labelText: 'Vision for developing meditation activities (ଦୃଷ୍ଟିକୋଣ) *',
                          hintText: 'Plans for establishing kendras, grassroots workshops, volunteer training...',
                          prefixIcon: Icon(Icons.visibility_outlined),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _additionalInfoController,
                        maxLines: 2,
                        enabled: !_isLoading,
                        decoration: const InputDecoration(
                          labelText: 'Additional Information (optional)',
                          hintText: 'Any other relevant seva or contacts...',
                          prefixIcon: Icon(Icons.notes_outlined),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Mandatory Approval Notice Banner
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(AppDimensions.radiusSmall),
                          border: Border.all(color: Colors.amber.shade300),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_outline, size: 20, color: Colors.amber.shade900),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Approval Notice: District Coordinator accounts require State Admin review and approval before district management features unlock. You will have immediate access to general PSSM features (Dashboard, Centers, Events, Reports) upon registration.',
                                style: TextStyle(fontSize: 12, color: Color(0xFF4E342E), height: 1.4),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                      // Password Field (Password & Sign Up modes)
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

                      // Confirm Password Field (Sign Up mode only)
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
                            ? (_selectedRegistrationRole == UserRole.districtCoordinator
                                ? 'Submit District Lead Application'
                                : (_selectedRegistrationRole == UserRole.centerInCharge
                                    ? 'Register Centre & In-Charge'
                                    : 'Register as Master / Volunteer'))
                            : (_authMode == LoginAuthMode.magicLink
                                ? (_magicLinkSent ? 'Resend Magic Link' : 'Send Magic Sign-In Link')
                                : 'Sign In'),
                        icon: _authMode == LoginAuthMode.signUp
                            ? (_selectedRegistrationRole == UserRole.districtCoordinator
                                ? Icons.send_rounded
                                : Icons.person_add_rounded)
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

  Widget _buildRoleSelectionCard({
    required UserRole role,
    required String title,
    required String subtitle,
    required String badgeText,
    required Color badgeColor,
    required IconData icon,
  }) {
    final isSelected = _selectedRegistrationRole == role;

    return InkWell(
      onTap: _isLoading
          ? null
          : () {
              setState(() {
                _selectedRegistrationRole = role;
                _errorMessage = null;
              });
            },
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.saffronContainer.withValues(alpha: 0.25) : AppColors.surfaceVariant.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.saffronPrimary : AppColors.outlineVariant,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.saffronPrimary : AppColors.surfaceVariant,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 20,
                color: isSelected ? Colors.white : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? AppColors.saffronDark : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badgeText,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: badgeColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
