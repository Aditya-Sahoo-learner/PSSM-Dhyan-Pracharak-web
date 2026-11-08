// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - DISTRICT LEAD APPLICATION STATUS SCREEN
// ==============================================================================
//
// What this file does:
// Displays the live status of a District Lead application:
// - PENDING_APPROVAL: Confirmation note and under-review notice.
// - APPROVED: Celebration banner with 1-click access to the District Lead dashboard.
// - REJECTED: Shows official rejection reason provided by State Admin.
// - SUSPENDED: Shows suspension notice and administrative support contact.
//
// Why it is needed:
// Enforces Section 2C of the security requirements: District Leads must NEVER
// reach restricted district services while in pending, rejected, or suspended states.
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
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';

class DistrictLeadStatusScreen extends ConsumerStatefulWidget {
  const DistrictLeadStatusScreen({super.key});

  @override
  ConsumerState<DistrictLeadStatusScreen> createState() => _DistrictLeadStatusScreenState();
}

class _DistrictLeadStatusScreenState extends ConsumerState<DistrictLeadStatusScreen> {
  bool _isRefreshing = false;

  Future<void> _handleRefresh() async {
    setState(() => _isRefreshing = true);
    try {
      ref.invalidate(myDistrictLeadApplicationProvider);
      ref.invalidate(currentUserProfileProvider);
      await ref.read(myDistrictLeadApplicationProvider.future);
      await ref.read(currentUserProfileProvider.future);
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  Future<void> _handleSignOut() async {
    await ref.read(authServiceProvider).signOut();
    if (mounted) {
      context.go(RoutePaths.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appAsync = ref.watch(myDistrictLeadApplicationProvider);
    final userAsync = ref.watch(currentUserProfileProvider);
    final user = userAsync.valueOrNull;

    return AppScaffold(
      title: 'District Lead Application Status',
      showBackButton: false,
      actions: [
        IconButton(
          icon: const Icon(Icons.logout_rounded),
          tooltip: 'Sign Out (ଲଗ୍ ଆଉଟ୍)',
          onPressed: _handleSignOut,
        ),
      ],
      child: RefreshIndicator(
        onRefresh: _handleRefresh,
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            appAsync.when(
              data: (app) {
                if (app == null) {
                  return _buildFallbackPendingView(user);
                }
                return _buildApplicationCard(context, app, user);
              },
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40.0),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.saffronPrimary),
                ),
              ),
              error: (err, _) => _buildFallbackPendingView(user),
            ),
            const SizedBox(height: 20),
            _buildSupportCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildApplicationCard(
    BuildContext context,
    DistrictLeadApplicationModel app,
    AppUser? user,
  ) {
    Color headerBg;
    Color iconColor;
    IconData statusIcon;
    String statusTitle;
    String statusSubtitle;

    switch (app.status) {
      case AccountStatus.active:
        headerBg = Colors.green.shade50;
        iconColor = Colors.green.shade800;
        statusIcon = Icons.check_circle_rounded;
        statusTitle = 'Application Approved! (ଅନୁମୋଦିତ)';
        statusSubtitle = 'Your District Lead credentials have been activated by State Administration.';
        break;
      case AccountStatus.rejected:
        headerBg = Colors.red.shade50;
        iconColor = Colors.red.shade800;
        statusIcon = Icons.cancel_rounded;
        statusTitle = 'Application Not Approved (ଅଗ୍ରାହ୍ୟ)';
        statusSubtitle = 'Your application for District Lead was reviewed and not accepted at this time.';
        break;
      case AccountStatus.suspended:
        headerBg = Colors.orange.shade50;
        iconColor = Colors.orange.shade800;
        statusIcon = Icons.pause_circle_rounded;
        statusTitle = 'Account Suspended (ସ୍ଥଗିତ)';
        statusSubtitle = 'District Lead privileges for this account are temporarily paused.';
        break;
      case AccountStatus.pendingApproval:
      case AccountStatus.revoked:
        headerBg = Colors.amber.shade50;
        iconColor = Colors.amber.shade900;
        statusIcon = Icons.hourglass_top_rounded;
        statusTitle = 'Application Under Review (ଅନୁମୋଦନ ପ୍ରକ୍ରିୟା ଚାଲିଛି)';
        statusSubtitle = 'Your application is currently under review by the PSSM Odisha State Administration.';
        break;
    }

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Status Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: headerBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Column(
              children: [
                Icon(statusIcon, size: 54, color: iconColor),
                const SizedBox(height: 12),
                Text(
                  statusTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: iconColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  statusSubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),

          // Application Details Table
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow('Application ID', app.id),
                const Divider(),
                _buildInfoRow('Applicant Name', app.fullName),
                const Divider(),
                _buildInfoRow('Email Address', app.email),
                if (app.phone != null && app.phone!.isNotEmpty) ...[
                  const Divider(),
                  _buildInfoRow('Mobile Number', app.phone!),
                ],
                const Divider(),
                _buildInfoRow('Requested District', app.requestedDistrict),
                if (app.assignedDistrict != null) ...[
                  const Divider(),
                  _buildInfoRow('Assigned District', app.assignedDistrict!, isHighlighted: true),
                ],
                const Divider(),
                _buildInfoRow('Submission Date', _formatDate(app.createdAt)),
                const Divider(),
                _buildInfoRow('Current Status', app.status.label, badgeColor: iconColor),

                // Rejection Reason Box
                if (app.status == AccountStatus.rejected && app.rejectionReason != null && app.rejectionReason!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.info_outline, size: 18, color: Colors.red),
                            SizedBox(width: 8),
                            Text(
                              'Reason for Rejection (କାରଣ):',
                              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          app.rejectionReason!,
                          style: TextStyle(fontSize: 13, color: Colors.red.shade900),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                // Action Buttons
                if (app.status == AccountStatus.active) ...[
                  AppButton(
                    label: 'Open District Lead Dashboard',
                    icon: Icons.dashboard_rounded,
                    onPressed: () => context.go(RoutePaths.dashboard),
                  ),
                ] else ...[
                  AppButton(
                    label: _isRefreshing ? 'Checking Status...' : 'Check Approval Status',
                    icon: Icons.refresh_rounded,
                    isLoading: _isRefreshing,
                    onPressed: _handleRefresh,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackPendingView(AppUser? user) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.hourglass_top_rounded, size: 54, color: AppColors.saffronPrimary),
            const SizedBox(height: 16),
            const Text(
              'Application Submitted Successfully',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text(
              'Your District Lead application is currently under review by the PSSM Odisha State Administration.\n\nYou will receive access to district management services once your application is approved.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 20),
            if (user != null) ...[
              _buildInfoRow('Registered Name', user.fullName),
              const Divider(),
              _buildInfoRow('Email Address', user.email),
              if (user.assignedDistrict != null) ...[
                const Divider(),
                _buildInfoRow('Requested District', user.assignedDistrict!),
              ],
              const SizedBox(height: 20),
            ],
            AppButton(
              label: _isRefreshing ? 'Checking...' : 'Check Approval Status',
              icon: Icons.refresh_rounded,
              isLoading: _isRefreshing,
              onPressed: _handleRefresh,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isHighlighted = false, Color? badgeColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: badgeColor != null
                ? Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeColor.withAlpha(30),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        value,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: badgeColor,
                        ),
                      ),
                    ),
                  )
                : Text(
                    value,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isHighlighted ? FontWeight.bold : FontWeight.w500,
                      color: isHighlighted ? AppColors.saffronPrimary : AppColors.textPrimary,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSupportCard() {
    return Card(
      color: AppColors.surfaceLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: const Padding(
        padding: EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.headset_mic_outlined, size: 20, color: AppColors.saffronPrimary),
                SizedBox(width: 8),
                Text(
                  'Need Immediate Assistance? (ସହାୟତା)',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            SizedBox(height: 8),
            Text(
              'If you need your application expedited or have questions regarding district assignment:',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.phone_outlined, size: 16, color: AppColors.saffronDark),
                SizedBox(width: 6),
                Text(
                  AppConstants.supportPhone,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.email_outlined, size: 16, color: AppColors.saffronDark),
                SizedBox(width: 6),
                Text(
                  AppConstants.supportEmail,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }
}
