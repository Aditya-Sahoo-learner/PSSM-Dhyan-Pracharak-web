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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effectiveCenter = center;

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
    final photosAsync = ref.watch(centerPhotosProvider(effectiveCenter.id));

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
                              Text(
                                effectiveCenter.name,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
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

                    // District & Village
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 16, color: AppColors.saffronPrimary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${effectiveCenter.villageOrCity != null ? '${effectiveCenter.villageOrCity}, ' : ''}${effectiveCenter.district}',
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

                    // Timings & Seating Capacity
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Icon(Icons.schedule, size: 16, color: AppColors.textSecondary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  effectiveCenter.meditationTimings,
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ),
                            ],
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

                    if (effectiveCenter.notes != null && effectiveCenter.notes!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          effectiveCenter.notes!,
                          style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: AppColors.textSecondary),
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
            const SizedBox(height: 20),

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

