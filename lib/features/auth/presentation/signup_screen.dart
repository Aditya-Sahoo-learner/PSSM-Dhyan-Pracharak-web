// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - ROLE-BASED SIGN UP SCREEN
// ==============================================================================
// Simple, modern, mobile-friendly registration interface:
// 1. "Select Your Role" with 4 selectable role cards:
//    - State Admin (restricted: authorized creation only)
//    - District Lead (requires State Admin approval; pending status)
//    - Centre In-charge (direct registration with District & Centre)
//    - Master / Volunteer (direct registration with District & Assigned Centre)
// 2. Dynamically displays ONLY the fields required for the selected role.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/failure.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();

  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _centerNameController = TextEditingController();
  final _centerAddressController = TextEditingController();
  final _experienceController = TextEditingController();
  final _reasonController = TextEditingController();

  UserRole? _selectedRole;
  String _selectedDistrict = AppConstants.odishaDistricts.first;
  String? _selectedCenterId;
  bool _useExistingCenter = false;

  List<Map<String, dynamic>> _districtCenters = [];
  bool _loadingCenters = false;

  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isLoading = false;
  String? _errorMessage;
  String? _completedMessage;
  bool _isPendingDistrictLeadResult = false;

  @override
  void initState() {
    super.initState();
    _loadCentersForDistrict(_selectedDistrict);
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _centerNameController.dispose();
    _centerAddressController.dispose();
    _experienceController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _loadCentersForDistrict(String district) async {
    setState(() {
      _loadingCenters = true;
      _selectedCenterId = null;
    });
    final centers = await ref.read(authServiceProvider).fetchRegistrationCenters(district);
    if (!mounted) return;
    setState(() {
      _districtCenters = centers;
      _loadingCenters = false;
    });
  }

  void _onSelectRole(UserRole role) {
    setState(() {
      _selectedRole = role;
      _errorMessage = null;
      _completedMessage = null;
      _isPendingDistrictLeadResult = false;
      _selectedCenterId = null;
      _useExistingCenter = false;
    });
  }

  Future<void> _handleSignUp() async {
    final role = _selectedRole;
    if (role == null) {
      setState(() => _errorMessage = 'Please select your role first.');
      return;
    }
    if (role == UserRole.stateAdmin) {
      setState(() {
        _errorMessage =
            'State Admin accounts cannot be created via public registration. Please contact an authorized State Admin.';
      });
      return;
    }

    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) return;

    final fullName = _fullNameController.text.trim();
    final phone = _phoneController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    setState(() => _isLoading = true);

    try {
      final authService = ref.read(authServiceProvider);
      await authService.signUpWithPassword(
        email: email,
        password: password,
        fullName: fullName,
      );

      if (role == UserRole.volunteerMaster) {
        await authService.registerMasterVolunteer(
          fullName: fullName,
          phone: phone,
          district: _selectedDistrict,
          centerId: _selectedCenterId,
        );
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _completedMessage = 'Registration successful! Your Master / Volunteer account is ready. You can now sign in.';
        });
      } else if (role == UserRole.centerInCharge) {
        await authService.registerCenterIncharge(
          fullName: fullName,
          phone: phone,
          district: _selectedDistrict,
          existingCenterId: _useExistingCenter ? _selectedCenterId : null,
          centerName: _useExistingCenter ? null : _centerNameController.text.trim(),
          centerAddress: _useExistingCenter ? null : _centerAddressController.text.trim(),
        );
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _completedMessage = 'Registration successful! Your Centre In-charge account is ready. You can now sign in.';
        });
      } else if (role == UserRole.districtCoordinator) {
        await authService.submitDistrictLeadApplication(
          fullName: fullName,
          phone: phone,
          requestedDistrict: _selectedDistrict,
          organizationalExperience: _experienceController.text.trim(),
          applicationReason: _reasonController.text.trim(),
          state: 'Odisha',
        );
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _isPendingDistrictLeadResult = true;
          _completedMessage =
              'Your District Lead application has been submitted successfully. Your account is awaiting approval from the State Admin.';
        });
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
          _errorMessage = 'Registration failed. Please try again.';
          _isLoading = false;
        });
      }
    }
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: AppColors.pssmBluePrimary),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.surfaceLight,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD8E2EE)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.pssmBluePrimary, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.alertError),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pssmBlueSurface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded, color: AppColors.pssmBluePrimary),
                        tooltip: 'Back to Sign In',
                        onPressed: _isLoading ? null : () => context.go(RoutePaths.login),
                      ),
                      const SizedBox(width: 4),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Create Account',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              'PSSM Odisha – Dhyan Pracharak Portal',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.pssmBluePrimary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Completed State Card
                  if (_completedMessage != null)
                    _buildCompletionCard()
                  else ...[
                    // Role Selection Card Container
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLight,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFE3ECF7)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Select Your Role',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Choose the role that describes your responsibility in PSSM Odisha.',
                            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 16),

                          // 4 Selectable Role Cards
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth >= 460;
                              final cards = [
                                _RoleOptionCard(
                                  role: UserRole.volunteerMaster,
                                  title: 'Master / Volunteer',
                                  subtitle: 'Conduct sessions & submit field reports',
                                  icon: Icons.volunteer_activism_outlined,
                                  isSelected: _selectedRole == UserRole.volunteerMaster,
                                  onTap: () => _onSelectRole(UserRole.volunteerMaster),
                                ),
                                _RoleOptionCard(
                                  role: UserRole.centerInCharge,
                                  title: 'Centre In-charge',
                                  subtitle: 'Manage a Dhyana Kendra & operations',
                                  icon: Icons.temple_hindu_outlined,
                                  isSelected: _selectedRole == UserRole.centerInCharge,
                                  onTap: () => _onSelectRole(UserRole.centerInCharge),
                                ),
                                _RoleOptionCard(
                                  role: UserRole.districtCoordinator,
                                  title: 'District Lead',
                                  subtitle: 'Requires State Admin approval',
                                  icon: Icons.location_city_outlined,
                                  isSelected: _selectedRole == UserRole.districtCoordinator,
                                  onTap: () => _onSelectRole(UserRole.districtCoordinator),
                                ),
                                _RoleOptionCard(
                                  role: UserRole.stateAdmin,
                                  title: 'State Admin',
                                  subtitle: 'Authorized account creation only',
                                  icon: Icons.admin_panel_settings_outlined,
                                  isSelected: _selectedRole == UserRole.stateAdmin,
                                  onTap: () => _onSelectRole(UserRole.stateAdmin),
                                ),
                              ];

                              if (isWide) {
                                return Column(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: cards[0]),
                                        const SizedBox(width: 12),
                                        Expanded(child: cards[1]),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(child: cards[2]),
                                        const SizedBox(width: 12),
                                        Expanded(child: cards[3]),
                                      ],
                                    ),
                                  ],
                                );
                              }
                              return Column(
                                children: cards
                                    .map((c) => Padding(
                                          padding: const EdgeInsets.only(bottom: 10),
                                          child: c,
                                        ))
                                    .toList(),
                              );
                            },
                          ),

                          if (_selectedRole == UserRole.stateAdmin) ...[
                            const SizedBox(height: 20),
                            _buildStateAdminRestrictedNotice(),
                          ] else if (_selectedRole != null) ...[
                            const Divider(height: 32),
                            _buildRoleRegistrationForm(_selectedRole!),
                          ],
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // Link back to Sign In
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Already have an account? ',
                        style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
                      ),
                      TextButton(
                        key: const Key('signup_back_to_login'),
                        onPressed: _isLoading ? null : () => context.go(RoutePaths.login),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.pssmBluePrimary,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        child: const Text(
                          'Sign In',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStateAdminRestrictedNotice() {
    return Container(
      key: const Key('signup_state_admin_notice'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pssmBlueContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.pssmBlueBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.shield_outlined, color: AppColors.pssmBluePrimary, size: 22),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Authorized Account Creation Only',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.pssmBlueDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'State Admin accounts cannot be created through public registration. '
            'State Admin access is provisioned exclusively through a secure administrative process.',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.45),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => context.go(RoutePaths.login),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.pssmBluePrimary,
                side: const BorderSide(color: AppColors.pssmBluePrimary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Return to Sign In'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleRegistrationForm(UserRole role) {
    final unassignedCenters = _districtCenters.where((c) => c['has_incharge'] != true).toList();

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${role.displayName} Registration',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          if (role == UserRole.districtCoordinator) ...[
            const SizedBox(height: 4),
            const Text(
              'Your application will be reviewed by the State Admin before access is granted.',
              style: TextStyle(fontSize: 12, color: AppColors.pssmBluePrimary),
            ),
          ],
          const SizedBox(height: 16),

          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline, color: AppColors.alertError, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(fontSize: 13, color: AppColors.onErrorContainer),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Full Name
          TextFormField(
            key: const Key('signup_full_name'),
            controller: _fullNameController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: _inputDecoration(
              label: 'Full Name',
              hint: 'Enter your full name',
              icon: Icons.badge_outlined,
            ),
            validator: (val) =>
                (val == null || val.trim().isEmpty) ? 'Please enter your full name.' : null,
          ),
          const SizedBox(height: 14),

          // Mobile Number
          TextFormField(
            key: const Key('signup_phone'),
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            decoration: _inputDecoration(
              label: 'Mobile Number',
              hint: '10-digit mobile number',
              icon: Icons.phone_outlined,
            ),
            validator: (val) {
              final digits = (val ?? '').replaceAll(RegExp(r'\D'), '');
              if (digits.length < 10 || digits.length > 13) {
                return 'Please enter a valid 10-digit mobile number.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Email
          TextFormField(
            key: const Key('signup_email'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: _inputDecoration(
              label: 'Email Address',
              hint: 'name@example.com',
              icon: Icons.email_outlined,
            ),
            validator: (val) {
              final v = (val ?? '').trim();
              if (v.isEmpty || !v.contains('@') || !v.contains('.')) {
                return 'Please enter a valid email address.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Password
          TextFormField(
            key: const Key('signup_password'),
            controller: _passwordController,
            obscureText: !_isPasswordVisible,
            textInputAction: TextInputAction.next,
            decoration: _inputDecoration(
              label: 'Password',
              hint: 'Minimum 8 characters',
              icon: Icons.lock_outline_rounded,
              suffixIcon: IconButton(
                icon: Icon(
                  _isPasswordVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: AppColors.textSecondary,
                ),
                onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
              ),
            ),
            validator: (val) {
              if (val == null || val.length < 8) {
                return 'Password must be at least 8 characters long.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          // Confirm Password
          TextFormField(
            key: const Key('signup_confirm_password'),
            controller: _confirmPasswordController,
            obscureText: !_isConfirmPasswordVisible,
            textInputAction: TextInputAction.next,
            decoration: _inputDecoration(
              label: 'Confirm Password',
              hint: 'Re-enter your password',
              icon: Icons.lock_reset_outlined,
              suffixIcon: IconButton(
                icon: Icon(
                  _isConfirmPasswordVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: AppColors.textSecondary,
                ),
                onPressed: () => setState(() => _isConfirmPasswordVisible = !_isConfirmPasswordVisible),
              ),
            ),
            validator: (val) {
              if (val != _passwordController.text) {
                return 'Passwords do not match.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          // District Dropdown (Required for all 3 registrable roles)
          DropdownButtonFormField<String>(
            key: const Key('signup_district'),
            isExpanded: true,
            value: _selectedDistrict,
            decoration: _inputDecoration(
              label: 'District',
              hint: 'Select Odisha district',
              icon: Icons.map_outlined,
            ),
            items: AppConstants.odishaDistricts
                .map((d) => DropdownMenuItem(
                      value: d,
                      child: Text(d, overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (val) {
              if (val != null) {
                setState(() => _selectedDistrict = val);
                _loadCentersForDistrict(val);
              }
            },
          ),

          // Role-Specific Fields: Master / Volunteer -> Assigned Centre
          if (role == UserRole.volunteerMaster) ...[
            const SizedBox(height: 14),
            DropdownButtonFormField<String?>(
              key: const Key('signup_assigned_center'),
              isExpanded: true,
              value: _selectedCenterId,
              decoration: _inputDecoration(
                label: 'Assigned Centre',
                hint: _loadingCenters ? 'Loading centres...' : 'Select your Dhyana Kendra',
                icon: Icons.temple_hindu_outlined,
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('No specific centre yet (District-level)', overflow: TextOverflow.ellipsis),
                ),
                ..._districtCenters.map(
                  (c) => DropdownMenuItem<String?>(
                    value: c['id'] as String,
                    child: Text(c['name'] as String? ?? 'Kendra', overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (val) => setState(() => _selectedCenterId = val),
            ),
          ],

          // Role-Specific Fields: Centre In-charge -> Centre
          if (role == UserRole.centerInCharge) ...[
            const SizedBox(height: 14),
            if (unassignedCenters.isNotEmpty) ...[
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.pssmBluePrimary,
                title: const Text(
                  'Select an existing unassigned centre',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                value: _useExistingCenter,
                onChanged: (v) => setState(() {
                  _useExistingCenter = v;
                  _selectedCenterId = null;
                }),
              ),
            ],
            if (_useExistingCenter && unassignedCenters.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                key: const Key('signup_existing_center'),
                isExpanded: true,
                value: _selectedCenterId,
                decoration: _inputDecoration(
                  label: 'Centre',
                  hint: 'Choose an existing Kendra',
                  icon: Icons.temple_hindu_outlined,
                ),
                items: unassignedCenters
                    .map((c) => DropdownMenuItem<String>(
                          value: c['id'] as String,
                          child: Text(c['name'] as String? ?? 'Kendra', overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (val) => setState(() => _selectedCenterId = val),
                validator: (val) =>
                    (val == null || val.isEmpty) ? 'Please select a centre.' : null,
              ),
            ] else ...[
              TextFormField(
                key: const Key('signup_center_name'),
                controller: _centerNameController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: _inputDecoration(
                  label: 'Centre Name',
                  hint: 'e.g. Patia Pyramid Dhyana Kendra',
                  icon: Icons.temple_hindu_outlined,
                ),
                validator: (val) =>
                    (val == null || val.trim().isEmpty) ? 'Please enter the centre name.' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('signup_center_address'),
                controller: _centerAddressController,
                textInputAction: TextInputAction.next,
                decoration: _inputDecoration(
                  label: 'Centre Address',
                  hint: 'Locality / Landmark / Pin Code',
                  icon: Icons.location_on_outlined,
                ),
                validator: (val) =>
                    (val == null || val.trim().isEmpty) ? 'Please enter the centre address.' : null,
              ),
            ],
          ],

          // Role-Specific Fields: District Lead -> Application Details
          if (role == UserRole.districtCoordinator) ...[
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('signup_dl_experience'),
              controller: _experienceController,
              maxLines: 2,
              decoration: _inputDecoration(
                label: 'Seva & Meditation Experience',
                hint: 'Briefly share your PSSM / meditation experience',
                icon: Icons.history_edu_outlined,
              ),
              validator: (val) => (val == null || val.trim().isEmpty)
                  ? 'Please share your relevant seva experience.'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('signup_dl_reason'),
              controller: _reasonController,
              maxLines: 2,
              decoration: _inputDecoration(
                label: 'Reason for Applying',
                hint: 'Why would you like to serve as District Lead?',
                icon: Icons.edit_note_outlined,
              ),
              validator: (val) => (val == null || val.trim().isEmpty)
                  ? 'Please share your reason for applying.'
                  : null,
            ),
          ],

          const SizedBox(height: 22),

          // Submit Button
          SizedBox(
            height: 50,
            child: ElevatedButton(
              key: const Key('signup_submit_button'),
              onPressed: _isLoading ? null : _handleSignUp,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.pssmBluePrimary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                    )
                  : Text(
                      role == UserRole.districtCoordinator ? 'Submit Application' : 'Create Account',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletionCard() {
    return Container(
      key: const Key('signup_completion_card'),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.pssmBlueBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: _isPendingDistrictLeadResult
                  ? AppColors.pssmBlueContainer
                  : AppColors.meditationGreenContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              _isPendingDistrictLeadResult
                  ? Icons.hourglass_top_rounded
                  : Icons.check_circle_rounded,
              size: 38,
              color: _isPendingDistrictLeadResult
                  ? AppColors.pssmBluePrimary
                  : AppColors.meditationGreen,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _isPendingDistrictLeadResult ? 'Application Submitted' : 'Registration Complete',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _completedMessage ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                if (_isPendingDistrictLeadResult) {
                  context.go(RoutePaths.districtLeadStatus);
                } else {
                  context.go(RoutePaths.login);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.pssmBluePrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(_isPendingDistrictLeadResult ? 'View Application Status' : 'Go to Sign In'),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleOptionCard extends StatelessWidget {
  final UserRole role;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _RoleOptionCard({
    required this.role,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('role_card_${role.toDatabaseValue()}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.pssmBlueContainer : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppColors.pssmBluePrimary : const Color(0xFFD8E2EE),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.pssmBluePrimary : AppColors.pssmBlueSurface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 22,
                color: isSelected ? Colors.white : AppColors.pssmBluePrimary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? AppColors.pssmBlueDark : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle_rounded, color: AppColors.pssmBluePrimary, size: 20),
          ],
        ),
      ),
    );
  }
}
