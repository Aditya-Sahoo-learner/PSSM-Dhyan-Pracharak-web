// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - STATE ADMIN USER MANAGEMENT & ONBOARDING
// ==============================================================================
//
// What this file does:
// Provides the complete administrative interface for State Administrators:
// 1. User Directory Tab:
//    - View, search, and filter all registered coordinators and members statewide.
//    - Update full name, phone, role, district assignment, center assignment,
//      and active/inactive status.
//    - Enforces self-protection guards (an admin cannot deactivate themselves or
//      remove their own admin status if zero active admins remain).
// 2. Pending Invitations Tab:
//    - View pre-approved coordinator onboarding requests.
//    - Revoke pending invitations if no longer needed.
//    - Explains passwordless magic link onboarding in clear, beginner-friendly terms.
// 3. Security Audit Log Tab:
//    - View an immutable, chronological trail of all administrative actions.
// 4. Invite Coordinator Workflow:
//    - Pre-approve coordinators by email, full name, role, and district/center.
//
// Why it is needed:
// Eliminates the need to manually edit Supabase database tables, enforces strict
// validation on role assignments, and ensures total transparency across PSSM Odisha.
//
// Who can edit this:
// Safe to customize visible labels, dialog helper text, and filter lists.
// Do NOT bypass role checks or confirmation dialogs without developer help.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/errors/failure.dart';
import '../../../models/app_user.dart';
import '../../../models/center_model.dart';
import '../../../models/coordinator_invitation_model.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/admin_user_service.dart';
import '../../../services/auth_service.dart';
import '../../../services/centers_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';
import '../../../shared/widgets/role_badge.dart';
import '../../../shared/widgets/secure_image_widget.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Search and Filter State for Users Tab
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedDistrict = 'All Districts';
  UserRole? _selectedRoleFilter;
  AccountStatus? _selectedAccountStatusFilter;
  AdminUsersSortBy _selectedSortBy = AdminUsersSortBy.newest;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  AdminUsersFilter get _currentFilter {
    final currentUser = ref.read(currentUserProfileProvider).valueOrNull;
    final scopedDistrict = (currentUser != null && !currentUser.isStateAdmin)
        ? currentUser.assignedDistrict
        : (_selectedDistrict == 'All Districts' ? null : _selectedDistrict);
    return AdminUsersFilter(
      searchQuery: _searchQuery.trim().isEmpty ? null : _searchQuery.trim(),
      district: scopedDistrict,
      role: _selectedRoleFilter,
      accountStatus: _selectedAccountStatusFilter,
      sortBy: _selectedSortBy,
    );
  }

  // ============================================================================
  // DIALOG: INVITE / ADD COORDINATOR
  // ============================================================================
  // What this does:
  // Pre-approves a new coordinator with an appointed role and district/center.
  // When the coordinator signs in using Magic Link, their account auto-activates.
  void _showInviteCoordinatorDialog(BuildContext context) {
    final formKey = GlobalKey<FormState>();
    final emailController = TextEditingController();
    final nameController = TextEditingController();
    final phoneController = TextEditingController();

    UserRole selectedRole = UserRole.districtCoordinator;
    String? selectedDistrict = AppConstants.odishaDistricts.first;
    CenterModel? selectedCenter;
    bool isSubmitting = false;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final centersAsync = ref.watch(centersListProvider(const CentersFilter()));
            final centers = centersAsync.valueOrNull ?? [];

            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.person_add_alt_1_rounded, color: AppColors.saffronDark),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Invite Coordinator\n(ସଂଯୋଜକ ଆମନ୍ତ୍ରଣ)',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Informational Notice on Passwordless Magic Link
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.meditationGreen.withValues(alpha: 0.3)),
                          ),
                          child: const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.info_outline, size: 20, color: AppColors.meditationGreen),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Passwordless Onboarding: Pre-approving stores their permissions. When the person logs in using this exact email via Magic Link, their account activates automatically.',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF1B5E20)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Email Address Field
                        TextFormField(
                          controller: emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Coordinator Email Address *',
                            hintText: 'e.g. coordinator@gmail.com',
                            prefixIcon: Icon(Icons.email_outlined),
                            border: OutlineInputBorder(),
                          ),
                          validator: (val) {
                            final clean = val?.trim().toLowerCase() ?? '';
                            if (clean.isEmpty) return 'Email address is required.';
                            if (!clean.contains('@') || !clean.contains('.')) return 'Enter a valid email address.';
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // Full Name Field
                        TextFormField(
                          controller: nameController,
                          decoration: const InputDecoration(
                            labelText: 'Full Name (ପୂର୍ଣ୍ଣ ନାମ) *',
                            hintText: 'e.g. Dr. Ramesh Jena',
                            prefixIcon: Icon(Icons.badge_outlined),
                            border: OutlineInputBorder(),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty ? 'Full name is required.' : null,
                        ),
                        const SizedBox(height: 14),

                        // Phone Number Field
                        TextFormField(
                          controller: phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone Number (Optional)',
                            hintText: '+91 94370 12345',
                            prefixIcon: Icon(Icons.phone_outlined),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Role Selection
                        DropdownButtonFormField<UserRole>(
                          initialValue: selectedRole,
                          decoration: const InputDecoration(
                            labelText: 'Appointed Role *',
                            prefixIcon: Icon(Icons.admin_panel_settings_outlined),
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: UserRole.districtCoordinator,
                              child: Text('District Coordinator (ଜିଲ୍ଲା ସଂଯୋଜକ)'),
                            ),
                            DropdownMenuItem(
                              value: UserRole.centerInCharge,
                              child: Text('Center In-charge (କେନ୍ଦ୍ର ଦାୟିତ୍ୱ)'),
                            ),
                            DropdownMenuItem(
                              value: UserRole.volunteerMaster,
                              child: Text('Master / Volunteer (ସାଧକ / ସ୍ୱେଚ୍ଛାସେବୀ)'),
                            ),
                            DropdownMenuItem(
                              value: UserRole.stateAdmin,
                              child: Text('State Administrator (ରାଜ୍ୟ ପ୍ରଶାସକ)'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() {
                                selectedRole = val;
                                if (selectedRole == UserRole.stateAdmin) {
                                  selectedDistrict = null;
                                  selectedCenter = null;
                                } else {
                                  selectedDistrict ??= AppConstants.odishaDistricts.first;
                                }
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 14),

                        // District Selection (Mandatory for DC, optional for volunteer/in-charge)
                        if (selectedRole != UserRole.stateAdmin) ...[
                          DropdownButtonFormField<String>(
                            initialValue: selectedDistrict,
                            decoration: InputDecoration(
                              labelText: selectedRole == UserRole.districtCoordinator
                                  ? 'Assigned District (ନିର୍ଦ୍ଧାରିତ ଜିଲ୍ଲା) *'
                                  : 'District (ଜିଲ୍ଲା)',
                              prefixIcon: const Icon(Icons.location_on_outlined),
                              border: const OutlineInputBorder(),
                            ),
                            items: AppConstants.odishaDistricts.map((d) {
                              return DropdownMenuItem(value: d, child: Text(d));
                            }).toList(),
                            onChanged: (val) {
                              setDialogState(() => selectedDistrict = val);
                            },
                            validator: (val) {
                              if (selectedRole == UserRole.districtCoordinator && (val == null || val.isEmpty)) {
                                return 'District is required for District Coordinators.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Center Selection (Mandatory for Center In-charge)
                        if (selectedRole == UserRole.centerInCharge) ...[
                          DropdownButtonFormField<CenterModel>(
                            initialValue: selectedCenter,
                            decoration: const InputDecoration(
                              labelText: 'Assigned Dhyana Kendra *',
                              prefixIcon: Icon(Icons.temple_buddhist_outlined),
                              border: OutlineInputBorder(),
                            ),
                            items: centers.map((c) {
                              return DropdownMenuItem(
                                value: c,
                                child: Text('${c.name} (${c.district})', overflow: TextOverflow.ellipsis),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setDialogState(() {
                                selectedCenter = val;
                                if (val != null) {
                                  selectedDistrict = val.district;
                                }
                              });
                            },
                            validator: (val) {
                              if (val == null) {
                                return 'Please select a Dhyana Kendra.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  icon: isSubmitting
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check_circle_outline),
                  label: const Text('Pre-approve & Invite'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.saffronPrimary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDialogState(() => isSubmitting = true);

                          try {
                            final service = ref.read(adminUserServiceProvider);
                            await service.inviteCoordinator(
                              email: emailController.text.trim().toLowerCase(),
                              fullName: nameController.text.trim(),
                              phone: phoneController.text.trim().isEmpty ? null : phoneController.text.trim(),
                              role: selectedRole,
                              assignedDistrict: selectedDistrict,
                              assignedCenterId: selectedCenter?.id,
                              assignedCenterName: selectedCenter?.name,
                            );

                            if (!context.mounted) return;
                            Navigator.pop(dialogCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Pre-approved ${emailController.text.trim()} as ${selectedRole.label}.'),
                                backgroundColor: AppColors.meditationGreen,
                              ),
                            );
                          } catch (e) {
                            setDialogState(() => isSubmitting = false);
                            final message = e is Failure ? e.message : e.toString();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(message), backgroundColor: AppColors.alertError),
                            );
                          }
                        },
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ============================================================================
  // DIALOG: EDIT USER ROLE, ASSIGNMENT & STATUS
  // ============================================================================
  // What this does:
  // Allows the State Admin to update a coordinator's details and role permissions.
  // Enforces self-protection to ensure an admin cannot lock themselves out.
  void _showEditUserDialog(BuildContext context, AppUser user, AppUser currentAdmin) {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: user.fullName);
    final phoneController = TextEditingController(text: user.phoneNumber ?? '');

    UserRole selectedRole = user.role ?? UserRole.volunteerMaster;
    String? selectedDistrict = user.assignedDistrict ?? AppConstants.odishaDistricts.first;
    String? selectedCenterId = user.assignedCenterId;
    bool isActive = user.isActive;
    bool isSaving = false;

    final isSelf = user.id == currentAdmin.id;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final centersAsync = ref.watch(centersListProvider(const CentersFilter()));
            final centers = centersAsync.valueOrNull ?? [];

            return AlertDialog(
              title: Row(
                children: [
                  const Icon(Icons.manage_accounts_outlined, color: AppColors.saffronDark),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Edit User Profile & Role', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        Text(user.email, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.normal)),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Self-protection notice if editing own account
                        if (isSelf)
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF3E0),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.security, size: 18, color: Colors.deepOrange),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Self-Protection Guard: You are editing your own State Admin profile. Deactivation and self-demotion are locked.',
                                    style: TextStyle(fontSize: 11.5, color: Color(0xFFE65100), fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Unique Member ID (Immutable)
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.saffronContainer,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.verified, size: 16, color: AppColors.saffronDark),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Unique Member ID (Immutable)', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                    Text(
                                      user.memberId ?? 'Pending Approval (Generated on activation)',
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.onSaffronContainer),
                                    ),
                                  ],
                                ),
                              ),
                              const Tooltip(
                                message: 'Member ID is generated strictly by database sequence and is immutable.',
                                child: Icon(Icons.lock_outline, size: 16, color: AppColors.textTertiary),
                              ),
                            ],
                          ),
                        ),

                        // Full Name
                        TextFormField(
                          controller: nameController,
                          decoration: const InputDecoration(
                            labelText: 'Full Name *',
                            prefixIcon: Icon(Icons.badge_outlined),
                            border: OutlineInputBorder(),
                          ),
                          validator: (val) => val == null || val.trim().isEmpty ? 'Full name is required.' : null,
                        ),
                        const SizedBox(height: 14),

                        // Phone Number
                        TextFormField(
                          controller: phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone Number',
                            prefixIcon: Icon(Icons.phone_outlined),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Role Selection
                        DropdownButtonFormField<UserRole>(
                          initialValue: selectedRole,
                          decoration: const InputDecoration(
                            labelText: 'Role (ଭୂମିକା) *',
                            prefixIcon: Icon(Icons.admin_panel_settings_outlined),
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: UserRole.districtCoordinator,
                              child: Text('District Coordinator (ଜିଲ୍ଲା ସଂଯୋଜକ)'),
                            ),
                            DropdownMenuItem(
                              value: UserRole.centerInCharge,
                              child: Text('Center In-charge (କେନ୍ଦ୍ର ଦାୟିତ୍ୱ)'),
                            ),
                            DropdownMenuItem(
                              value: UserRole.volunteerMaster,
                              child: Text('Master / Volunteer (ସାଧକ / ସ୍ୱେଚ୍ଛାସେବୀ)'),
                            ),
                            DropdownMenuItem(
                              value: UserRole.stateAdmin,
                              child: Text('State Administrator (ରାଜ୍ୟ ପ୍ରଶାସକ)'),
                            ),
                          ],
                          onChanged: (isSelf && selectedRole == UserRole.stateAdmin)
                              ? null // Disable self-demotion from admin
                              : (val) {
                                  if (val != null) {
                                    setDialogState(() {
                                      selectedRole = val;
                                      if (selectedRole == UserRole.stateAdmin) {
                                        selectedDistrict = null;
                                        selectedCenterId = null;
                                      } else {
                                        selectedDistrict ??= AppConstants.odishaDistricts.first;
                                      }
                                    });
                                  }
                                },
                        ),
                        const SizedBox(height: 14),

                        // District Selection
                        if (selectedRole != UserRole.stateAdmin) ...[
                          DropdownButtonFormField<String>(
                            initialValue: selectedDistrict,
                            decoration: InputDecoration(
                              labelText: selectedRole == UserRole.districtCoordinator
                                  ? 'Assigned District *'
                                  : 'District',
                              prefixIcon: const Icon(Icons.location_on_outlined),
                              border: const OutlineInputBorder(),
                            ),
                            items: AppConstants.odishaDistricts.map((d) {
                              return DropdownMenuItem(value: d, child: Text(d));
                            }).toList(),
                            onChanged: (val) {
                              setDialogState(() => selectedDistrict = val);
                            },
                            validator: (val) {
                              if (selectedRole == UserRole.districtCoordinator && (val == null || val.isEmpty)) {
                                return 'District is required for District Coordinators.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Center Selection (For Center In-charge)
                        if (selectedRole == UserRole.centerInCharge) ...[
                          DropdownButtonFormField<String>(
                            initialValue: selectedCenterId,
                            decoration: const InputDecoration(
                              labelText: 'Assigned Dhyana Kendra *',
                              prefixIcon: Icon(Icons.temple_buddhist_outlined),
                              border: OutlineInputBorder(),
                            ),
                            items: centers.map((c) {
                              return DropdownMenuItem(
                                value: c.id,
                                child: Text('${c.name} (${c.district})', overflow: TextOverflow.ellipsis),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setDialogState(() {
                                selectedCenterId = val;
                                final matchingCenter = centers.where((c) => c.id == val).firstOrNull;
                                if (matchingCenter != null) {
                                  selectedDistrict = matchingCenter.district;
                                }
                              });
                            },
                            validator: (val) {
                              if (val == null || val.isEmpty) {
                                return 'Please assign a Dhyana Kendra.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Active / Inactive Status Switch
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Account Active Status', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          subtitle: Text(
                            isActive
                                ? 'Active: User can log in and submit reports.'
                                : 'Inactive: User access is suspended.',
                            style: TextStyle(
                              fontSize: 12,
                              color: isActive ? AppColors.meditationGreen : AppColors.alertError,
                            ),
                          ),
                          value: isActive,
                          onChanged: isSelf
                              ? null // Cannot deactivate self
                              : (val) => setDialogState(() => isActive = val),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  icon: isSaving
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_outlined),
                  label: const Text('Save Changes'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.saffronPrimary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;

                          // Confirmation step for major changes (role, district, or deactivation)
                          final roleChanged = selectedRole != user.role;
                          final statusChanged = isActive != user.isActive;
                          final districtChanged = selectedDistrict != user.assignedDistrict;

                          if (roleChanged || statusChanged || districtChanged) {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (confirmCtx) => AlertDialog(
                                title: const Text('Confirm Permission Change'),
                                content: Text(
                                  'Are you sure you want to update permissions for ${user.fullName}?\n\n'
                                  '${roleChanged ? "• Role: ${user.role?.label ?? 'None'} → ${selectedRole.label}\n" : ""}'
                                  '${districtChanged ? "• District: ${user.assignedDistrict ?? 'None'} → ${selectedDistrict ?? 'None'}\n" : ""}'
                                  '${statusChanged ? "• Status: ${user.isActive ? 'Active' : 'Inactive'} → ${isActive ? 'Active' : 'Inactive'}\n" : ""}'
                                  '\nThis action will be permanently recorded in the administrative audit log.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(confirmCtx, false),
                                    child: const Text('Go Back'),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: statusChanged && !isActive ? AppColors.alertError : AppColors.saffronPrimary,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () => Navigator.pop(confirmCtx, true),
                                    child: const Text('Confirm & Apply'),
                                  ),
                                ],
                              ),
                            );

                            if (confirmed != true) return;
                          }

                          setDialogState(() => isSaving = true);

                          try {
                            final service = ref.read(adminUserServiceProvider);
                            await service.updateUserProfile(
                              targetUserId: user.id,
                              fullName: nameController.text.trim(),
                              phone: phoneController.text.trim().isEmpty ? null : phoneController.text.trim(),
                              role: selectedRole,
                              assignedDistrict: selectedDistrict,
                              assignedCenterId: selectedCenterId,
                              isActive: isActive,
                            );

                            if (!context.mounted) return;
                            Navigator.pop(dialogCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Updated profile for ${nameController.text.trim()}.'),
                                backgroundColor: AppColors.meditationGreen,
                              ),
                            );
                          } catch (e) {
                            setDialogState(() => isSaving = false);
                            final message = e is Failure ? e.message : e.toString();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(message), backgroundColor: AppColors.alertError),
                              );
                            }
                          }
                        },
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ============================================================================
  // DIALOG: REVOKE INVITATION
  // ============================================================================
  Future<void> _handleRevokeInvitation(BuildContext context, CoordinatorInvitationModel inv) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Pre-approval?'),
        content: Text(
          'Are you sure you want to cancel the coordinator invitation for ${inv.fullName} (${inv.email})?\n\n'
          'They will no longer receive coordinator access upon signing in.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep Invitation')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertError, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel Invitation'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      final service = ref.read(adminUserServiceProvider);
      await service.revokeInvitation(inv.id);

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cancelled invitation for ${inv.email}.'),
          backgroundColor: AppColors.alertWarning,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      final message = e is Failure ? e.message : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.alertError),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final canAccess = currentUser != null && currentUser.canApproveCenterIncharges;
    final isDemo = ref.watch(isDemoModeProvider);

    // -------------------------------------------------------------------------
    // 1. Permission Guard: State Admins & District Leads (for In-charges)
    // -------------------------------------------------------------------------
    if (!canAccess) {
      return AppScaffold(
        title: 'Manage Users & Roles',
        child: Center(
          child: Padding(
            padding: AppDimensions.screenPadding,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFEBEE),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.admin_panel_settings_outlined, size: 56, color: Color(0xFFC62828)),
                ),
                const SizedBox(height: 20),
                const Text(
                  'State Administrator Access Required',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                const Text(
                  'User management, role assignment, and coordinator onboarding are restricted to active State Administrators across Odisha.\n\nDistrict Coordinators may view member contact details in the People Directory.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 24),
                AppButton(
                  label: 'Return to Dashboard',
                  icon: Icons.dashboard_outlined,
                  onPressed: () => context.go(RoutePaths.dashboard),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return AppScaffold(
      title: 'Manage Users & Roles (ବ୍ୟବହାରକାରୀ)',
      actions: [
        IconButton(
          tooltip: 'Role Change Audit Trail (ଇତିହାସ)',
          icon: const Icon(Icons.history_edu_rounded),
          onPressed: () => _showAuditLogsDialog(context),
        ),
        IconButton(
          tooltip: 'Coordinator Invitations (ଆମନ୍ତ୍ରଣ)',
          icon: const Icon(Icons.mail_outline_rounded),
          onPressed: () => _showInvitationsDialog(context),
        ),
        IconButton(
          tooltip: 'District Lead Applications',
          icon: const Icon(Icons.verified_user_rounded),
          onPressed: () => context.go(RoutePaths.adminDistrictLeads),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.saffronPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Invite Coordinator'),
        onPressed: () => _showInviteCoordinatorDialog(context),
      ),
      child: Column(
        children: [
          // Demo Mode Banner
          if (isDemo)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: AppColors.saffronContainer,
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 18, color: AppColors.onSaffronContainer),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Demo Mode: Role changes, onboarding invites, and audit logs are simulated in local memory.',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.onSaffronContainer),
                    ),
                  ),
                ],
              ),
            ),

          // Tab Bar with 5 User Management Tabs
          TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: AppColors.saffronDark,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.saffronPrimary,
            indicatorWeight: 3,
            tabs: const [
              Tab(icon: Icon(Icons.people_alt_outlined), text: 'All Users (ସମସ୍ତ)'),
              Tab(icon: Icon(Icons.pending_actions_rounded), text: 'Pending Approvals (ଅନୁମୋଦନ)'),
              Tab(icon: Icon(Icons.check_circle_outline), text: 'Active Users (ସକ୍ରିୟ)'),
              Tab(icon: Icon(Icons.pause_circle_outline), text: 'Suspended (ସ୍ଥଗିତ)'),
              Tab(icon: Icon(Icons.cancel_outlined), text: 'Rejected (ଅଗ୍ରାହ୍ୟ)'),
            ],
          ),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildAllUsersTab(context, currentUser),
                _buildPendingApprovalsTab(context, currentUser),
                _buildActiveUsersTab(context, currentUser),
                _buildSuspendedUsersTab(context, currentUser),
                _buildRejectedApplicationsTab(context, currentUser),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // DIALOG: DEDICATED CHANGE ROLE DIALOG (ALL USERS)
  // ============================================================================
  void _showChangeRoleDialog(BuildContext context, AppUser targetUser, AppUser currentAdmin) {
    if (targetUser.id == currentAdmin.id) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.shield_outlined, color: AppColors.alertError),
              SizedBox(width: 8),
              Text('Action Restricted'),
            ],
          ),
          content: const Text(
            'Security Guard: State Administrators cannot change their own user role. '
            'This policy prevents accidental loss of administrative governance.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    final reasonController = TextEditingController();
    UserRole selectedRole = targetUser.role ?? UserRole.volunteerMaster;
    String? selectedDistrict = targetUser.assignedDistrict ?? AppConstants.odishaDistricts.first;
    String? selectedCenterId = targetUser.assignedCenterId;
    bool isConfirmed = false;
    bool isSaving = false;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final centersAsync = ref.watch(centersListProvider(const CentersFilter()));
            final centers = centersAsync.valueOrNull ?? [];
            final filteredCenters = centers
                .where((c) => c.district.toLowerCase() == (selectedDistrict ?? '').toLowerCase())
                .toList();

            return AlertDialog(
              title: Row(
                children: [
                  const Icon(Icons.published_with_changes_rounded, color: AppColors.saffronDark),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Change User Role\n(ଭୂମିକା ପରିବର୍ତ୍ତନ)',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          targetUser.fullName,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.normal),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // User Info Card (Read-only)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVariant.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text('User: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  Expanded(child: Text(targetUser.fullName, style: const TextStyle(fontSize: 13))),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Text('Email: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  Expanded(child: Text(targetUser.email, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Text('Current Role: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  RoleBadge(role: targetUser.role),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // New Role Dropdown
                        DropdownButtonFormField<UserRole>(
                          initialValue: selectedRole,
                          decoration: const InputDecoration(
                            labelText: 'New Role (ନୂତନ ଭୂମିକା) *',
                            prefixIcon: Icon(Icons.badge_outlined),
                            border: OutlineInputBorder(),
                          ),
                          items: UserRole.values.map((r) {
                            return DropdownMenuItem(
                              value: r,
                              child: Text(r.label),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() {
                                selectedRole = val;
                                if (selectedRole == UserRole.districtCoordinator && (selectedDistrict == null || selectedDistrict!.isEmpty)) {
                                  selectedDistrict = AppConstants.odishaDistricts.first;
                                }
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 14),

                        // District Selection (Mandatory for District Coordinator, required for Center In-charge)
                        if (selectedRole == UserRole.districtCoordinator || selectedRole == UserRole.centerInCharge) ...[
                          DropdownButtonFormField<String>(
                            initialValue: selectedDistrict,
                            decoration: InputDecoration(
                              labelText: selectedRole == UserRole.districtCoordinator
                                  ? 'Assigned District (ନିର୍ଦ୍ଧାରିତ ଜିଲ୍ଲା) *'
                                  : 'District (ଜିଲ୍ଲା) *',
                              prefixIcon: const Icon(Icons.location_on_outlined),
                              border: const OutlineInputBorder(),
                            ),
                            items: AppConstants.odishaDistricts.map((d) {
                              return DropdownMenuItem(value: d, child: Text(d));
                            }).toList(),
                            onChanged: (val) {
                              setDialogState(() {
                                selectedDistrict = val;
                                selectedCenterId = null;
                              });
                            },
                            validator: (val) {
                              if (val == null || val.isEmpty) {
                                return 'District assignment is mandatory.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Center Selection (Mandatory for Center In-charge)
                        if (selectedRole == UserRole.centerInCharge) ...[
                          DropdownButtonFormField<String>(
                            initialValue: selectedCenterId,
                            decoration: const InputDecoration(
                              labelText: 'Assigned Dhyana Kendra *',
                              prefixIcon: Icon(Icons.temple_buddhist_outlined),
                              border: OutlineInputBorder(),
                            ),
                            items: filteredCenters.map((c) {
                              return DropdownMenuItem(
                                value: c.id,
                                child: Text('${c.name} (${c.district})', overflow: TextOverflow.ellipsis),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setDialogState(() => selectedCenterId = val);
                            },
                            validator: (val) {
                              if (val == null || val.isEmpty) {
                                return 'A Centre In-charge must be assigned to an active Kendra.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Mandatory Reason for Role Change
                        TextFormField(
                          controller: reasonController,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Reason for Role Change (କାରଣ) *',
                            hintText: 'e.g. Appointed as District Coordinator by State Committee...',
                            prefixIcon: Icon(Icons.notes_outlined),
                            border: OutlineInputBorder(),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Reason for role change is mandatory.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),

                        // Confirmation Checkbox
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: isConfirmed,
                          title: const Text(
                            'I confirm this role transition according to PSSM Odisha guidelines.',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Permissions will update immediately and be recorded in the security audit trail.',
                            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                          onChanged: (val) => setDialogState(() => isConfirmed = val ?? false),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  icon: isSaving
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check_circle_outline),
                  label: const Text('Apply Role Change'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.saffronPrimary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: (isSaving || !isConfirmed)
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDialogState(() => isSaving = true);

                          try {
                            final service = ref.read(adminUserServiceProvider);
                            await service.changeUserRole(
                              targetUserId: targetUser.id,
                              newRole: selectedRole,
                              assignedDistrict: selectedDistrict,
                              assignedCenterId: selectedCenterId,
                              reason: reasonController.text.trim(),
                            );

                            if (!context.mounted) return;
                            Navigator.pop(dialogCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Role for ${targetUser.fullName} changed to ${selectedRole.label}.'),
                                backgroundColor: AppColors.meditationGreen,
                              ),
                            );
                          } catch (e) {
                            setDialogState(() => isSaving = false);
                            final message = e is Failure ? e.message : e.toString();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(message), backgroundColor: AppColors.alertError),
                              );
                            }
                          }
                        },
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ============================================================================
  // DIALOG: APPROVE USER / APPLICATION
  // ============================================================================
  void _showApproveUserDialog(BuildContext context, AppUser targetUser, AppUser currentAdmin) {
    String? assignedDistrict = targetUser.assignedDistrict ?? AppConstants.odishaDistricts.first;
    bool isSubmitting = false;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.check_circle_outline, color: AppColors.meditationGreen),
                  SizedBox(width: 10),
                  Text('Approve Account'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Are you sure you want to approve and activate the account for ${targetUser.fullName}?'),
                  const SizedBox(height: 12),
                  Text('Role: ${targetUser.role?.label ?? "Master / Volunteer"}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: assignedDistrict,
                    decoration: const InputDecoration(
                      labelText: 'Confirmed Assigned District *',
                      prefixIcon: Icon(Icons.location_on_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: AppConstants.odishaDistricts.map((d) {
                      return DropdownMenuItem(value: d, child: Text(d));
                    }).toList(),
                    onChanged: (val) => setDialogState(() => assignedDistrict = val),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.meditationGreen, foregroundColor: Colors.white),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          setDialogState(() => isSubmitting = true);
                          try {
                            final service = ref.read(adminUserServiceProvider);
                            await service.approveUser(
                              targetUserId: targetUser.id,
                              assignedDistrict: assignedDistrict,
                              notes: 'Approved by State Admin ${currentAdmin.fullName}',
                            );
                            if (!context.mounted) return;
                            Navigator.pop(dialogCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Account for ${targetUser.fullName} approved and activated.'),
                                backgroundColor: AppColors.meditationGreen,
                              ),
                            );
                          } catch (e) {
                            setDialogState(() => isSubmitting = false);
                            final message = e is Failure ? e.message : e.toString();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(message), backgroundColor: AppColors.alertError),
                              );
                            }
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Confirm Approval'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ============================================================================
  // DIALOG: REJECT USER / APPLICATION
  // ============================================================================
  void _showRejectUserDialog(BuildContext context, AppUser targetUser, AppUser currentAdmin) {
    final reasonController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isSubmitting = false;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.cancel_outlined, color: AppColors.alertError),
                  SizedBox(width: 10),
                  Text('Reject Application'),
                ],
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Provide the official rejection reason for ${targetUser.fullName}. This reason will be displayed to the applicant when they sign in.'),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: reasonController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Rejection Reason (କାରଣ) *',
                        hintText: 'e.g. Existing active coordinator already appointed for this district...',
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'A rejection reason is mandatory.';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertError, foregroundColor: Colors.white),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDialogState(() => isSubmitting = true);
                          try {
                            final service = ref.read(adminUserServiceProvider);
                            await service.rejectUser(
                              targetUserId: targetUser.id,
                              rejectionReason: reasonController.text.trim(),
                            );
                            if (!context.mounted) return;
                            Navigator.pop(dialogCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Application for ${targetUser.fullName} has been rejected.'),
                                backgroundColor: AppColors.alertWarning,
                              ),
                            );
                          } catch (e) {
                            setDialogState(() => isSubmitting = false);
                            final message = e is Failure ? e.message : e.toString();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(message), backgroundColor: AppColors.alertError),
                              );
                            }
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Confirm Rejection'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ============================================================================
  // DIALOG: USER DETAILS MODAL
  // ============================================================================
  void _showUserDetailsDialog(BuildContext context, AppUser user) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.account_circle_outlined, color: AppColors.saffronDark),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  user.fullName,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailRow('Email Address', user.email),
                  _buildDetailRow('Phone Number', user.phoneNumber ?? 'Not provided'),
                  _buildDetailRow('Member ID', user.memberId ?? 'Pending activation'),
                  _buildDetailRow('Current Role', user.role?.label ?? 'None'),
                  _buildDetailRow('District', user.assignedDistrict ?? 'Not assigned'),
                  if (user.assignedCenterId != null)
                    _buildDetailRow('Assigned Kendra', user.assignedCenterId!),
                  _buildDetailRow('Account Status', user.accountStatus.label),
                  _buildDetailRow('Registration Date', user.createdAt != null ? '${user.createdAt!.day}/${user.createdAt!.month}/${user.createdAt!.year}' : 'N/A'),
                  if (user.rejectionReason != null && user.rejectionReason!.isNotEmpty) ...[
                    const Divider(height: 18),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Rejection Reason:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(user.rejectionReason!, style: TextStyle(fontSize: 12.5, color: Colors.red.shade900)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // SUSPEND & REACTIVATE ACTIONS
  // ============================================================================
  Future<void> _handleSuspendUser(BuildContext context, AppUser user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Suspend User Account?'),
        content: Text('Are you sure you want to suspend access for ${user.fullName} (${user.email})? They will not be able to log in.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertError, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Suspend Account'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      final service = ref.read(adminUserServiceProvider);
      await service.updateUserProfile(
        targetUserId: user.id,
        fullName: user.fullName,
        phone: user.phoneNumber,
        role: user.role ?? UserRole.volunteerMaster,
        assignedDistrict: user.assignedDistrict,
        assignedCenterId: user.assignedCenterId,
        isActive: false,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Suspended ${user.fullName}.'), backgroundColor: AppColors.alertWarning),
      );
    } catch (e) {
      if (!context.mounted) return;
      final message = e is Failure ? e.message : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.alertError),
      );
    }
  }

  Future<void> _handleReactivateUser(BuildContext context, AppUser user) async {
    try {
      final service = ref.read(adminUserServiceProvider);
      await service.updateUserProfile(
        targetUserId: user.id,
        fullName: user.fullName,
        phone: user.phoneNumber,
        role: user.role ?? UserRole.volunteerMaster,
        assignedDistrict: user.assignedDistrict,
        assignedCenterId: user.assignedCenterId,
        isActive: true,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reactivated account for ${user.fullName}.'), backgroundColor: AppColors.meditationGreen),
      );
    } catch (e) {
      if (!context.mounted) return;
      final message = e is Failure ? e.message : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.alertError),
      );
    }
  }

  // ============================================================================
  // TAB 1: ALL USERS DIRECTORY
  // ============================================================================
  Widget _buildAllUsersTab(BuildContext context, AppUser currentAdmin) {
    final usersAsync = ref.watch(adminUsersListProvider(_currentFilter));

    return Column(
      children: [
        _buildFiltersHeader(showStatusFilter: true),
        Expanded(
          child: usersAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.saffronPrimary),
            ),
            error: (err, _) => Center(
              child: Text('Failed to load users: $err', style: const TextStyle(color: AppColors.alertError)),
            ),
            data: (users) {
              if (users.isEmpty) {
                return const EmptyStateCard(
                  title: 'No Users Found',
                  message: 'No registered coordinators or members match your filter conditions.',
                  icon: Icons.person_search_outlined,
                );
              }

              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(adminUsersListProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return _buildUserCard(
                      context: context,
                      user: user,
                      currentAdmin: currentAdmin,
                      actions: [
                        ElevatedButton.icon(
                          icon: const Icon(Icons.published_with_changes_rounded, size: 14),
                          label: const Text('CHANGE ROLE', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.saffronPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          onPressed: () => _showChangeRoleDialog(context, user, currentAdmin),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.edit_outlined, size: 14),
                          label: const Text('Edit Profile', style: TextStyle(fontSize: 11.5)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.saffronDark,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          ),
                          onPressed: () => _showEditUserDialog(context, user, currentAdmin),
                        ),
                        const SizedBox(width: 6),
                        TextButton(
                          onPressed: () => _showUserDetailsDialog(context, user),
                          child: const Text('Details', style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ============================================================================
  // TAB 2: PENDING APPROVALS
  // ============================================================================
  Widget _buildPendingApprovalsTab(BuildContext context, AppUser currentAdmin) {
    final pendingFilter = _currentFilter.copyWith(accountStatus: AccountStatus.pendingApproval);
    final usersAsync = ref.watch(adminUsersListProvider(pendingFilter));

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.amber.shade300),
          ),
          child: const Row(
            children: [
              Icon(Icons.gavel_rounded, size: 20, color: Colors.amber),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Pending Coordinator Applications: Review District Coordinator applications. Approving unlocks district management permissions immediately.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF4E342E)),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: usersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator(color: AppColors.saffronPrimary)),
            error: (err, _) => Center(child: Text('Failed to load pending users: $err', style: const TextStyle(color: AppColors.alertError))),
            data: (users) {
              if (users.isEmpty) {
                return const EmptyStateCard(
                  title: 'No Pending Approvals',
                  message: 'All coordinator applications have been reviewed.',
                  icon: Icons.check_circle_outline,
                );
              }

              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(adminUsersListProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return _buildUserCard(
                      context: context,
                      user: user,
                      currentAdmin: currentAdmin,
                      actions: [
                        ElevatedButton.icon(
                          icon: const Icon(Icons.check_circle_outline, size: 14),
                          label: const Text('Approve', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.meditationGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          onPressed: () => _showApproveUserDialog(context, user, currentAdmin),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.cancel_outlined, size: 14),
                          label: const Text('Reject', style: TextStyle(fontSize: 11.5)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.alertError,
                            side: const BorderSide(color: AppColors.alertError),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          ),
                          onPressed: () => _showRejectUserDialog(context, user, currentAdmin),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => _showUserDetailsDialog(context, user),
                          child: const Text('View Details', style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ============================================================================
  // TAB 3: ACTIVE USERS
  // ============================================================================
  Widget _buildActiveUsersTab(BuildContext context, AppUser currentAdmin) {
    final activeFilter = _currentFilter.copyWith(accountStatus: AccountStatus.active, isActive: true);
    final usersAsync = ref.watch(adminUsersListProvider(activeFilter));

    return Column(
      children: [
        _buildFiltersHeader(showStatusFilter: false),
        Expanded(
          child: usersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator(color: AppColors.saffronPrimary)),
            error: (err, _) => Center(child: Text('Failed to load active users: $err', style: const TextStyle(color: AppColors.alertError))),
            data: (users) {
              if (users.isEmpty) {
                return const EmptyStateCard(
                  title: 'No Active Users Found',
                  message: 'No active users match your search and filter criteria.',
                  icon: Icons.person_off_outlined,
                );
              }

              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(adminUsersListProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    final isSelf = user.id == currentAdmin.id;

                    return _buildUserCard(
                      context: context,
                      user: user,
                      currentAdmin: currentAdmin,
                      actions: [
                        ElevatedButton.icon(
                          icon: const Icon(Icons.published_with_changes_rounded, size: 14),
                          label: const Text('CHANGE ROLE', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.saffronPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          onPressed: () => _showChangeRoleDialog(context, user, currentAdmin),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.edit_outlined, size: 14),
                          label: const Text('Edit', style: TextStyle(fontSize: 11.5)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.saffronDark,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          ),
                          onPressed: () => _showEditUserDialog(context, user, currentAdmin),
                        ),
                        if (!isSelf) ...[
                          const SizedBox(width: 6),
                          TextButton(
                            onPressed: () => _handleSuspendUser(context, user),
                            child: const Text('Suspend', style: TextStyle(fontSize: 11.5, color: Colors.deepOrange)),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ============================================================================
  // TAB 4: SUSPENDED USERS
  // ============================================================================
  Widget _buildSuspendedUsersTab(BuildContext context, AppUser currentAdmin) {
    final suspendedFilter = _currentFilter.copyWith(accountStatus: AccountStatus.suspended);
    final usersAsync = ref.watch(adminUsersListProvider(suspendedFilter));

    return Column(
      children: [
        Expanded(
          child: usersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator(color: AppColors.saffronPrimary)),
            error: (err, _) => Center(child: Text('Failed to load suspended users: $err', style: const TextStyle(color: AppColors.alertError))),
            data: (users) {
              if (users.isEmpty) {
                return const EmptyStateCard(
                  title: 'No Suspended Users',
                  message: 'No coordinator or member accounts are currently suspended.',
                  icon: Icons.check_circle_outline,
                );
              }

              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(adminUsersListProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return _buildUserCard(
                      context: context,
                      user: user,
                      currentAdmin: currentAdmin,
                      actions: [
                        ElevatedButton.icon(
                          icon: const Icon(Icons.play_circle_outline, size: 14),
                          label: const Text('Reactivate', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.meditationGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          onPressed: () => _handleReactivateUser(context, user),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.published_with_changes_rounded, size: 14),
                          label: const Text('CHANGE ROLE', style: TextStyle(fontSize: 11.5)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.saffronPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          ),
                          onPressed: () => _showChangeRoleDialog(context, user, currentAdmin),
                        ),
                        const SizedBox(width: 6),
                        TextButton(
                          onPressed: () => _showUserDetailsDialog(context, user),
                          child: const Text('Details', style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ============================================================================
  // TAB 5: REJECTED APPLICATIONS
  // ============================================================================
  Widget _buildRejectedApplicationsTab(BuildContext context, AppUser currentAdmin) {
    final rejectedFilter = _currentFilter.copyWith(accountStatus: AccountStatus.rejected);
    final usersAsync = ref.watch(adminUsersListProvider(rejectedFilter));

    return Column(
      children: [
        Expanded(
          child: usersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator(color: AppColors.saffronPrimary)),
            error: (err, _) => Center(child: Text('Failed to load rejected users: $err', style: const TextStyle(color: AppColors.alertError))),
            data: (users) {
              if (users.isEmpty) {
                return const EmptyStateCard(
                  title: 'No Rejected Applications',
                  message: 'No coordinator applications have been rejected.',
                  icon: Icons.assignment_turned_in_outlined,
                );
              }

              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(adminUsersListProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return _buildUserCard(
                      context: context,
                      user: user,
                      currentAdmin: currentAdmin,
                      actions: [
                        ElevatedButton.icon(
                          icon: const Icon(Icons.refresh_rounded, size: 14),
                          label: const Text('Reconsider & Approve', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.meditationGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          onPressed: () => _showApproveUserDialog(context, user, currentAdmin),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => _showUserDetailsDialog(context, user),
                          child: const Text('View Reason & Details', style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ============================================================================
  // REUSABLE USER CARD COMPONENT
  // ============================================================================
  Widget _buildUserCard({
    required BuildContext context,
    required AppUser user,
    required AppUser currentAdmin,
    required List<Widget> actions,
  }) {
    final isSelf = user.id == currentAdmin.id;

    Color statusColor;
    String statusText;
    switch (user.accountStatus) {
      case AccountStatus.active:
        statusColor = const Color(0xFF2E7D32);
        statusText = 'Active';
        break;
      case AccountStatus.pendingApproval:
        statusColor = Colors.amber.shade900;
        statusText = 'Pending Approval';
        break;
      case AccountStatus.suspended:
        statusColor = Colors.deepOrange;
        statusText = 'Suspended';
        break;
      case AccountStatus.rejected:
        statusColor = AppColors.alertError;
        statusText = 'Rejected';
        break;
      case AccountStatus.revoked:
        statusColor = Colors.blueGrey;
        statusText = 'Revoked';
        break;
    }

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: user.isActive ? Colors.grey.shade200 : AppColors.alertError.withValues(alpha: 0.3),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Avatar, Name, Status Pill & Self Tag
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SecureImageWidget(
                  storagePath: user.photoPath,
                  fallbackInitials: user.fullName.isNotEmpty ? user.fullName[0].toUpperCase() : '?',
                  canEdit: false,
                  isCircle: true,
                  radius: 22,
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
                              user.fullName,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                            ),
                          ),
                          if (isSelf)
                            Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade100,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('You', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.brown)),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Email with tap-to-copy
                      InkWell(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: user.email));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Copied ${user.email}'), duration: const Duration(seconds: 1)),
                          );
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.email_outlined, size: 13, color: AppColors.textSecondary),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                user.email,
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (user.phoneNumber != null && user.phoneNumber!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(Icons.phone_outlined, size: 13, color: AppColors.textSecondary),
                            const SizedBox(width: 4),
                            Text(user.phoneNumber!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          ],
                        ),
                      ],
                      if (user.memberId != null) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(Icons.verified, size: 13, color: AppColors.saffronDark),
                            const SizedBox(width: 4),
                            Text(
                              user.memberId!,
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.saffronDark),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 18),

            // Middle Row: Role, District, Assigned Center, Registration Date
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                RoleBadge(role: user.role),
                if (user.assignedDistrict != null && user.assignedDistrict!.isNotEmpty)
                  Text(
                    '• ${user.assignedDistrict!}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                if (user.assignedCenterId != null)
                  Text(
                    '• Center: ${user.assignedCenterId}',
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                Text(
                  '• Reg: ${user.createdAt != null ? '${user.createdAt!.day}/${user.createdAt!.month}/${user.createdAt!.year}' : 'N/A'}',
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),

            // If rejection reason exists, display banner
            if (user.rejectionReason != null && user.rejectionReason!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 14, color: Colors.red),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Reason: ${user.rejectionReason!}',
                        style: TextStyle(fontSize: 11.5, color: Colors.red.shade900),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Actions Row
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: actions),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================================
  // FILTERS HEADER WIDGET
  // ============================================================================
  Widget _buildFiltersHeader({required bool showStatusFilter}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      color: AppColors.surfaceLight,
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search by name, email, or phone...',
              prefixIcon: const Icon(Icons.search, color: AppColors.saffronPrimary),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
            ),
            onChanged: (val) => setState(() => _searchQuery = val),
          ),
          const SizedBox(height: 8),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                DropdownButton<String>(
                  value: _selectedDistrict,
                  underline: const SizedBox(),
                  style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                  items: ['All Districts', ...AppConstants.odishaDistricts].map((d) {
                    return DropdownMenuItem(value: d, child: Text(d));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedDistrict = val);
                  },
                ),
                const SizedBox(width: 12),

                DropdownButton<UserRole?>(
                  value: _selectedRoleFilter,
                  hint: const Text('All Roles', style: TextStyle(fontSize: 13)),
                  underline: const SizedBox(),
                  style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                  items: [
                    const DropdownMenuItem<UserRole?>(value: null, child: Text('All Roles')),
                    ...UserRole.values.map((r) {
                      return DropdownMenuItem<UserRole?>(value: r, child: Text(r.label));
                    }),
                  ],
                  onChanged: (val) => setState(() => _selectedRoleFilter = val),
                ),
                const SizedBox(width: 12),

                if (showStatusFilter) ...[
                  DropdownButton<AccountStatus?>(
                    value: _selectedAccountStatusFilter,
                    hint: const Text('All Status', style: TextStyle(fontSize: 13)),
                    underline: const SizedBox(),
                    style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                    items: [
                      const DropdownMenuItem<AccountStatus?>(value: null, child: Text('All Status')),
                      ...AccountStatus.values.map((s) {
                        return DropdownMenuItem<AccountStatus?>(value: s, child: Text(s.label));
                      }),
                    ],
                    onChanged: (val) => setState(() => _selectedAccountStatusFilter = val),
                  ),
                  const SizedBox(width: 12),
                ],

                DropdownButton<AdminUsersSortBy>(
                  value: _selectedSortBy,
                  underline: const SizedBox(),
                  style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                  items: AdminUsersSortBy.values.map((s) {
                    return DropdownMenuItem(value: s, child: Text(s.label));
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedSortBy = val);
                  },
                ),

                if (_selectedDistrict != 'All Districts' || _selectedRoleFilter != null || _selectedAccountStatusFilter != null || _searchQuery.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  TextButton.icon(
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Reset', style: TextStyle(fontSize: 12)),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {
                        _searchQuery = '';
                        _selectedDistrict = 'All Districts';
                        _selectedRoleFilter = null;
                        _selectedAccountStatusFilter = null;
                        _selectedSortBy = AdminUsersSortBy.newest;
                      });
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // DIALOG: ROLE CHANGE AUDIT TRAIL
  // ============================================================================
  void _showAuditLogsDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return Consumer(
          builder: (context, ref, _) {
            final auditsAsync = ref.watch(adminRoleChangeAuditsProvider);

            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.history_edu_rounded, color: AppColors.saffronDark),
                  SizedBox(width: 10),
                  Text('Role Change Audit Trail (ଇତିହାସ)'),
                ],
              ),
              content: SizedBox(
                width: 600,
                height: 480,
                child: auditsAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator(color: AppColors.saffronPrimary)),
                  error: (err, _) => Center(child: Text('Failed to load audit logs: $err', style: const TextStyle(color: AppColors.alertError))),
                  data: (audits) {
                    if (audits.isEmpty) {
                      return const EmptyStateCard(
                        title: 'No Role Changes Recorded',
                        message: 'All coordinator roles are currently at their default assignments.',
                        icon: Icons.history_toggle_off,
                      );
                    }

                    return ListView.separated(
                      itemCount: audits.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final audit = audits[index];
                        return Card(
                          elevation: 0,
                          color: AppColors.surfaceVariant.withValues(alpha: 0.4),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        audit.userName ?? audit.userId,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                      ),
                                    ),
                                    Text(
                                      audit.formattedDate,
                                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    RoleBadge(role: audit.previousRole),
                                    const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 6),
                                      child: Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.saffronDark),
                                    ),
                                    RoleBadge(role: audit.newRole),
                                  ],
                                ),
                                if (audit.newDistrict != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'District: ${audit.newDistrict!}',
                                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                  ),
                                ],
                                const SizedBox(height: 4),
                                Text(
                                  'Reason: ${audit.reason}',
                                  style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Changed by: ${audit.changedByName ?? audit.changedBy}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ============================================================================
  // DIALOG: PENDING COORDINATOR INVITATIONS
  // ============================================================================
  void _showInvitationsDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return Consumer(
          builder: (context, ref, _) {
            final invitationsAsync = ref.watch(adminInvitationsProvider);

            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.mail_outline_rounded, color: AppColors.saffronDark),
                  SizedBox(width: 10),
                  Text('Coordinator Invitations (ଆମନ୍ତ୍ରଣ)'),
                ],
              ),
              content: SizedBox(
                width: 540,
                height: 440,
                child: invitationsAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator(color: AppColors.saffronPrimary)),
                  error: (err, _) => Center(child: Text('Failed to load invitations: $err', style: const TextStyle(color: AppColors.alertError))),
                  data: (invitations) {
                    if (invitations.isEmpty) {
                      return const EmptyStateCard(
                        title: 'No Pending Invitations',
                        message: 'All invited coordinators have claimed their accounts, or none have been pre-approved yet.',
                        icon: Icons.mark_email_read_outlined,
                      );
                    }

                    return ListView.separated(
                      itemCount: invitations.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final inv = invitations[index];
                        return Card(
                          elevation: 1,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(inv.email, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: inv.isClaimed ? Colors.green.shade50 : Colors.amber.shade50,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        inv.isClaimed ? 'Claimed' : 'Pending',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: inv.isClaimed ? Colors.green.shade800 : Colors.amber.shade900),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text('Appointed: ${inv.fullName}', style: const TextStyle(fontSize: 12.5)),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    RoleBadge(role: inv.role),
                                    if (inv.assignedDistrict != null) ...[
                                      const SizedBox(width: 8),
                                      Text('• ${inv.assignedDistrict!}', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                                    ],
                                    const Spacer(),
                                    if (inv.isPending)
                                      TextButton(
                                        onPressed: () {
                                          Navigator.pop(dialogCtx);
                                          _handleRevokeInvitation(context, inv);
                                        },
                                        child: const Text('Cancel Invite', style: TextStyle(fontSize: 11.5, color: AppColors.alertError)),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
