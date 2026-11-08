// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - STATE ADMIN APPROVAL QUEUE
// ==============================================================================
//
// What this file does:
// The operational review dashboard for State Admins (ରାଜ୍ୟ ପ୍ରଶାସକ):
// 1. Gathers all submitted prachar reports from all 30 districts awaiting approval.
// 2. State Admin can:
//    - Approve report: adds to official state statistics.
//    - Request corrections: returns report to author with specific feedback notes.
//    - Reject report: archives invalid or duplicate submissions.
// 3. Permission Gate:
//    - Non-admin users (District Coordinators, Volunteers) receive an informational
//      access restriction card explaining that report review is an admin privilege.
//
// Who can edit this:
// Safe to customize visible review labels and action confirmation messages.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/prachar_report_model.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/prachar_service.dart';
import '../../../services/storage_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  final _commentController = TextEditingController();
  bool _isProcessing = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _handleReviewAction({
    required BuildContext context,
    required String reportId,
    required String newStatus,
    String? comment,
  }) async {
    setState(() => _isProcessing = true);

    try {
      final pracharService = ref.read(pracharServiceProvider);
      await pracharService.reviewReport(
        reportId: reportId,
        newStatus: newStatus,
        adminComment: comment,
      );

      if (!context.mounted) return;

      String actionMessage = 'Report approved successfully!';
      if (newStatus == AppConstants.reportNeedsCorrection) {
        actionMessage = 'Correction request sent back to author.';
      } else if (newStatus == AppConstants.reportRejected) {
        actionMessage = 'Report rejected.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(actionMessage),
          backgroundColor: newStatus == AppConstants.reportApproved ? AppColors.meditationGreen : AppColors.alertWarning,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Action failed: $e'), backgroundColor: AppColors.alertError),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showCorrectionDialog(BuildContext context, PracharReportModel report) {
    _commentController.clear();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.feedback_outlined, color: AppColors.alertWarning),
            SizedBox(width: 8),
            Text('Request Correction', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Specify what the author needs to correct for ${report.locationName}:',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _commentController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'e.g. Please clarify exact village name, or update participant numbers...',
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
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.saffronPrimary),
            onPressed: () {
              final comment = _commentController.text.trim();
              Navigator.pop(ctx);
              _handleReviewAction(
                context: context,
                reportId: report.id,
                newStatus: AppConstants.reportNeedsCorrection,
                comment: comment.isEmpty ? 'Please review report details and resubmit.' : comment,
              );
            },
            child: const Text('Send for Correction'),
          ),
        ],
      ),
    );
  }

  void _showRejectDialog(BuildContext context, PracharReportModel report) {
    _commentController.clear();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.cancel_outlined, color: AppColors.alertError),
            SizedBox(width: 8),
            Text('Reject Report', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reason for rejecting report from ${report.locationName}:',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _commentController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'e.g. Duplicate entry, unauthorized program...',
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
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertError),
            onPressed: () {
              final comment = _commentController.text.trim();
              Navigator.pop(ctx);
              _handleReviewAction(
                context: context,
                reportId: report.id,
                newStatus: AppConstants.reportRejected,
                comment: comment.isEmpty ? 'Report rejected by State Admin.' : comment,
              );
            },
            child: const Text('Confirm Reject'),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // FULL SCREEN PHOTO INSPECTION DIALOG
  // ============================================================================
  // What this does:
  // Opens a high-resolution, zoomable image inspection dialog so the State Admin
  // can verify banners, crowd counts, or book distribution before approving.
  void _showPhotoInspectionDialog(BuildContext context, String photoUrl, String location, int photoNumber) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Photo $photoNumber • $location',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 400),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.network(
                  photoUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const SizedBox(
                      height: 200,
                      child: Center(child: CircularProgressIndicator(color: AppColors.saffronPrimary)),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) => const SizedBox(
                    height: 200,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.broken_image, size: 40, color: AppColors.alertError),
                          SizedBox(height: 8),
                          Text('Failed to load image preview', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                'Pinch or scroll to zoom in/out. Photos expire from memory once dialog closes.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final isStateAdmin = currentUser?.role == UserRole.stateAdmin;
    final isDemo = ref.watch(isDemoModeProvider);

    // Permission Guard: Non-admins cannot view or approve the queue
    if (!isStateAdmin) {
      return AppScaffold(
        title: 'State Admin Operations',
        child: Center(
          child: Padding(
            padding: AppDimensions.screenPadding,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.shield_outlined, size: 64, color: AppColors.saffronDark),
                const SizedBox(height: 16),
                const Text(
                  'Restricted State Console',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The Approval Queue is reserved for PSSM Odisha State Administrators. '
                  'District Coordinators can monitor approved records in their own district via the Prachar module.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 24),
                AppButton(
                  label: 'Go to Dashboard',
                  onPressed: () => context.go(RoutePaths.dashboard),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final pendingReportsAsync = ref.watch(adminPendingReportsProvider);

    return AppScaffold(
      // [CUSTOMIZE HERE] Screen Title
      title: 'State Admin Console (ଅନୁମୋଦନ)',
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(adminPendingReportsProvider);
        },
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            // Demo notice banner when running in demo mode
            if (isDemo)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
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
                        'Demo data — not saved. Reviewing and approving reports updates local demo state.',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.onSaffronContainer),
                      ),
                    ),
                  ],
                ),
              ),

            // Top Console Header
            Card(
              color: const Color(0xFFFFF8E1),
              child: Padding(
                padding: AppDimensions.cardPadding,
                child: Row(
                  children: [
                    const Icon(Icons.verified_user, color: AppColors.saffronDark, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Field Outreach Approval Queue',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Review and authenticate prachar logs submitted by coordinators and volunteers across all 30 districts.',
                            style: TextStyle(fontSize: 12, color: Colors.brown[700]),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Quick Navigation to District Lead Console & Users
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.verified_user_rounded, color: AppColors.saffronPrimary, size: 18),
                    label: const Text('District Leads'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: AppColors.saffronPrimary),
                    ),
                    onPressed: () => context.go(RoutePaths.adminDistrictLeads),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.manage_accounts, color: AppColors.saffronDark, size: 18),
                    label: const Text('Manage Users'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () => context.go(RoutePaths.adminUsers),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Quick Access Card: User Management & Coordinator Onboarding
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: AppColors.saffronPrimary.withValues(alpha: 0.3)),
              ),
              color: AppColors.saffronContainer.withValues(alpha: 0.5),
              child: ListTile(
                leading: const Icon(Icons.manage_accounts_rounded, color: AppColors.saffronDark, size: 28),
                title: const Text('Manage Users & Coordinators', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Roles, district assignments, and onboarding invites', style: TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.saffronDark),
                onTap: () => context.push(RoutePaths.adminUsers),
              ),
            ),
            const SizedBox(height: 8),

            // Quick Access Card: Public Applications & Seeker Enquiries
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: AppColors.saffronPrimary.withValues(alpha: 0.3)),
              ),
              color: AppColors.saffronContainer.withValues(alpha: 0.3),
              child: ListTile(
                leading: const Icon(Icons.inbox_outlined, color: AppColors.saffronDark, size: 28),
                title: const Text('Public Applications (ଅନୁରୋଧ)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Review seeker enquiries and convert volunteers to coordinators', style: TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.saffronDark),
                onTap: () => context.push(RoutePaths.adminApplications),
              ),
            ),
            const SizedBox(height: 16),

            // Pending Reports List
            pendingReportsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48.0),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: AppColors.saffronPrimary),
                      SizedBox(height: 16),
                      Text('Checking submitted reports queue...', style: TextStyle(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
              error: (err, _) => Card(
                color: AppColors.alertError.withValues(alpha: 0.05),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      const Icon(Icons.error_outline, size: 48, color: AppColors.alertError),
                      const SizedBox(height: 12),
                      Text('Queue Error: $err'),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => ref.invalidate(adminPendingReportsProvider),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (pendingReports) {
                if (pendingReports.isEmpty) {
                  return const EmptyStateCard(
                    icon: Icons.done_all_rounded,
                    title: 'Approval Queue Empty',
                    message: 'All submitted prachar reports have been reviewed. No submissions are currently pending.',
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
                      child: Text(
                        '${pendingReports.length} Report${pendingReports.length > 1 ? 's' : ''} Awaiting Review',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...pendingReports.map((report) => _buildReviewCard(context, report)),
                  ],
                );
              },
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewCard(BuildContext context, PracharReportModel report) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 1.0,
      child: Padding(
        padding: AppDimensions.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.calendar_today, size: 14, color: AppColors.saffronPrimary),
                    const SizedBox(width: 6),
                    Text(
                      report.formattedDate,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.saffronContainer,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'Awaiting Review',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            Text(
              report.locationName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              '${report.activityType} • ${report.district}',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            if (report.authorName != null) ...[
              const SizedBox(height: 4),
              Text(
                'Submitted by: ${report.authorName!}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              ),
            ],
            const Divider(height: 18),

            // Metrics
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(
                  children: [
                    Text(
                      '${report.attendeeCount}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
                    ),
                    const Text('Total Attendees', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ],
                ),
                Column(
                  children: [
                    Text(
                      '${report.firstTimeMeditatorCount}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.meditationGreen),
                    ),
                    const Text('First-Timers', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ],
                ),
                Column(
                  children: [
                    Text(
                      '${report.literatureDistributed}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const Text('Books Distributed', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ],
                ),
              ],
            ),

            if (report.summary != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  report.summary!,
                  style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: AppColors.textSecondary),
                ),
              ),
            ],

            // Field Proof Photos Inspection Row (Phase 5)
            // What this block does:
            // Renders proof photo thumbnails using 1-hour time-limited signed URLs
            // from the private `prachar-photos` Supabase storage bucket.
            if (report.photoUrls.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.photo_library_outlined, size: 16, color: AppColors.saffronPrimary),
                  const SizedBox(width: 6),
                  Text(
                    'Field Photos Proof (${report.photoUrls.length}/3):',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (int i = 0; i < report.photoUrls.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _buildAdminPhotoThumbnail(context, report, report.photoUrls[i], i + 1),
                    ),
                  ],
                ],
              ),
            ] else ...[
              const SizedBox(height: 8),
              const Row(
                children: [
                  Icon(Icons.no_photography_outlined, size: 14, color: AppColors.textTertiary),
                  SizedBox(width: 6),
                  Text(
                    'No field photos attached to this report',
                    style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.textTertiary),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),

            // Action Buttons: Approve, Correction, Reject
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.alertError,
                      side: const BorderSide(color: AppColors.alertError),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: _isProcessing ? null : () => _showRejectDialog(context, report),
                    child: const Text('Reject', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.alertWarning,
                      side: const BorderSide(color: AppColors.alertWarning),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: _isProcessing ? null : () => _showCorrectionDialog(context, report),
                    child: const Text('Correction', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.meditationGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onPressed: _isProcessing
                        ? null
                        : () => _handleReviewAction(
                              context: context,
                              reportId: report.id,
                              newStatus: AppConstants.reportApproved,
                            ),
                    child: const Text('Approve', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================================
  // ADMIN PHOTO EVIDENCE THUMBNAIL WIDGET
  // ============================================================================
  // What this widget does:
  // Loads time-limited signed URLs on demand for each private photo path.
  // Clicking a thumbnail opens the interactive full inspection viewer.
  Widget _buildAdminPhotoThumbnail(
    BuildContext context,
    PracharReportModel report,
    String storagePath,
    int photoNumber,
  ) {
    return Consumer(
      builder: (ctx, ref, _) {
        final signedUrlAsync = ref.watch(signedPhotoUrlProvider(storagePath));

        return signedUrlAsync.when(
          loading: () => Container(
            height: 75,
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.saffronPrimary),
              ),
            ),
          ),
          error: (_, __) => Container(
            height: 75,
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Center(
              child: Icon(Icons.broken_image, size: 20, color: AppColors.alertError),
            ),
          ),
          data: (url) {
            if (url == null) {
              return Container(
                height: 75,
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.photo, size: 22, color: AppColors.saffronPrimary),
                    const SizedBox(height: 2),
                    Text('Photo $photoNumber', style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                  ],
                ),
              );
            }

            return InkWell(
              onTap: () => _showPhotoInspectionDialog(context, url, report.locationName, photoNumber),
              borderRadius: BorderRadius.circular(6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    Image.network(
                      url,
                      height: 75,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        height: 75,
                        color: AppColors.surfaceVariant,
                        child: const Icon(Icons.broken_image, size: 20, color: AppColors.alertError),
                      ),
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      color: Colors.black.withValues(alpha: 0.6),
                      child: Text(
                        'Photo $photoNumber 🔍',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
