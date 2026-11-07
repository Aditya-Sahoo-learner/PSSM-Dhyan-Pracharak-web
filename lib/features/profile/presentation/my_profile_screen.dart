// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MY PROFILE MANAGEMENT SCREEN
// ==============================================================================
//
// What this file does:
// Allows the logged-in user to view their account information and safely edit:
// - Full Name
// - Mobile Phone Number
//
// Security & Role Guard:
// - Users CANNOT change their own role, assigned district, assigned center, or
//   active status.
// - These administrative fields are locked with clear explanation text.
// - All updates are sent via `PeopleService.updateMyProfile` which touches ONLY
//   the `full_name` and `phone` columns in Supabase.
//
// Who can edit this:
// Safe to customize field labels, support contact notice, and button text marked with `[CUSTOMIZE HERE]`.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/people_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/role_badge.dart';

class MyProfileScreen extends ConsumerStatefulWidget {
  const MyProfileScreen({super.key});

  @override
  ConsumerState<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends ConsumerState<MyProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _phoneController;

  bool _isSaving = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _handleSave(String userId) async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final peopleService = ref.read(peopleServiceProvider);
      await peopleService.updateMyProfile(
        userId: userId,
        fullName: _nameController.text.trim(),
        phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
      );

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _successMessage = 'Profile updated successfully!';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your name and phone number have been updated.'),
          backgroundColor: AppColors.alertSuccess,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '').replaceAll('DatabaseFailure: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final isDemo = ref.watch(isDemoModeProvider);

    return AppScaffold(
      // [CUSTOMIZE HERE] Screen Title
      title: 'My Profile (ମୋର ପ୍ରୋଫାଇଲ୍)',
      child: userProfileAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.saffronPrimary),
        ),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: AppColors.alertError),
                const SizedBox(height: 12),
                Text('Error loading profile: $err'),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => ref.invalidate(currentUserProfileProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (user) {
          if (user == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('No profile found. Please sign in.'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context.go(RoutePaths.login),
                    child: const Text('Go to Login'),
                  ),
                ],
              ),
            );
          }

          // Populate controllers on first load
          if (_nameController.text.isEmpty && user.fullName.isNotEmpty) {
            _nameController.text = user.fullName;
          }
          if (_phoneController.text.isEmpty && (user.phoneNumber != null)) {
            _phoneController.text = user.phoneNumber!;
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: AppDimensions.screenPadding,
              children: [
                // Demo notice banner when running in demo mode
                if (isDemo)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.saffronContainer,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.3)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, size: 20, color: AppColors.onSaffronContainer),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Demo data — not saved. Profile changes previewed locally in memory.',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.onSaffronContainer),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Success Feedback Banner
                if (_successMessage != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.alertSuccess.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.alertSuccess),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_outline, color: AppColors.alertSuccess, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(_successMessage!, style: const TextStyle(color: AppColors.alertSuccess, fontSize: 13)),
                        ),
                      ],
                    ),
                  ),

                // Error Feedback Banner
                if (_errorMessage != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.alertError.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.alertError),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: AppColors.alertError, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(_errorMessage!, style: const TextStyle(color: AppColors.alertError, fontSize: 13)),
                        ),
                      ],
                    ),
                  ),

                // Top Profile Badge Card
                Card(
                  elevation: 0.8,
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: AppColors.saffronPrimary,
                          child: Text(
                            user.fullName.isNotEmpty ? user.fullName[0].toUpperCase() : 'P',
                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.fullName,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                user.email,
                                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                              ),
                              if (user.phoneNumber != null && user.phoneNumber!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  user.phoneNumber!,
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ],
                              const SizedBox(height: 8),
                              RoleBadge(role: user.role),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Section 1: Editable Safe Fields
                const Text(
                  'Personal Information (Safe to Edit)',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
                ),
                const SizedBox(height: 12),

                // Full Name field
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name *',
                    hintText: 'e.g. Ramesh Jena',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().length < 2) {
                      return 'Please enter your full name (at least 2 characters)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                // Phone Number field
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number',
                    hintText: '+91 94370 12345',
                    prefixIcon: Icon(Icons.phone_outlined),
                    helperText: 'Visible only to authorized District Coordinators and State Admins',
                  ),
                ),
                const SizedBox(height: 24),

                // Section 2: Administrative Locked Fields
                const Text(
                  'System Role & Assignments (Managed by State Admin)',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),

                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    children: [
                      _buildLockedField(
                        icon: Icons.badge_outlined,
                        label: 'Role',
                        value: user.role?.displayName ?? 'Pending Approval (ଅନୁମୋଦନ ବାକି)',
                        subValue: user.role?.odiaLabel,
                      ),
                      const Divider(height: 18),
                      _buildLockedField(
                        icon: Icons.location_city_outlined,
                        label: 'Assigned District',
                        value: user.assignedDistrict ?? 'All 30 Districts (Statewide)',
                        subValue: user.assignedDistrict == null ? 'State Administration' : null,
                      ),
                      const Divider(height: 18),
                      _buildLockedField(
                        icon: Icons.toggle_on_outlined,
                        label: 'Account Status',
                        value: user.isActive ? 'Active (କାର୍ଯ୍ୟକ୍ଷମ)' : 'Inactive (ନିଷ୍କ୍ରିୟ)',
                        color: user.isActive ? AppColors.alertSuccess : AppColors.alertError,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Note explaining why administrative fields are locked:
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lock_outline, size: 14, color: AppColors.textTertiary),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Role, District assignment, and Active status are governed by PostgreSQL Row Level Security. '
                          'To request a district transfer or role change, contact the PSSM Odisha State Admin.',
                          style: TextStyle(fontSize: 11, color: AppColors.textTertiary, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Save Profile Button
                AppButton(
                  label: 'Save Profile Changes (ସଂରକ୍ଷଣ)',
                  isLoading: _isSaving,
                  onPressed: _isSaving ? null : () => _handleSave(user.id),
                ),
                const SizedBox(height: 16),

                OutlinedButton(
                  onPressed: () => context.go(RoutePaths.dashboard),
                  child: const Text('Back to Dashboard'),
                ),
                const SizedBox(height: 48),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildLockedField({
    required IconData icon,
    required String label,
    required String value,
    String? subValue,
    Color? color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
              Text(
                value,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color ?? AppColors.textPrimary),
              ),
              if (subValue != null)
                Text(subValue, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            ],
          ),
        ),
        const Tooltip(
          message: 'Locked: Managed by PSSM State Administration',
          child: Icon(Icons.lock_outline, size: 16, color: AppColors.textTertiary),
        ),
      ],
    );
  }
}
