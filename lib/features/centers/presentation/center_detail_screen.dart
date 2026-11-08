// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - DHYANA KENDRA DETAIL SCREEN & PHOTO GALLERY
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/center_model.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/centers_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/photo_gallery_widget.dart';
import 'assign_incharge_dialog.dart';

class CenterDetailScreen extends ConsumerWidget {
  final CenterModel? center;
  final String? centerId;

  const CenterDetailScreen({
    super.key,
    this.center,
    this.centerId,
  });

  bool _canEditCenter(CenterModel c, dynamic currentUser) {
    if (currentUser == null) return false;
    final role = currentUser.role as UserRole? ?? UserRole.volunteerMaster;
    if (role == UserRole.stateAdmin) return true;
    if (role == UserRole.districtCoordinator) {
      return currentUser.assignedDistrict != null &&
          currentUser.assignedDistrict.toString().toLowerCase() == c.district.toLowerCase();
    }
    if (role == UserRole.centerInCharge) {
      return (c.inchargeId != null && c.inchargeId == currentUser.id) ||
          (currentUser.assignedCenterId != null && currentUser.assignedCenterId == c.id);
    }
    return false;
  }

  bool _canAssignIncharge(CenterModel c, dynamic currentUser) {
    if (currentUser == null) return false;
    final role = currentUser.role as UserRole? ?? UserRole.volunteerMaster;
    if (role == UserRole.stateAdmin) return true;
    if (role == UserRole.districtCoordinator) {
      if (currentUser.isApproved != true) return false;
      return currentUser.assignedDistrict != null &&
          currentUser.assignedDistrict.toString().toLowerCase() == c.district.toLowerCase();
    }
    return false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // If centerId was passed or we want fresh updates from provider:
    final effectiveId = center?.id ?? centerId;
    final liveCenterAsync = effectiveId != null ? ref.watch(centerDetailProvider(effectiveId)) : null;
    final effectiveCenter = liveCenterAsync?.valueOrNull ?? center;

    if (effectiveCenter == null) {
      return AppScaffold(
        title: 'Center Details',
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.temple_buddhist_outlined, size: 48, color: AppColors.textTertiary),
              const SizedBox(height: 12),
              const Text('Kendra not found', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => context.go(RoutePaths.centers),
                child: const Text('Return to Kendras List'),
              ),
            ],
          ),
        ),
      );
    }

    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final canEdit = _canEditCenter(effectiveCenter, currentUser);
    final canAssign = _canAssignIncharge(effectiveCenter, currentUser);

    final photosAsync = ref.watch(centerPhotosProvider(effectiveCenter.id));
    final assignmentsAsync = ref.watch(centerAssignmentsProvider(effectiveCenter.id));

    // Status styling
    Color statusColor;
    Color statusBg;
    String statusTitle;

    switch (effectiveCenter.status) {
      case 'active':
        statusColor = AppColors.alertSuccess;
        statusBg = AppColors.alertSuccess.withValues(alpha: 0.12);
        statusTitle = 'Active (କାର୍ଯ୍ୟକ୍ଷମ)';
        break;
      case 'under_construction':
        statusColor = AppColors.saffronPrimary;
        statusBg = AppColors.saffronContainer;
        statusTitle = 'Building (ନିର୍ମାଣାଧୀନ)';
        break;
      case 'inactive':
      default:
        statusColor = AppColors.textTertiary;
        statusBg = Colors.grey.withValues(alpha: 0.15);
        statusTitle = 'Inactive';
        break;
    }

    return AppScaffold(
      title: effectiveCenter.name,
      actions: [
        if (canEdit)
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: AppColors.saffronPrimary),
            tooltip: 'Edit Kendra Details & Photos',
            onPressed: () {
              context.push(RoutePaths.editCenter, extra: effectiveCenter);
            },
          ),
      ],
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(centerPhotosProvider(effectiveCenter.id));
          ref.invalidate(centerAssignmentsProvider(effectiveCenter.id));
          if (effectiveId != null) {
            ref.invalidate(centerDetailProvider(effectiveId));
          }
        },
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            // Center Header Card
            Card(
              elevation: 0.8,
              child: Padding(
                padding: AppDimensions.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.saffronContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.temple_buddhist, color: AppColors.saffronPrimary, size: 28),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      effectiveCenter.name,
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                    ),
                                  ),
                                  if (effectiveCenter.code != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.saffronContainer,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.3)),
                                      ),
                                      child: Text(
                                        effectiveCenter.code!,
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.saffronDark),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.saffronPrimary.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      effectiveCenter.centerType,
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: statusBg,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      statusTitle,
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // District, Block & Village
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 16, color: AppColors.saffronPrimary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${effectiveCenter.villageOrCity != null ? '${effectiveCenter.villageOrCity}, ' : ''}${effectiveCenter.block != null ? '${effectiveCenter.block}, ' : ''}${effectiveCenter.district}${effectiveCenter.pinCode != null ? ' - ${effectiveCenter.pinCode}' : ''}',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    if (effectiveCenter.address != null && effectiveCenter.address!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.only(left: 24.0),
                        child: Text(
                          effectiveCenter.address!,
                          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),

                    // Operating Hours & Days
                    Row(
                      children: [
                        const Icon(Icons.schedule, size: 16, color: AppColors.saffronDark),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            effectiveCenter.openingTime != null && effectiveCenter.closingTime != null
                                ? 'Hours: ${effectiveCenter.openingTime} - ${effectiveCenter.closingTime}'
                                : 'Timings: ${effectiveCenter.meditationTimings}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                          ),
                        ),
                        Row(
                          children: [
                            const Icon(Icons.people_outline, size: 16, color: AppColors.textSecondary),
                            const SizedBox(width: 6),
                            Text(
                              '${effectiveCenter.seatingCapacity} seats',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ],
                    ),

                    if (effectiveCenter.regularMeditationDays?.isNotEmpty == true) ...[
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.only(left: 24.0),
                        child: Text(
                          'Meditation Days: ${effectiveCenter.regularMeditationDays}',
                          style: const TextStyle(fontSize: 12, color: AppColors.meditationGreen, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],

                    // Contact Person & Phone
                    if (effectiveCenter.contactPerson != null || effectiveCenter.contactNumber != null || effectiveCenter.email != null) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.contact_phone_outlined, size: 16, color: AppColors.meditationGreen),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Contact: ${effectiveCenter.contactPerson ?? 'Help Desk'}${effectiveCenter.contactNumber != null ? ' (${effectiveCenter.contactNumber})' : ''}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                            ),
                          ),
                        ],
                      ),
                      if (effectiveCenter.email != null) ...[
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.only(left: 24.0),
                          child: Text(
                            'Email: ${effectiveCenter.email}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ],

                    // Description & Notes
                    if (effectiveCenter.description != null && effectiveCenter.description!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          effectiveCenter.description!,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ),
                    ],

                    if (effectiveCenter.notes != null && effectiveCenter.notes!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(left: 4.0),
                        child: Text(
                          'Note: ${effectiveCenter.notes!}',
                          style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: AppColors.textTertiary),
                        ),
                      ),
                    ],

                    if (effectiveCenter.mapUrl != null && effectiveCenter.mapUrl!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          icon: const Icon(Icons.map_outlined, size: 16),
                          label: const Text('Open Map / Link'),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: effectiveCenter.mapUrl ?? ''));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Map URL copied to clipboard!')),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Centre In-Charge Section
            Card(
              elevation: 0.8,
              child: Padding(
                padding: AppDimensions.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.person_pin, size: 20, color: AppColors.saffronPrimary),
                            SizedBox(width: 8),
                            Text(
                              'Centre In-Charge (କେନ୍ଦ୍ର ଦାୟିତ୍ୱଧାରୀ)',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                            ),
                          ],
                        ),
                        if (canAssign)
                          TextButton.icon(
                            icon: const Icon(Icons.manage_accounts, size: 16),
                            label: Text(effectiveCenter.inchargeId != null ? 'Change In-Charge' : 'Assign In-Charge'),
                            onPressed: () async {
                              final updated = await AssignInchargeDialog.show(context, effectiveCenter);
                              if (updated == true && effectiveId != null) {
                                ref.invalidate(centerDetailProvider(effectiveId));
                                ref.invalidate(centerAssignmentsProvider(effectiveCenter.id));
                              }
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (effectiveCenter.inchargeName != null) ...[
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: AppColors.saffronPrimary,
                            foregroundColor: Colors.white,
                            child: Text(effectiveCenter.inchargeName![0].toUpperCase()),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  effectiveCenter.inchargeName!,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                                const Text(
                                  'Active Centre In-Charge',
                                  style: TextStyle(fontSize: 12, color: AppColors.meditationGreen, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.amber.shade300),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, size: 20, color: Colors.amber.shade900),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'No Centre In-charge is currently assigned to this center.',
                                style: TextStyle(fontSize: 12, color: Colors.brown),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Assignment History Accordion / Card
            assignmentsAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
              data: (assignments) {
                if (assignments.isEmpty) return const SizedBox.shrink();

                return Card(
                  elevation: 0.5,
                  child: ExpansionTile(
                    leading: const Icon(Icons.history_edu, color: AppColors.saffronDark),
                    title: Text(
                      'Assignment History (${assignments.length})',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    children: assignments.map((a) {
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          a.isActive ? Icons.check_circle : Icons.history,
                          color: a.isActive ? AppColors.alertSuccess : AppColors.textTertiary,
                          size: 18,
                        ),
                        title: Text(
                          a.inchargeName ?? 'In-Charge ID: ${a.inchargeId}',
                          style: TextStyle(
                            fontWeight: a.isActive ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        subtitle: Text(
                          'Assigned: ${a.assignedAt.toLocal().toString().split(' ')[0]}'
                          '${a.assignerName != null ? ' by ${a.assignerName}' : ''}'
                          '${a.notes != null ? ' • ${a.notes}' : ''}',
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),

            // Photo Gallery Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.photo_library, size: 20, color: AppColors.saffronPrimary),
                    SizedBox(width: 8),
                    Text(
                      'Photo Gallery (ଫଟୋ ଗ୍ୟାଲେରୀ)',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                  ],
                ),
                if (canEdit)
                  TextButton.icon(
                    icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
                    label: const Text('Manage Photos'),
                    onPressed: () {
                      context.push(RoutePaths.editCenter, extra: effectiveCenter);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Photos Gallery Viewer
            photosAsync.when(
              loading: () => const PhotoGalleryWidget(
                items: [],
                bucket: AppConstants.centerPhotosBucket,
                isLoading: true,
              ),
              error: (err, _) => PhotoGalleryWidget(
                items: const [],
                bucket: AppConstants.centerPhotosBucket,
                errorMessage: 'Failed to load photos: ${err.toString().replaceAll('Exception: ', '')}',
                onRetry: () => ref.invalidate(centerPhotosProvider(effectiveCenter.id)),
              ),
              data: (photos) {
                final galleryItems = photos.map((p) {
                  return PhotoGalleryItem(
                    id: p.id,
                    storagePath: p.storagePath,
                    isPrimary: p.isPrimary,
                    caption: p.isPrimary ? 'Primary Photo' : null,
                  );
                }).toList();

                return PhotoGalleryWidget(
                  items: galleryItems,
                  bucket: AppConstants.centerPhotosBucket,
                  emptyTitle: 'No Photos Uploaded Yet',
                  emptyMessage: canEdit
                      ? 'Tap "Manage Photos" to upload up to 6 photos of this Kendra.'
                      : 'Photos of this Dhyana Kendra will appear here once added.',
                );
              },
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}
