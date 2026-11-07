// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - ADMIN PUBLIC APPLICATIONS MANAGEMENT SCREEN
// ==============================================================================
//
// What this file does:
// Provides the Core-Team administrative console for reviewing, filtering,
// updating, and converting public interest applications.
//
// Why it is needed:
// Enforces the core security rule: Public applicants never get automatic access
// to the portal. Only a State Administrator can convert an approved applicant
// into a pre-approved coordinator invitation after explicit confirmation.
//
// Access rules:
// - State Admin: Full statewide review, status editing, and conversion.
// - Authorized District Coordinator (flag = true): District-locked review only.
// - All other roles: Strictly blocked with an access-denied warning.
//
// Who can edit this:
// - Safe to customize filter names, status badge colors, and confirmation text.
// - Do NOT bypass the permission check or conversion confirmation dialog.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/failure.dart';
import '../../../models/app_user.dart';
import '../../../models/public_interest_application_model.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/applications_service.dart';
import '../../../services/auth_service.dart';
import '../../../services/centers_service.dart';
import '../../../shared/widgets/app_scaffold.dart';

class AdminApplicationsScreen extends ConsumerStatefulWidget {
  const AdminApplicationsScreen({super.key});

  @override
  ConsumerState<AdminApplicationsScreen> createState() => _AdminApplicationsScreenState();
}

class _AdminApplicationsScreenState extends ConsumerState<AdminApplicationsScreen> {
  final _searchController = TextEditingController();

