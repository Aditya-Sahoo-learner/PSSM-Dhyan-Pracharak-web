// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - EVENTS & RETREATS DIRECTORY SCREEN
// ==============================================================================
//
// What this file does:
// Displays all scheduled meditation camps, full moon dhyana mahotsavs, master workshops,
// and spiritual retreats across the 30 districts of Odisha.
//
// Features:
// 1. Upcoming vs Past event tabs (ଆଗାମୀ ଏବଂ ପୂର୍ବ କାର୍ଯ୍ୟକ୍ରମ).
// 2. Search by event title, venue, district, or lead organizer.
// 3. District and Event Type filters.
// 4. Role-based event scheduling (District Coordinators for their district, State Admins statewide).
// 5. In-memory demo support for testing offline.
//
// Why it is needed:
// Prevents scheduling clashes between nearby districts and keeps volunteers informed
// of state-level dhyana gatherings.
//
// What may safely be changed:
// - Labels, titles, and hint texts marked with `[CUSTOMIZE HERE]`.
//
// What should NOT be changed without developer help:
// - Provider subscriptions, filters, and role-based permissions.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/event_model.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/events_service.dart';
import '../../../services/storage_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedDistrict = 'All Districts';
  String _selectedEventType = 'All Types';
  bool _showUpcomingOnly = true;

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

    // District Coordinator scope enforcement
    final effectiveDistrict = userRole == UserRole.districtCoordinator
        ? currentUser?.assignedDistrict
        : (_selectedDistrict == 'All Districts' ? null : _selectedDistrict);

    final filter = EventsFilter(
      searchQuery: _searchQuery,
      district: effectiveDistrict,
      eventType: _selectedEventType == 'All Types' ? null : _selectedEventType,
      isUpcomingOnly: _showUpcomingOnly,
    );

    final eventsAsync = ref.watch(eventsListProvider(filter));

    // Can this user schedule events?
    final canSchedule = userRole == UserRole.stateAdmin ||
        userRole == UserRole.districtCoordinator ||
        userRole == UserRole.centerInCharge;

    return AppScaffold(
      // [CUSTOMIZE HERE] Screen Title
      title: 'Events & Camps (କାର୍ଯ୍ୟକ୍ରମ)',
      floatingActionButton: canSchedule
          ? FloatingActionButton.extended(
              onPressed: () => context.go(RoutePaths.addEvent),
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('Schedule Event'),
              tooltip: 'Schedule a new meditation camp or workshop',
            )
          : null,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(eventsListProvider(filter));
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
                        'Demo mode — Showing sample PSSM Odisha events. You can schedule new events in-memory.',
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
                hintText: 'Search events by name, venue, or district...',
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

            // Upcoming vs Past Filter Chips Row
            Row(
              children: [
                ChoiceChip(
                  label: const Text('Upcoming (ଆଗାମୀ)'),
                  selected: _showUpcomingOnly,
                  selectedColor: AppColors.saffronContainer,
                  labelStyle: TextStyle(
                    fontWeight: _showUpcomingOnly ? FontWeight.bold : FontWeight.normal,
                    color: _showUpcomingOnly ? AppColors.saffronDark : AppColors.textPrimary,
                  ),
                  onSelected: (selected) {
                    if (selected) setState(() => _showUpcomingOnly = true);
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Past / Completed (ପୂର୍ବ)'),
                  selected: !_showUpcomingOnly,
                  selectedColor: AppColors.saffronContainer,
                  labelStyle: TextStyle(
                    fontWeight: !_showUpcomingOnly ? FontWeight.bold : FontWeight.normal,
                    color: !_showUpcomingOnly ? AppColors.saffronDark : AppColors.textPrimary,
                  ),
                  onSelected: (selected) {
                    if (selected) setState(() => _showUpcomingOnly = false);
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Filter Options Card
            Card(
              elevation: 0.5,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // District Filter (Visible for State Admin and general viewers)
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
                                    child: Text(
                                      d,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                                    ),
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

                        // Event Type Dropdown Filter
                        Expanded(
                          flex: 2,
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _selectedEventType,
                              icon: const Icon(Icons.tune, size: 18, color: AppColors.saffronPrimary),
                              items: ['All Types', ...AppConstants.eventTypes].map((type) {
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
                                if (val != null) setState(() => _selectedEventType = val);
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

            // Events List Section
            eventsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48.0),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: AppColors.saffronPrimary),
                      SizedBox(height: 12),
                      Text('Loading events calendar...', style: TextStyle(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
              error: (err, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 32.0),
                child: Center(
                  child: Text('Failed to load events: $err', style: const TextStyle(color: Colors.red)),
                ),
              ),
              data: (events) {
                if (events.isEmpty) {
                  return EmptyStateCard(
                    icon: Icons.event_busy,
                    title: _showUpcomingOnly ? 'No Upcoming Events' : 'No Past Events Found',
                    message: _showUpcomingOnly
                        ? 'There are no scheduled camps in this district yet. Tap below to schedule one.'
                        : 'No completed events found matching your search filters.',
                    actionLabel: canSchedule && _showUpcomingOnly
                        ? 'Schedule First Event (ନୂତନ କାର୍ଯ୍ୟକ୍ରମ)'
                        : null,
                    onAction: canSchedule && _showUpcomingOnly
                        ? () => context.go(RoutePaths.addEvent)
                        : null,
                  );
                }

                return Column(
                  children: events.map((event) {
                    final canEdit = userRole == UserRole.stateAdmin ||
                        (userRole == UserRole.districtCoordinator &&
                            currentUser?.assignedDistrict?.toLowerCase() == event.district.toLowerCase()) ||
                        currentUser?.id == event.organizerId;

                    return _buildEventCard(
                      context: context,
                      event: event,
                      canEdit: canEdit,
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  /// Builds a modern, informative card for a single event:
  Widget _buildEventCard({
    required BuildContext context,
    required EventModel event,
    required bool canEdit,
  }) {
    final statusColor = _getEventStatusColor(event.status);

    return Card(
      elevation: 0.8,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          context.push(RoutePaths.eventDetail, extra: event);
        },
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Type Tag & Status Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Event Type Chip
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.saffronContainer.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        event.eventType,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.saffronDark),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Status Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          event.isCompleted ? Icons.check_circle : (event.isCancelled ? Icons.cancel : Icons.schedule),
                          size: 12,
                          color: statusColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          AppConstants.eventStatusLabel(event.status),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Banner / Thumbnail + Title Row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildEventThumbnail(event),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.title,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 6),
                        // Date & Time Row
                        Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 14, color: AppColors.saffronPrimary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                DateFormat('dd MMM yyyy (EEEE)').format(event.eventDate),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                              ),
                            ),
                          ],
                        ),
                        if (event.startTime != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.access_time, size: 14, color: AppColors.textSecondary),
                              const SizedBox(width: 4),
                              Text(
                                '${event.startTime}${event.endTime != null ? ' - ${event.endTime}' : ''}',
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Venue & District Row

            // Venue & District Row
            Row(
              children: [
                const Icon(Icons.place, size: 14, color: AppColors.meditationGreen),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${event.venue}, ${event.district}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Expected Attendees & Organizer Row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.people_outline, size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        'Expected: ${event.expectedAttendees}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (event.organizerName != null)
                  Expanded(
                    child: Text(
                      'Org: ${event.organizerName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),

                // Edit Button if authorized
                if (canEdit)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.edit, size: 14, color: AppColors.saffronDark),
                    label: const Text('Edit', style: TextStyle(fontSize: 12, color: AppColors.saffronDark)),
                    onPressed: () {
                      context.push(RoutePaths.editEvent, extra: event);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  }

  Widget _buildEventThumbnail(EventModel event) {
    final photos = ref.watch(eventPhotosProvider(event.id)).valueOrNull;
    final primaryPhoto = photos?.where((p) => p.isPrimary).firstOrNull ?? photos?.firstOrNull;
    final storagePath = primaryPhoto?.storagePath;

    if (storagePath != null && storagePath.isNotEmpty) {
      final demoBytes = StorageService.getCachedDemoBytes(storagePath);
      if (demoBytes != null) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(demoBytes, width: 48, height: 48, fit: BoxFit.cover),
        );
      }
      final signedUrlAsync = ref.watch(signedEventPhotoUrlProvider(storagePath));
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 48,
          height: 48,
          child: signedUrlAsync.when(
            data: (url) {
              if (url != null && url.isNotEmpty) {
                return Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _buildEventFallbackThumbnail(),
                );
              }
              return _buildEventFallbackThumbnail();
            },
            loading: () => Container(
              color: AppColors.saffronContainer,
              child: const Center(
                child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.saffronPrimary),
                ),
              ),
            ),
            error: (_, __) => _buildEventFallbackThumbnail(),
          ),
        ),
      );
    }
    return _buildEventFallbackThumbnail();
  }

  Widget _buildEventFallbackThumbnail() {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.saffronContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Center(
        child: Icon(Icons.event_note, color: AppColors.saffronDark, size: 24),
      ),
    );
  }

  Color _getEventStatusColor(String status) {
    switch (status) {
      case AppConstants.eventScheduled:
        return AppColors.saffronDark;
      case AppConstants.eventOngoing:
        return Colors.blue.shade700;
      case AppConstants.eventCompleted:
        return AppColors.meditationGreen;
      case AppConstants.eventCancelled:
        return Colors.red.shade700;
      default:
        return AppColors.textSecondary;
    }
  }
}
