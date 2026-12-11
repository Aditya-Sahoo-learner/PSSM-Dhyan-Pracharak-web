// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - EVENT DETAIL SCREEN & PHOTO GALLERY
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/event_model.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/events_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/photo_gallery_widget.dart';

class EventDetailScreen extends ConsumerWidget {
  final EventModel? event;
  final String? eventId;

  const EventDetailScreen({
    super.key,
    this.event,
    this.eventId,
  });

  bool _canEditEvent(EventModel e, dynamic currentUser) {
    if (currentUser == null) return false;
    final role = currentUser.role as UserRole? ?? UserRole.volunteerMaster;
    if (role == UserRole.stateAdmin) return true;
    if (role == UserRole.districtCoordinator) {
      return currentUser.assignedDistrict != null &&
          currentUser.assignedDistrict.toString().toLowerCase() == e.district.toLowerCase();
    }
    return currentUser.id == e.organizerId;
  }

  Color _getEventStatusColor(String status) {
    switch (status) {
      case 'ongoing':
        return AppColors.alertWarning;
      case 'completed':
        return AppColors.alertSuccess;
      case 'cancelled':
        return AppColors.alertError;
      case 'scheduled':
      default:
        return AppColors.saffronPrimary;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effectiveEvent = event;

    if (effectiveEvent == null) {
      return AppScaffold(
        title: 'Event Details',
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.event_busy, size: 48, color: AppColors.textTertiary),
              const SizedBox(height: 12),
              const Text('Event not found', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => context.go(RoutePaths.events),
                child: const Text('Return to Events List'),
              ),
            ],
          ),
        ),
      );
    }

    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final canEdit = _canEditEvent(effectiveEvent, currentUser);
    final photosAsync = ref.watch(eventPhotosProvider(effectiveEvent.id));
    final statusColor = _getEventStatusColor(effectiveEvent.status);

    return AppScaffold(
      title: effectiveEvent.title,
      actions: [
        if (canEdit)
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: AppColors.saffronPrimary),
            tooltip: 'Edit Event Details & Photos',
            onPressed: () {
              context.push(RoutePaths.editEvent, extra: effectiveEvent);
            },
          ),
      ],
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(eventPhotosProvider(effectiveEvent.id));
        },
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            // Event Details Card
            Card(
              elevation: 0.8,
              child: Padding(
                padding: AppDimensions.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Type & Status Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.saffronContainer.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              effectiveEvent.eventType,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.saffronDark),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            AppConstants.eventStatusLabel(effectiveEvent.status),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: statusColor),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Title
                    Text(
                      effectiveEvent.title,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Chip(
                          avatar: Icon(
                            effectiveEvent.deliveryMode == 'online'
                                ? Icons.videocam_rounded
                                : (effectiveEvent.deliveryMode == 'hybrid'
                                    ? Icons.hub_rounded
                                    : Icons.temple_buddhist_rounded),
                            size: 16,
                            color: AppColors.saffronDark,
                          ),
                          label: Text(
                            effectiveEvent.deliveryMode == 'online'
                                ? 'Online Session'
                                : (effectiveEvent.deliveryMode == 'hybrid' ? 'Hybrid (In-Person + Online)' : 'In-Person Kendra'),
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        Chip(
                          avatar: const Icon(Icons.translate_rounded, size: 16, color: AppColors.meditationGreen),
                          label: Text(
                            effectiveEvent.eventLanguage.toUpperCase(),
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    if (effectiveEvent.hasMeetingLink && (effectiveEvent.isScheduled || effectiveEvent.isOngoing)) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.meditationGreen,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.video_call_rounded),
                          label: const Text('Join Online Session'),
                          onPressed: () async {
                            final uri = Uri.tryParse(effectiveEvent.meetingUrl!.trim());
                            if (uri != null) {
                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                            }
                          },
                        ),
                      ),
                    ],
                    if (effectiveEvent.hasRegistrationLink) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.app_registration_rounded),
                          label: const Text('Register / Enrol'),
                          onPressed: () async {
                            final uri = Uri.tryParse(effectiveEvent.registrationUrl!.trim());
                            if (uri != null) {
                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                            }
                          },
                        ),
                      ),
                    ],
                    const Divider(height: 24),

                    // Date & Time
                    Row(
                      children: [
                        const Icon(Icons.calendar_today, size: 16, color: AppColors.saffronPrimary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            DateFormat('dd MMMM yyyy (EEEE)').format(effectiveEvent.eventDate),
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    if (effectiveEvent.startTime != null) ...[
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.only(left: 24.0),
                        child: Row(
                          children: [
                            const Icon(Icons.access_time, size: 14, color: AppColors.textSecondary),
                            const SizedBox(width: 6),
                            Text(
                              '${effectiveEvent.startTime}${effectiveEvent.endTime != null ? ' - ${effectiveEvent.endTime}' : ''}',
                              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),

                    // Venue & District
                    Row(
                      children: [
                        const Icon(Icons.place, size: 16, color: AppColors.meditationGreen),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${effectiveEvent.venue}, ${effectiveEvent.district}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Attendance & Organizer
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Icon(Icons.group, size: 16, color: AppColors.textSecondary),
                              const SizedBox(width: 6),
                              Text(
                                effectiveEvent.actualAttendees != null
                                    ? 'Actual: ${effectiveEvent.actualAttendees} (Expected: ${effectiveEvent.expectedAttendees})'
                                    : 'Expected: ${effectiveEvent.expectedAttendees} meditators',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    if (effectiveEvent.organizerName != null && effectiveEvent.organizerName!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.person_outline, size: 16, color: AppColors.textSecondary),
                          const SizedBox(width: 6),
                          Text(
                            'Organizer: ${effectiveEvent.organizerName}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ],

                    if (effectiveEvent.description != null && effectiveEvent.description!.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          effectiveEvent.description!,
                          style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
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
                      'Event Photos (କାର୍ଯ୍ୟକ୍ରମ ଫଟୋ)',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                  ],
                ),
                if (canEdit)
                  TextButton.icon(
                    icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
                    label: const Text('Manage Photos'),
                    onPressed: () {
                      context.push(RoutePaths.editEvent, extra: effectiveEvent);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Photos Gallery
            photosAsync.when(
              loading: () => const PhotoGalleryWidget(
                items: [],
                bucket: AppConstants.eventPhotosBucket,
                isLoading: true,
              ),
              error: (err, _) => PhotoGalleryWidget(
                items: const [],
                bucket: AppConstants.eventPhotosBucket,
                errorMessage: 'Failed to load event photos: ${err.toString().replaceAll('Exception: ', '')}',
                onRetry: () => ref.invalidate(eventPhotosProvider(effectiveEvent.id)),
              ),
              data: (photos) {
                final galleryItems = photos.map((p) {
                  return PhotoGalleryItem(
                    id: p.id,
                    storagePath: p.storagePath,
                    isPrimary: p.isPrimary,
                    caption: p.isPrimary ? 'Banner Photo' : null,
                  );
                }).toList();

                return PhotoGalleryWidget(
                  items: galleryItems,
                  bucket: AppConstants.eventPhotosBucket,
                  emptyTitle: 'No Event Photos Uploaded Yet',
                  emptyMessage: canEdit
                      ? 'Tap "Manage Photos" to upload banner and event camp photos (up to 9).'
                      : 'Photos from this event will be shared here.',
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