  String _selectedStatus = 'all';
  String _selectedDistrict = 'All Districts';
  String _selectedInterest = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  ApplicationsFilter get _currentFilter {
    return ApplicationsFilter(
      searchQuery: _searchController.text.trim(),
      status: _selectedStatus == 'all' ? null : _selectedStatus,
      district: _selectedDistrict == 'All Districts' ? null : _selectedDistrict,
      interestType: _selectedInterest == 'all' ? null : _selectedInterest,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserAsync = ref.watch(currentUserProfileProvider);
    final currentUser = currentUserAsync.valueOrNull;

    // -------------------------------------------------------------------------
    // Permission Gate: State Admin or permitted District Coordinator
    // -------------------------------------------------------------------------
    final isAuthorized = currentUser != null &&
        currentUser.isApproved &&
        (currentUser.isStateAdmin || (currentUser.isDistrictCoordinator && currentUser.canReviewDistrictApplications));

    if (!isAuthorized) {
      return AppScaffold(
        title: 'Access Restricted',
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                color: AppColors.surfaceLight,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_person_outlined, size: 54, color: AppColors.alertError),
                      const SizedBox(height: 16),
                      const Text(
                        'Administrative Access Required',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Public interest applications are restricted to PSSM Odisha State Administrators and authorized district reviewers.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: () => context.go(RoutePaths.dashboard),
                        child: const Text('Return to Dashboard'),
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

    final applicationsAsync = ref.watch(applicationsListProvider(_currentFilter));

    return AppScaffold(
      title: 'Public Applications (ଅନୁରୋଧ)',
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh Applications',
          onPressed: () => ref.invalidate(applicationsListProvider),
        ),
      ],
      child: Column(
        children: [
          // Filter & Search Header Card
          _buildFilterBar(currentUser),

          // Main Applications List
          Expanded(
            child: applicationsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator(color: AppColors.saffronPrimary)),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, size: 40, color: AppColors.alertError),
                      const SizedBox(height: 12),
                      Text('Failed to load applications: $err', textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => ref.invalidate(applicationsListProvider),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (applications) {
                if (applications.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.inbox_outlined, size: 56, color: Colors.grey.shade400),
                          const SizedBox(height: 16),
                          const Text(
                            'No applications match your filter',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'New public submissions will appear here automatically.',
                            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: applications.length,
                  itemBuilder: (context, index) {
                    final app = applications[index];
                    return _buildApplicationCard(context, app, currentUser);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Search & Filter Controls
  // ---------------------------------------------------------------------------
  Widget _buildFilterBar(AppUser currentUser) {
    return Container(
      color: AppColors.surfaceLight,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Search Field
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search by applicant name, mobile, email, or village...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    )
                  : null,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),

          // District & Interest Filter Dropdowns
          Row(
            children: [
              // District Filter (Locked if District Coordinator)
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: currentUser.isStateAdmin ? _selectedDistrict : (currentUser.assignedDistrict ?? 'All Districts'),
                  isDense: true,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'District',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: [
                    if (currentUser.isStateAdmin)
                      const DropdownMenuItem(value: 'All Districts', child: Text('All Districts')),
                    ...AppConstants.odishaDistricts.map(
                      (d) => DropdownMenuItem(value: d, child: Text(d, overflow: TextOverflow.ellipsis)),
                    ),
                  ],
                  onChanged: currentUser.isStateAdmin
                      ? (val) {
                          if (val != null) setState(() => _selectedDistrict = val);
                        }
                      : null, // Disabled for District Coordinator
                ),
              ),
              const SizedBox(width: 8),

              // Interest Type Filter
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedInterest,
                  isDense: true,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Interest',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('All Types')),
                    DropdownMenuItem(value: PublicInterestApplicationModel.interestMeditationLearner, child: Text('Learner')),
                    DropdownMenuItem(value: PublicInterestApplicationModel.interestEventUpdates, child: Text('Events')),
                    DropdownMenuItem(value: PublicInterestApplicationModel.interestVolunteerSeva, child: Text('Volunteer')),
                    DropdownMenuItem(value: PublicInterestApplicationModel.interestMasterEnquiry, child: Text('Master')),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedInterest = val);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Status Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildStatusChip('all', 'All (${_selectedStatus == 'all' ? '•' : ''})'),
                _buildStatusChip(PublicInterestApplicationModel.statusNew, 'New (ନୂତନ)'),
                _buildStatusChip(PublicInterestApplicationModel.statusUnderReview, 'Under Review (ବିଚାରାଧୀନ)'),
                _buildStatusChip(PublicInterestApplicationModel.statusApproved, 'Approved (ଅନୁମୋଦିତ)'),
                _buildStatusChip(PublicInterestApplicationModel.statusDeclined, 'Declined (ଅଗ୍ରାହ୍ୟ)'),
                _buildStatusChip(PublicInterestApplicationModel.statusArchived, 'Archived (ଅଭିଲେଖିତ)'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String statusKey, String label) {
    final isSelected = _selectedStatus == statusKey;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(label, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
        selected: isSelected,
        selectedColor: AppColors.saffronContainer,
        onSelected: (_) => setState(() => _selectedStatus = statusKey),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Application Card
  // ---------------------------------------------------------------------------
  Widget _buildApplicationCard(
    BuildContext context,
    PublicInterestApplicationModel app,
    AppUser currentUser,
  ) {
    return Card(
      elevation: 0.5,
      color: AppColors.surfaceLight,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Name, Status Badge, and Date
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        app.fullName,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${app.district}${app.cityOrVillage != null ? ' • ${app.cityOrVillage}' : ''}',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: app.statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: app.statusColor, width: 0.8),
                  ),
                  child: Text(
                    app.statusLabel,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: app.statusColor),
                  ),
                ),
              ],
            ),
            const Divider(height: 18),

            // Contact details & Language
            Row(
              children: [
                const Icon(Icons.phone_outlined, size: 15, color: AppColors.saffronPrimary),
                const SizedBox(width: 6),
                SelectableText(
                  app.phone,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                const Icon(Icons.translate_outlined, size: 15, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Text(
                  app.preferredLanguageLabel,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
            if (app.email != null && app.email!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.email_outlined, size: 15, color: AppColors.saffronPrimary),
                  const SizedBox(width: 6),
                  SelectableText(
                    app.email!,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ],

            // Interest badge & Timestamp
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    app.interestTypeLabel,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                  ),
                ),
                const Spacer(),
                Text(
                  app.formattedDate,
                  style: const TextStyle(fontSize: 11, color: AppColors.textTertiary),
                ),
              ],
            ),

            // Optional message from applicant
            if (app.message != null && app.message!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.backgroundLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Text(
                  '"${app.message}"',
                  style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic, color: AppColors.textSecondary),
                ),
              ),
            ],

            // Internal review notes (if any)
            if (app.reviewNote != null && app.reviewNote!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E1), // Warm amber tint
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFFFD54F)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.sticky_note_2_outlined, size: 15, color: Color(0xFFF57F17)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Internal Note: ${app.reviewNote}',
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF4E342E)),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),

            // Action Buttons
            Row(
              children: [
                // Button 1: Review / Update Status
                OutlinedButton.icon(
                  onPressed: () => _showReviewDialog(context, app),
                  icon: const Icon(Icons.rate_review_outlined, size: 16),
                  label: const Text('Review / Status'),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const SizedBox(width: 8),

                // Button 2: Convert to Coordinator Invitation (State Admin Only)
                if (currentUser.isStateAdmin) ...[
                  ElevatedButton.icon(
                    onPressed: () => _showConvertDialog(context, app),
                    icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
                    label: const Text('Convert to Invite'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.saffronPrimary,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Status & Review Notes Dialog
  // ---------------------------------------------------------------------------
  void _showReviewDialog(BuildContext context, PublicInterestApplicationModel app) {
    String newStatus = app.status;
    final noteController = TextEditingController(text: app.reviewNote ?? '');

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text('Review: ${app.fullName}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Application Status:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: newStatus,
                    decoration: const InputDecoration(border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: PublicInterestApplicationModel.statusNew, child: Text('New (ନୂତନ)')),
                      DropdownMenuItem(value: PublicInterestApplicationModel.statusUnderReview, child: Text('Under Review (ବିଚାରାଧୀନ)')),
                      DropdownMenuItem(value: PublicInterestApplicationModel.statusApproved, child: Text('Approved (ଅନୁମୋଦିତ)')),
                      DropdownMenuItem(value: PublicInterestApplicationModel.statusDeclined, child: Text('Declined (ଅଗ୍ରାହ୍ୟ)')),
                      DropdownMenuItem(value: PublicInterestApplicationModel.statusArchived, child: Text('Archived (ଅଭିଲେଖିତ)')),
                    ],
                    onChanged: (val) {
                      if (val != null) setDialogState(() => newStatus = val);
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text('Internal Review Notes (Never visible to applicant):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: noteController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'e.g. Spoke to applicant, referred to weekly dhyana camp in Balasore...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.saffronPrimary, foregroundColor: Colors.white),
                onPressed: () async {
                  try {
                    final service = ref.read(applicationsServiceProvider);
                    await service.updateApplicationStatus(
                      applicationId: app.id,
                      status: newStatus,
                      reviewNote: noteController.text.trim(),
                    );
                    if (context.mounted) {
                      Navigator.pop(dialogCtx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Application updated to $newStatus.')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(backgroundColor: AppColors.alertError, content: Text('Error: $e')),
                      );
                    }
                  }
                },
                child: const Text('Save Changes'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Convert Application to Coordinator Invitation Dialog
  // ---------------------------------------------------------------------------
  void _showConvertDialog(BuildContext context, PublicInterestApplicationModel app) {
    if (app.email == null || app.email!.trim().isEmpty) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Email Required for Invitation'),
          content: const Text(
            'To invite a coordinator via secure passwordless Magic Link, an email address is required.\n\n'
            'Please update the applicant\'s details or contact them directly before converting.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Understood')),
          ],
        ),
      );
      return;
    }

    UserRole selectedRole = UserRole.volunteerMaster;
    String selectedDistrict = app.district;
    String? selectedCenterId;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final centersAsync = ref.watch(centersListProvider(const CentersFilter()));
          final centers = centersAsync.valueOrNull ?? [];

          return AlertDialog(
            title: const Text('Convert to Coordinator Invitation'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Convert ${app.fullName} (${app.email}) into a pre-approved coordinator invitation?\n\n'
                    'Important Product Rule: An internal user account is NOT created automatically. '
                    'The applicant will be authorized to log in via Magic Link using their invitation.',
                    style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary),
                  ),
                  const Divider(height: 24),

                  // Appointed Role Dropdown
                  const Text('Appointed Role:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<UserRole>(
                    initialValue: selectedRole,
                    decoration: const InputDecoration(border: OutlineInputBorder()),
                    items: UserRole.values.map((role) {
                      return DropdownMenuItem(value: role, child: Text('${role.displayName} (${role.label})'));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => selectedRole = val);
                    },
                  ),
                  const SizedBox(height: 14),

                  // Assigned District
                  const Text('Assigned District:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: selectedDistrict,
                    decoration: const InputDecoration(border: OutlineInputBorder()),
                    items: AppConstants.odishaDistricts.map((d) {
                      return DropdownMenuItem(value: d, child: Text(d));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => selectedDistrict = val);
                    },
                  ),
                  const SizedBox(height: 14),

                  // Assigned Kendra (if applicable)
                  if (selectedRole == UserRole.centerInCharge) ...[
                    const Text('Assigned Dhyana Kendra *:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCenterId,
                      hint: const Text('Select Dhyana Kendra'),
                      decoration: const InputDecoration(border: OutlineInputBorder()),
                      items: centers.map((c) {
                        return DropdownMenuItem(value: c.id, child: Text('${c.name} (${c.district})'));
                      }).toList(),
                      onChanged: (val) {
                        setDialogState(() => selectedCenterId = val);
                      },
                    ),
                    const SizedBox(height: 14),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.saffronPrimary, foregroundColor: Colors.white),
                onPressed: () async {
                  if (selectedRole == UserRole.centerInCharge && selectedCenterId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please select an assigned Dhyana Kendra.')),
                    );
                    return;
                  }

                  try {
                    final service = ref.read(applicationsServiceProvider);
                    final res = await service.convertApplicationToInvitation(
                      applicationId: app.id,
                      role: selectedRole,
                      assignedDistrict: selectedDistrict,
                      assignedCenterId: selectedCenterId,
                    );

                    if (context.mounted) {
                      Navigator.pop(dialogCtx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: AppColors.meditationGreen,
                          content: Text(res['message'] as String? ?? 'Invitation created successfully!'),
                        ),
                      );
                    }
                  } on Failure catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(backgroundColor: AppColors.alertError, content: Text(e.message)),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(backgroundColor: AppColors.alertError, content: Text('Failed: $e')),
                      );
                    }
                  }
                },
                child: const Text('Confirm & Create Invitation'),
              ),
            ],
          );
        },
      ),
    );
  }
}
