// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - STATE ADMIN DISTRICT LEAD MANAGEMENT SCREEN
// ==============================================================================
//
// What this file does:
// Dedicated State Admin console for District Lead management across Odisha:
// - Tab 1: Pending Applications (Review, Approve with district confirmation, Reject with reason)
// - Tab 2: Approved District Leads (View, Change district assignment, Suspend, Revoke)
// - Tab 3: Rejected Applications (View applicant details & official rejection reason)
// - Tab 4: Suspended District Leads (View reasons & 1-click Reactivate)
// - Tab 5: Application & Audit History (Chronological logs of all administrative actions)
//
// Security rules:
// - Strictly accessible only to authenticated State Administrators.
// - All mutations pass through SECURITY DEFINER RPCs with audit logging.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/app_user.dart';
import '../../../models/district_lead_application_model.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/district_lead_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';

class AdminDistrictLeadsScreen extends ConsumerStatefulWidget {
  const AdminDistrictLeadsScreen({super.key});

  @override
  ConsumerState<AdminDistrictLeadsScreen> createState() => _AdminDistrictLeadsScreenState();
}

class _AdminDistrictLeadsScreenState extends ConsumerState<AdminDistrictLeadsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();
  String _selectedDistrict = 'All Districts';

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

  DistrictLeadAppsFilter _buildFilter(String? status) {
    return DistrictLeadAppsFilter(
      status: status,
      district: _selectedDistrict == 'All Districts' ? null : _selectedDistrict,
      searchQuery: _searchController.text.trim().isEmpty ? null : _searchController.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final isStateAdmin = currentUser?.isStateAdmin == true;

    if (!isStateAdmin) {
      return AppScaffold(
        title: 'District Lead Management',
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
                  'Reviewing, approving, and managing District Leads is reserved exclusively for PSSM Odisha State Administrators.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.4),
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
      );
    }

    return AppScaffold(
      title: 'District Lead Management',
      child: Column(
        children: [
          // Filter & Search Header
          Container(
            color: AppColors.surfaceLight,
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search by name, email, or mobile...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          isDense: true,
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedDistrict,
                        isDense: true,
                        isExpanded: true,
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        items: ['All Districts', ...AppConstants.odishaDistricts].map((d) {
                          return DropdownMenuItem(
                            value: d,
                            child: Text(d, style: const TextStyle(fontSize: 12.5), overflow: TextOverflow.ellipsis),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedDistrict = val);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 5-Tab Bar
          Container(
            color: AppColors.surfaceLight,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              labelColor: AppColors.saffronPrimary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.saffronPrimary,
              tabs: const [
                Tab(text: 'A. Pending Apps'),
                Tab(text: 'B. Approved Leads'),
                Tab(text: 'C. Rejected Apps'),
                Tab(text: 'D. Suspended Leads'),
                Tab(text: 'E. Application History'),
              ],
            ),
          ),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildApplicationsTab('PENDING_APPROVAL'),
                _buildApplicationsTab('ACTIVE'),
                _buildApplicationsTab('REJECTED'),
                _buildApplicationsTab('SUSPENDED'),
                _buildApplicationsTab('all'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApplicationsTab(String status) {
    final filter = _buildFilter(status == 'all' ? null : status);
    final appsAsync = ref.watch(districtLeadApplicationsListProvider(filter));

    return appsAsync.when(
      data: (apps) {
        if (apps.isEmpty) {
          return const Center(
            child: EmptyStateCard(
              title: 'No Applications Found',
              message: 'No records matching the current tab and filter criteria.',
              icon: Icons.inbox_outlined,
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(districtLeadApplicationsListProvider);
          },
          child: ListView.separated(
            padding: AppDimensions.screenPadding,
            itemCount: apps.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final app = apps[index];
              return _buildApplicationCard(app);
            },
          ),
        );
      },
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.saffronPrimary),
      ),
      error: (err, _) => Center(
        child: Text('Error loading applications: $err'),
      ),
    );
  }

  Widget _buildApplicationCard(DistrictLeadApplicationModel app) {
    Color badgeColor;
    switch (app.status) {
      case AccountStatus.active:
        badgeColor = AppColors.meditationGreen;
        break;
      case AccountStatus.rejected:
        badgeColor = AppColors.alertError;
        break;
      case AccountStatus.suspended:
        badgeColor = Colors.orange.shade800;
        break;
      case AccountStatus.pendingApproval:
      case AccountStatus.revoked:
        badgeColor = Colors.amber.shade900;
        break;
    }

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Name and Status Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    app.fullName,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withAlpha(30),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    app.status.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Email & Phone
            Row(
              children: [
                const Icon(Icons.email_outlined, size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Text(app.email, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                if (app.phone != null && app.phone!.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  const Icon(Icons.phone_outlined, size: 14, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Text(app.phone!, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ],
              ],
            ),
            const SizedBox(height: 8),

            // District Info
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 14, color: AppColors.saffronPrimary),
                const SizedBox(width: 4),
                Text(
                  'Requested: ${app.requestedDistrict}',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                if (app.assignedDistrict != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    '• Assigned: ${app.assignedDistrict!}',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.green.shade800),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),

            // Application Date
            Text(
              'Submitted: ${_formatDate(app.createdAt)}',
              style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
            ),

            if (app.rejectionReason != null && app.rejectionReason!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Rejection Reason: ${app.rejectionReason}',
                style: const TextStyle(fontSize: 12, color: AppColors.alertError, fontStyle: FontStyle.italic),
              ),
            ],

            const Divider(height: 20),

            // Action Buttons Row
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _showDetailsDialog(app),
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: const Text('View Details'),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),

                // Pending Actions
                if (app.status == AccountStatus.pendingApproval) ...[
                  ElevatedButton.icon(
                    onPressed: () => _showApproveDialog(app),
                    icon: const Icon(Icons.check_circle_outline, size: 16),
                    label: const Text('Approve'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.meditationGreen,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _showRejectDialog(app),
                    icon: const Icon(Icons.cancel_outlined, size: 16),
                    label: const Text('Reject'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.alertError,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],

                // Approved Actions
                if (app.status == AccountStatus.active) ...[
                  OutlinedButton.icon(
                    onPressed: () => _showReassignDialog(app),
                    icon: const Icon(Icons.edit_location_alt_outlined, size: 16),
                    label: const Text('Reassign District'),
                    style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _showSuspendDialog(app),
                    icon: const Icon(Icons.pause_circle_outline, size: 16),
                    label: const Text('Suspend'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange.shade800,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _showRevokeDialog(app),
                    icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.alertError),
                    label: const Text('Revoke', style: TextStyle(color: AppColors.alertError)),
                  ),
                ],

                // Suspended Actions
                if (app.status == AccountStatus.suspended) ...[
                  ElevatedButton.icon(
                    onPressed: () => _handleReactivate(app),
                    icon: const Icon(Icons.play_circle_outline, size: 16),
                    label: const Text('Reactivate'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.meditationGreen,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _showRevokeDialog(app),
                    icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.alertError),
                    label: const Text('Revoke', style: TextStyle(color: AppColors.alertError)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showDetailsDialog(DistrictLeadApplicationModel app) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(app.fullName),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailItem('Application ID', app.id),
              _buildDetailItem('Applicant Email', app.email),
              _buildDetailItem('Mobile Number', app.phone ?? 'N/A'),
              _buildDetailItem('Requested District', app.requestedDistrict),
              if (app.assignedDistrict != null)
                _buildDetailItem('Assigned District', app.assignedDistrict!),
              _buildDetailItem('Submission Date', _formatDate(app.createdAt)),
              _buildDetailItem('Current Status', app.status.label),
              const Divider(height: 24),
              const Text('Organizational Experience:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 4),
              Text(app.organizationalExperience ?? 'None provided', style: const TextStyle(fontSize: 13, height: 1.3)),
              const SizedBox(height: 12),
              const Text('Reason for Applying:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 4),
              Text(app.applicationReason ?? 'None provided', style: const TextStyle(fontSize: 13, height: 1.3)),
              if (app.additionalInfo != null && app.additionalInfo!.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text('Additional Notes:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 4),
                Text(app.additionalInfo!, style: const TextStyle(fontSize: 13, height: 1.3)),
              ],
              if (app.rejectionReason != null) ...[
                const SizedBox(height: 12),
                const Text('Rejection Reason:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                const SizedBox(height: 4),
                Text(app.rejectionReason!, style: const TextStyle(fontSize: 13, color: Colors.red)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showApproveDialog(DistrictLeadApplicationModel app) {
    String selectedDistrict = app.requestedDistrict;
    final notesController = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.check_circle_outline, color: AppColors.meditationGreen),
              SizedBox(width: 8),
              Text('Approve District Lead'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Approve ${app.fullName} as District Lead for PSSM Odisha.'),
              const SizedBox(height: 16),
              const Text('Confirm Assigned District:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: selectedDistrict,
                isExpanded: true,
                items: AppConstants.odishaDistricts.map((d) {
                  return DropdownMenuItem(value: d, child: Text(d));
                }).toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedDistrict = val);
                },
              ),
              const SizedBox(height: 14),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'Approval Notes (optional)',
                  hintText: 'e.g. Approved during Core Team review',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.meditationGreen, foregroundColor: Colors.white),
              onPressed: () async {
                Navigator.pop(ctx);
                final scaffoldMessenger = ScaffoldMessenger.of(context);
                try {
                  await ref.read(districtLeadServiceProvider).approveApplication(
                    applicationId: app.id,
                    assignedDistrict: selectedDistrict,
                    notes: notesController.text.trim().isEmpty ? null : notesController.text.trim(),
                  );
                  if (mounted) {
                    scaffoldMessenger.showSnackBar(
                      SnackBar(content: Text('District Lead approved for $selectedDistrict.')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    scaffoldMessenger.showSnackBar(
                      SnackBar(backgroundColor: AppColors.alertError, content: Text('Error: $e')),
                    );
                  }
                }
              },
              child: const Text('Confirm Approval'),
            ),
          ],
        ),
      ),
    );
  }

  void _showRejectDialog(DistrictLeadApplicationModel app) {
    final reasonController = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.cancel_outlined, color: AppColors.alertError),
            SizedBox(width: 8),
            Text('Reject Application'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Provide an official reason for not approving ${app.fullName}:'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Rejection Reason *',
                hintText: 'Explain why the application cannot be accepted...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertError, foregroundColor: Colors.white),
            onPressed: () async {
              final reason = reasonController.text.trim();
              if (reason.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Rejection reason is mandatory.')),
                );
                return;
              }
              Navigator.pop(ctx);
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              try {
                await ref.read(districtLeadServiceProvider).rejectApplication(
                  applicationId: app.id,
                  rejectionReason: reason,
                );
                if (mounted) {
                  scaffoldMessenger.showSnackBar(
                    const SnackBar(content: Text('Application rejected.')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  scaffoldMessenger.showSnackBar(
                    SnackBar(backgroundColor: AppColors.alertError, content: Text('Error: $e')),
                  );
                }
              }
            },
            child: const Text('Confirm Rejection'),
          ),
        ],
      ),
    );
  }

  void _showSuspendDialog(DistrictLeadApplicationModel app) {
    final reasonController = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Suspend District Lead'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Temporarily suspend District Lead access for ${app.fullName}?'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(labelText: 'Suspension Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange.shade800, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              try {
                await ref.read(districtLeadServiceProvider).suspendDistrictLead(
                  userId: app.userId,
                  reason: reasonController.text.trim().isEmpty ? 'Suspended by State Admin' : reasonController.text.trim(),
                );
                if (mounted) {
                  scaffoldMessenger.showSnackBar(
                    const SnackBar(content: Text('District Lead suspended.')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  scaffoldMessenger.showSnackBar(
                    SnackBar(backgroundColor: AppColors.alertError, content: Text('Error: $e')),
                  );
                }
              }
            },
            child: const Text('Confirm Suspend'),
          ),
        ],
      ),
    );
  }

  void _handleReactivate(DistrictLeadApplicationModel app) async {
    try {
      await ref.read(districtLeadServiceProvider).reactivateDistrictLead(userId: app.userId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('District Lead reactivated successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.alertError, content: Text('Error: $e')),
        );
      }
    }
  }

  void _showReassignDialog(DistrictLeadApplicationModel app) {
    String newDistrict = app.assignedDistrict ?? app.requestedDistrict;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Reassign District'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Reassign ${app.fullName} to a different district:'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: newDistrict,
                isExpanded: true,
                items: AppConstants.odishaDistricts.map((d) {
                  return DropdownMenuItem(value: d, child: Text(d));
                }).toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => newDistrict = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final scaffoldMessenger = ScaffoldMessenger.of(context);
                try {
                  await ref.read(districtLeadServiceProvider).reassignDistrictLead(
                    userId: app.userId,
                    newDistrict: newDistrict,
                  );
                  if (mounted) {
                    scaffoldMessenger.showSnackBar(
                      SnackBar(content: Text('Reassigned to $newDistrict.')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    scaffoldMessenger.showSnackBar(
                      SnackBar(backgroundColor: AppColors.alertError, content: Text('Error: $e')),
                    );
                  }
                }
              },
              child: const Text('Confirm Reassign'),
            ),
          ],
        ),
      ),
    );
  }

  void _showRevokeDialog(DistrictLeadApplicationModel app) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Revoke District Lead Privileges'),
        content: Text('Are you sure you want to revoke District Lead privileges for ${app.fullName}? Their role will be reset to Volunteer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertError, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              try {
                await ref.read(districtLeadServiceProvider).revokeDistrictLead(
                  userId: app.userId,
                  reason: 'Revoked by State Admin',
                );
                if (mounted) {
                  scaffoldMessenger.showSnackBar(
                    const SnackBar(content: Text('District Lead privileges revoked.')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  scaffoldMessenger.showSnackBar(
                    SnackBar(backgroundColor: AppColors.alertError, content: Text('Error: $e')),
                  );
                }
              }
            },
            child: const Text('Confirm Revoke'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }
}
