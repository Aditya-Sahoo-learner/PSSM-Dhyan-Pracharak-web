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
  bool? _selectedActiveFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  AdminUsersFilter get _currentFilter {
    return AdminUsersFilter(
      searchQuery: _searchQuery.trim().isEmpty ? null : _searchQuery.trim(),
      district: _selectedDistrict == 'All Districts' ? null : _selectedDistrict,
      role: _selectedRoleFilter,
      isActive: _selectedActiveFilter,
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
    final isStateAdmin = currentUser?.isStateAdmin == true;
    final isDemo = ref.watch(isDemoModeProvider);

    // -------------------------------------------------------------------------
    // 1. Permission Guard: Only active State Admins can access this area
    // -------------------------------------------------------------------------
    if (!isStateAdmin) {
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

          // Tab Bar
          TabBar(
            controller: _tabController,
            labelColor: AppColors.saffronDark,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.saffronPrimary,
            indicatorWeight: 3,
            tabs: const [
              Tab(icon: Icon(Icons.people_alt_outlined), text: 'Users & Roles'),
              Tab(icon: Icon(Icons.mail_outline_rounded), text: 'Invitations'),
              Tab(icon: Icon(Icons.history_outlined), text: 'Security Audit Log'),
            ],
          ),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildUsersTab(context, currentUser!),
                _buildInvitationsTab(context),
                _buildAuditLogsTab(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // TAB 1: USERS & ROLES DIRECTORY
  // ============================================================================
  Widget _buildUsersTab(BuildContext context, AppUser currentAdmin) {
    final usersAsync = ref.watch(adminUsersListProvider(_currentFilter));

    return Column(
      children: [
        // Search & Filters Header
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          color: AppColors.surfaceLight,
          child: Column(
            children: [
              // Search Input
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

              // Filter Dropdowns Row
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    // District Dropdown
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

                    // Role Filter Dropdown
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

                    // Active Status Dropdown
                    DropdownButton<bool?>(
                      value: _selectedActiveFilter,
                      hint: const Text('All Status', style: TextStyle(fontSize: 13)),
                      underline: const SizedBox(),
                      style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                      items: const [
                        DropdownMenuItem<bool?>(value: null, child: Text('All Status')),
                        DropdownMenuItem<bool?>(value: true, child: Text('Active Only')),
                        DropdownMenuItem<bool?>(value: false, child: Text('Inactive Only')),
                      ],
                      onChanged: (val) => setState(() => _selectedActiveFilter = val),
                    ),

                    if (_selectedDistrict != 'All Districts' || _selectedRoleFilter != null || _selectedActiveFilter != null) ...[
                      const SizedBox(width: 8),
                      TextButton.icon(
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Reset', style: TextStyle(fontSize: 12)),
                        onPressed: () {
                          setState(() {
                            _selectedDistrict = 'All Districts';
                            _selectedRoleFilter = null;
                            _selectedActiveFilter = null;
                          });
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),

        // User Cards List
        Expanded(
          child: usersAsync.when(
            loading: () => const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppColors.saffronPrimary),
                  SizedBox(height: 12),
                  Text('Loading coordinators and members...', style: TextStyle(color: AppColors.textSecondary)),
                ],
              ),
            ),
            error: (err, _) => Center(
              child: Padding(
                padding: AppDimensions.screenPadding,
                child: Text('Failed to load users: $err', style: const TextStyle(color: AppColors.alertError)),
              ),
            ),
            data: (users) {
              if (users.isEmpty) {
                return const EmptyStateCard(
                  title: 'No Coordinators or Members Found',
                  message: 'No users match your active search and filter conditions.',
                  icon: Icons.person_search_outlined,
                );
              }

              return RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(adminUsersListProvider);
                },
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                  itemCount: users.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    final isSelf = user.id == currentAdmin.id;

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
                                  radius: 20,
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
                                          // Active / Inactive Status Chip
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: user.isActive ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              user.isActive ? 'Active' : 'Inactive',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: user.isActive ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      // Email address with tap-to-copy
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
                            const Divider(height: 20),

                            // Bottom Row: Role Badge, District, and Edit Button
                            Row(
                              children: [
                                RoleBadge(role: user.role),
                                const SizedBox(width: 8),
                                if (user.assignedDistrict != null && user.assignedDistrict!.isNotEmpty)
                                  Expanded(
                                    child: Text(
                                      '• ${user.assignedDistrict!}',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  )
                                else
                                  const Spacer(),
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.edit_outlined, size: 15),
                                  label: const Text('Edit Role', style: TextStyle(fontSize: 12)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.saffronDark,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  ),
                                  onPressed: () => _showEditUserDialog(context, user, currentAdmin),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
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
  // TAB 2: PENDING COORDINATOR INVITATIONS
  // ============================================================================
  Widget _buildInvitationsTab(BuildContext context) {
    final invitationsAsync = ref.watch(adminInvitationsProvider);

    return Column(
      children: [
        // Information Banner
        Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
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
                  'Pre-approved coordinators will activate their accounts automatically upon signing in via email Magic Link. No passwords required.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF1B5E20)),
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: invitationsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: AppColors.saffronPrimary),
            ),
            error: (err, _) => Center(
              child: Text('Failed to load invitations: $err', style: const TextStyle(color: AppColors.alertError)),
            ),
            data: (invitations) {
              if (invitations.isEmpty) {
                return const EmptyStateCard(
                  title: 'No Pending Invitations',
                  message: 'All invited coordinators have claimed their accounts, or none have been pre-approved yet.',
                  icon: Icons.mark_email_read_outlined,
                );
              }

              return RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(adminInvitationsProvider);
                },
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  itemCount: invitations.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final inv = invitations[index];

                    Color statusBg = const Color(0xFFFFF3E0);
                    Color statusFg = Colors.deepOrange;
                    String statusLabel = 'Pending Login';

                    if (inv.isClaimed) {
                      statusBg = const Color(0xFFE8F5E9);
                      statusFg = const Color(0xFF2E7D32);
                      statusLabel = 'Claimed';
                    } else if (inv.isRevoked) {
                      statusBg = const Color(0xFFFFEBEE);
                      statusFg = const Color(0xFFC62828);
                      statusLabel = 'Revoked';
                    }

                    return Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(14.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.mail_outline_rounded, size: 20, color: AppColors.saffronPrimary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    inv.email,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: statusBg,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusFg),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text('Appointed to: ${inv.fullName}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            if (inv.phoneNumber != null)
                              Text('Phone: ${inv.phoneNumber}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                RoleBadge(role: inv.role),
                                const SizedBox(width: 8),
                                if (inv.assignedDistrict != null)
                                  Expanded(
                                    child: Text(
                                      '• ${inv.assignedDistrict!}',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  )
                                else
                                  const Spacer(),
                                if (inv.isPending)
                                  TextButton.icon(
                                    icon: const Icon(Icons.cancel_outlined, size: 15, color: AppColors.alertError),
                                    label: const Text('Cancel Invite', style: TextStyle(fontSize: 12, color: AppColors.alertError)),
                                    onPressed: () => _handleRevokeInvitation(context, inv),
                                  ),
                              ],
                            ),
                            const Divider(height: 16),
                            Text(
                              'Pre-approved on ${inv.formattedDate}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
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
  // TAB 3: IMMUTABLE ADMINISTRATIVE AUDIT LOG
  // ============================================================================
  Widget _buildAuditLogsTab(BuildContext context) {
    final auditLogsAsync = ref.watch(adminAuditLogsProvider);

    return auditLogsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.saffronPrimary),
      ),
      error: (err, _) => Center(
        child: Text('Failed to load audit logs: $err', style: const TextStyle(color: AppColors.alertError)),
      ),
      data: (logs) {
        if (logs.isEmpty) {
          return const EmptyStateCard(
            title: 'Audit Trail Empty',
            message: 'No administrative role changes or onboarding events have been recorded yet.',
            icon: Icons.history_toggle_off,
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminAuditLogsProvider);
          },
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
            itemCount: logs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final log = logs[index];

              return Card(
                elevation: 0,
                color: AppColors.surfaceLight,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              log.displayAction,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                            ),
                          ),
                          Text(
                            log.formattedDate,
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'By: ${log.actorName ?? log.actorId}'
                        '${log.targetUserName != null ? " • Target: ${log.targetUserName}" : ""}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                      ),
                      if (log.notes != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          log.notes!,
                          style: const TextStyle(fontSize: 11.5, color: Colors.black87, fontStyle: FontStyle.italic),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
