// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PRACHAR & FIELD ACTIVITY REPORTS DIRECTORY
// ==============================================================================
//
// What this file does:
// Displays all outreach activity reports logged across Odisha:
// 1. Shows participant numbers, first-time meditators, village/school location,
//    and approval status.
// 2. Multi-field search (location, lead master, activity type, author).
// 3. Dropdown filtering by district and status (Draft, Submitted, Approved, Needs Correction).
// 4. Role-based editing rules:
//    - Authors can edit Drafts and reports marked `needs_correction`.
//    - Once a report is `submitted` or `approved`, editing is disabled.
// 5. Floating action button (+) to submit a new prachar report.
//
// Who can edit this:
// Safe to customize visible labels and filter choices marked with `[CUSTOMIZE HERE]`.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../models/prachar_report_model.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/prachar_service.dart';
import '../../../services/storage_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';

class PracharScreen extends ConsumerStatefulWidget {
  const PracharScreen({super.key});

  @override
  ConsumerState<PracharScreen> createState() => _PracharScreenState();
}

class _PracharScreenState extends ConsumerState<PracharScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedDistrict = 'All Districts';
  String _selectedStatus = 'all';
  String _selectedActivityType = 'All Types';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final userRole = currentUser?.role ?? UserRole.volunteerMaster;
    final isDemo = ref.watch(isDemoModeProvider);

    // Build filter parameter
    final filter = PracharFilter(
      searchQuery: _searchQuery,
      district: userRole == UserRole.districtCoordinator ? currentUser?.assignedDistrict : _selectedDistrict,
      status: _selectedStatus,
      activityType: _selectedActivityType,
    );

    final reportsAsync = ref.watch(pracharListProvider(filter));

    return AppScaffold(
      // [CUSTOMIZE HERE] Screen Title
      title: 'Prachar Reports (ପ୍ରଚାର)',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go(RoutePaths.addPrachar),
        icon: const Icon(Icons.add),
        label: const Text('Log Prachar'),
        tooltip: 'Submit field meditation outreach report',
      ),
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(pracharListProvider(filter));
        },
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            // Demo notice banner when in demo mode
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
                        'Demo data — not saved. Demonstrates field reporting and approval workflows.',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.onSaffronContainer),
                      ),
                    ),
                  ],
                ),
              ),

            // Search Bar
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search report by village, venue, master, or activity...',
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
              ),
              onChanged: (val) {
                setState(() => _searchQuery = val);
              },
            ),
            const SizedBox(height: 12),

            // District & Status Filters Card
            Card(
              elevation: 0.5,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Filter Reports',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        // District Filter (Visible for State Admin and Volunteers)
                        if (userRole != UserRole.districtCoordinator)
                          Expanded(
                            flex: 3,
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                value: _selectedDistrict,
                                icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.saffronPrimary),
                                items: ['All Districts', ...AppConstants.odishaDistricts].map((d) {
                                  return DropdownMenuItem<String>(
                                    value: d,
                                    child: Text(d,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) setState(() => _selectedDistrict = val);
                                },
                              ),
                            ),
                          )
                        else
                          Expanded(
                            flex: 3,
                            child: Text(
                              'District: ${currentUser?.assignedDistrict ?? 'Assigned'}',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        const SizedBox(width: 8),
                        const VerticalDivider(width: 1),
                        const SizedBox(width: 8),

                        // Status Filter Dropdown
                        Expanded(
                          flex: 2,
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _selectedStatus,
                              icon: const Icon(Icons.tune, size: 18, color: AppColors.saffronPrimary),
                              items: const [
                                DropdownMenuItem(value: 'all', child: Text('All Status', style: TextStyle(fontSize: 13))),
                                DropdownMenuItem(value: AppConstants.reportApproved, child: Text('Approved', style: TextStyle(fontSize: 13))),
                                DropdownMenuItem(value: AppConstants.reportSubmitted, child: Text('Submitted', style: TextStyle(fontSize: 13))),
                                DropdownMenuItem(value: AppConstants.reportDraft, child: Text('Draft', style: TextStyle(fontSize: 13))),
                                DropdownMenuItem(value: AppConstants.reportNeedsCorrection, child: Text('Corrections', style: TextStyle(fontSize: 13))),
                              ],
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedStatus = val);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    // Activity Type Filter
                    Row(
                      children: [
                        const Icon(Icons.category_outlined, size: 16, color: AppColors.textSecondary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _selectedActivityType,
                              icon: const Icon(Icons.arrow_drop_down, color: AppColors.saffronPrimary),
                              items: ['All Types', ...AppConstants.pracharActivityTypes].map((type) {
                                return DropdownMenuItem<String>(
                                  value: type,
                                  child: Text(
                                    type,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedActivityType = val);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Reports List
            reportsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48.0),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: AppColors.saffronPrimary),
                      SizedBox(height: 16),
                      Text('Loading outreach reports...', style: TextStyle(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
              error: (err, stack) => Card(
                color: AppColors.alertError.withValues(alpha: 0.05),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_off, size: 48, color: AppColors.alertError),
                      const SizedBox(height: 12),
                      const Text('Failed to load reports', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 6),
                      Text(err.toString(),
                          textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                        onPressed: () => ref.invalidate(pracharListProvider(filter)),
                      ),
                    ],
                  ),
                ),
              ),
              data: (reports) {
                if (reports.isEmpty) {
                  return EmptyStateCard(
                    icon: Icons.campaign_outlined,
                    title: _searchQuery.isNotEmpty || _selectedDistrict != 'All Districts' || _selectedStatus != 'all'
                        ? 'No prachar reports match filters'
                        : 'No prachar reports submitted yet',
                    message: _searchQuery.isNotEmpty
                        ? 'Try clearing your search query or selecting a different status filter.'
                        : 'Record your daily village meditation outreach, school sessions, and book distributions.',
                    actionLabel: 'Log First Outreach Report',
                    onAction: () => context.go(RoutePaths.addPrachar),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
                      child: Text(
                        'Showing ${reports.length} report${reports.length > 1 ? 's' : ''}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...reports.map((report) => _buildReportCard(report, currentUser)),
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

  Widget _buildReportCard(PracharReportModel report, dynamic currentUser) {
    final currentUserId = currentUser?.id as String? ?? '';
    final isAuthor = report.authorId == currentUserId || currentUserId == 'demo-volunteer-001';
    final canEdit = isAuthor && (report.isDraft || report.needsCorrection || report.isWithin24hEditWindow);

    final s = ref.watch(appStringsProvider);
    final statusLabel = s.reportStatusLabel(report.status);
    Color statusBg;
    Color statusColor;

    switch (report.status) {
      case AppConstants.reportApproved:
        statusBg = AppColors.meditationGreen.withValues(alpha: 0.12);
        statusColor = AppColors.meditationGreen;
        break;
      case AppConstants.reportSubmitted:
        statusBg = AppColors.saffronContainer;
        statusColor = AppColors.saffronPrimary;
        break;
      case AppConstants.reportNeedsCorrection:
        statusBg = AppColors.errorContainer;
        statusColor = AppColors.alertError;
        break;
      case AppConstants.reportRejected:
        statusBg = AppColors.errorContainer;
        statusColor = AppColors.alertError;
        break;
      case AppConstants.reportDraft:
      default:
        statusBg = Colors.grey.withValues(alpha: 0.15);
        statusColor = AppColors.textSecondary;
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0.8,
      child: Padding(
        padding: AppDimensions.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Date, District, and Status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.calendar_today, size: 14, color: AppColors.saffronPrimary),
                    const SizedBox(width: 6),
                    Text(
                      report.formattedDate,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Venue Location & Activity Type
            Text(
              report.locationName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    report.activityType,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  report.district,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
            const Divider(height: 18),

            // Metrics: Participants, First-Timers, Literature
            Row(
              children: [
                Expanded(
                  child: _buildMetricTile(
                    icon: Icons.groups_outlined,
                    label: 'Meditators',
                    value: report.attendeeCount.toString(),
                    color: AppColors.saffronPrimary,
                  ),
                ),
                Expanded(
                  child: _buildMetricTile(
                    icon: Icons.person_add_outlined,
                    label: 'First-Timers',
                    value: report.firstTimeMeditatorCount.toString(),
                    color: AppColors.meditationGreen,
                  ),
                ),
                Expanded(
                  child: _buildMetricTile(
                    icon: Icons.menu_book_outlined,
                    label: 'Literature',
                    value: report.literatureDistributed.toString(),
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),

            // Summary / Feedback Notes
            if (report.summary != null && report.summary!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.15)),
                ),
                child: Text(
                  report.summary!,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.3),
                ),
              ),
            ],

            // Field Photo Proofs Strip (Phase 5)
            // What this block does:
            // Displays secure proof photo thumbnails attached to the report.
            if (report.photoUrls.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.photo_camera_outlined, size: 14, color: AppColors.saffronPrimary),
                  const SizedBox(width: 6),
                  Text(
                    '${report.photoUrls.length} Photo Proof${report.photoUrls.length > 1 ? 's' : ''}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 54,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: report.photoUrls.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final photoPath = report.photoUrls[i];
                    return _buildReportPhotoThumbnail(context, report, photoPath, i + 1);
                  },
                ),
              ),
            ],

            // Admin feedback banner (if needs_correction or rejected)
            if (report.adminComment != null && report.adminComment!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.errorContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.comment, size: 16, color: AppColors.alertError),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Admin Note: ${report.adminComment!}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.onErrorContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Edit Action (Only available for drafts or needs_correction)
            if (canEdit) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.edit, size: 16),
                  label: Text(
                    report.isWithin24hEditWindow
                        ? 'Edit (24h window)'
                        : (report.needsCorrection ? 'Edit & Resubmit' : 'Edit Draft'),
                  ),
                  onPressed: () {
                    context.push(RoutePaths.editPrachar, extra: report);
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTile({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(
              value,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  // ============================================================================
  // PHOTO THUMBNAIL WIDGET & PREVIEW DIALOG
  // ============================================================================
  // What this widget does:
  // Shows a compact 54px thumbnail preview of private photos using time-limited
  // signed URLs, and opens an enlarged viewer when tapped.
  Widget _buildReportPhotoThumbnail(
    BuildContext context,
    PracharReportModel report,
    String storagePath,
    int index,
  ) {
    return Consumer(
      builder: (ctx, ref, _) {
        final signedUrlAsync = ref.watch(signedPhotoUrlProvider(storagePath));

        return signedUrlAsync.when(
          loading: () => Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Center(
              child: SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.saffronPrimary),
              ),
            ),
          ),
          error: (_, __) => Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.broken_image, size: 18, color: AppColors.alertError),
          ),
          data: (url) {
            if (url == null) {
              return Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: const Icon(Icons.photo, size: 20, color: AppColors.saffronPrimary),
              );
            }

            return InkWell(
              onTap: () => _showPhotoDialog(context, url, report.locationName, index),
              borderRadius: BorderRadius.circular(6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(
                  url,
                  width: 54,
                  height: 54,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 54,
                    height: 54,
                    color: AppColors.surfaceVariant,
                    child: const Icon(Icons.broken_image, size: 18, color: AppColors.alertError),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showPhotoDialog(BuildContext context, String photoUrl, String location, int photoNumber) {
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
              constraints: const BoxConstraints(maxHeight: 380),
              child: InteractiveViewer(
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
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
