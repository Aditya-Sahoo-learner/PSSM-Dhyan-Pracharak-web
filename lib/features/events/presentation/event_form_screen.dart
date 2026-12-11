// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - SCHEDULE / EDIT EVENT FORM
// ==============================================================================
//
// What this file does:
// Provides a mobile-first form to schedule and update PSSM Odisha events, such as:
// - Full Moon Meditation Camps (ପୂର୍ଣ୍ଣିମା ଧ୍ୟାନ)
// - Dhyana Mahotsavs (ମହାଧ୍ୟାନ ମହୋତ୍ସବ)
// - Master Training Workshops (କର୍ମଶାଳା)
// - Mega Prachar Drives (ପ୍ରଚାର ଅଭିଯାନ)
//
// Why it is needed:
// Coordinates spiritual gatherings across all 30 districts of Odisha.
// Enforces database security so District Coordinators can schedule events only
// within their assigned district, while State Admins can organize statewide events.
//
// What may safely be changed:
// - Labels, hint texts, and instructions marked with `[CUSTOMIZE HERE]`.
// - Default expected attendee numbers.
//
// What should NOT be changed without developer help:
// - Security checks and role-based district locks.
// - Database field names in EventModel mapping.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/app_user.dart';
import '../../../models/event_model.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/centers_service.dart';
import '../../../services/events_service.dart';
import '../../../services/storage_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/multi_photo_picker_widget.dart';

class EventFormScreen extends ConsumerStatefulWidget {
  final EventModel? initialEvent;

  const EventFormScreen({super.key, this.initialEvent});

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleController;
  late TextEditingController _venueController;
  late TextEditingController _attendeesController;
  late TextEditingController _descriptionController;
  late TextEditingController _meetingUrlController;
  late TextEditingController _registrationUrlController;

  late DateTime _selectedDate;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;

  late String _selectedEventType;
  late String _selectedDistrict;
  String? _selectedCenterId;
  late String _selectedStatus;
  late String _deliveryMode;
  String? _meetingPlatform;
  late String _eventLanguage;

  bool _isSaving = false;
  String? _errorMessage;

  List<PendingPhotoItem> _pendingPhotos = [];
  List<ExistingPhotoItem> _existingPhotos = [];
  String? _savedEventId;

  @override
  void initState() {
    super.initState();
    final event = widget.initialEvent;

    _titleController = TextEditingController(text: event?.title ?? '');
    _venueController = TextEditingController(text: event?.venue ?? '');
    _attendeesController = TextEditingController(
      text: event != null ? event.expectedAttendees.toString() : '50',
    );
    _descriptionController = TextEditingController(text: event?.description ?? '');
    _meetingUrlController = TextEditingController(text: event?.meetingUrl ?? '');
    _registrationUrlController = TextEditingController(text: event?.registrationUrl ?? '');

    _selectedDate = event?.eventDate ?? DateTime.now().add(const Duration(days: 3));

    // Parse start time if existing
    if (event?.startTime != null && event!.startTime!.isNotEmpty) {
      _startTime = _parseTimeString(event.startTime!);
    } else {
      _startTime = const TimeOfDay(hour: 6, minute: 0); // 6:00 AM default
    }

    if (event?.endTime != null && event!.endTime!.isNotEmpty) {
      _endTime = _parseTimeString(event.endTime!);
    } else {
      _endTime = const TimeOfDay(hour: 8, minute: 0); // 8:00 AM default
    }

    _selectedEventType = event?.eventType ?? AppConstants.eventTypes.first;
    _selectedDistrict = event?.district ?? AppConstants.odishaDistricts.first;
    _selectedCenterId = event?.centerId;
    _selectedStatus = event?.status ?? AppConstants.eventScheduled;
    _deliveryMode = event?.deliveryMode ?? 'offline';
    _meetingPlatform = event?.meetingPlatform ?? 'zoom';
    _eventLanguage = event?.eventLanguage ?? 'odia';

    if (event != null) {
      _savedEventId = event.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadExistingPhotos(event.id);
      });
    }
  }

  Future<void> _loadExistingPhotos(String eventId) async {
    try {
      final photos = await ref.read(eventsServiceProvider).fetchEventPhotos(eventId);
      if (!mounted) return;
      setState(() {
        _existingPhotos = photos.map((p) {
          return ExistingPhotoItem(
            id: p.id,
            storagePath: p.storagePath,
            isPrimary: p.isPrimary,
            sortOrder: p.sortOrder,
          );
        }).toList();
      });
    } catch (_) {}
  }

  Future<void> _handleDeleteExistingPhoto(ExistingPhotoItem photo) async {
    final eventId = _savedEventId ?? widget.initialEvent?.id;
    if (eventId == null) return;
    try {
      await ref.read(eventsServiceProvider).deleteEventPhoto(
            photoId: photo.id,
            eventId: eventId,
            storagePath: photo.storagePath,
          );
      setState(() {
        _existingPhotos.removeWhere((p) => p.id == photo.id);
        if (photo.isPrimary && _existingPhotos.isNotEmpty) {
          _existingPhotos[0] = ExistingPhotoItem(
            id: _existingPhotos[0].id,
            storagePath: _existingPhotos[0].storagePath,
            isPrimary: true,
            sortOrder: _existingPhotos[0].sortOrder,
          );
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete photo: $e')),
        );
      }
    }
  }

  Future<void> _handleSetExistingPrimary(String photoId) async {
    final eventId = _savedEventId ?? widget.initialEvent?.id;
    if (eventId == null) return;
    try {
      await ref.read(eventsServiceProvider).setEventPrimaryPhoto(
            photoId: photoId,
            eventId: eventId,
          );
      setState(() {
        _existingPhotos = _existingPhotos.map((p) {
          return ExistingPhotoItem(
            id: p.id,
            storagePath: p.storagePath,
            isPrimary: p.id == photoId,
            sortOrder: p.sortOrder,
          );
        }).toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to set primary banner: $e')),
        );
      }
    }
  }

  TimeOfDay? _parseTimeString(String timeStr) {
    try {
      final parts = timeStr.trim().split(RegExp(r'[: ]'));
      if (parts.length >= 2) {
        int hour = int.parse(parts[0]);
        final int minute = int.parse(parts[1]);
        if (timeStr.toUpperCase().contains('PM') && hour < 12) hour += 12;
        if (timeStr.toUpperCase().contains('AM') && hour == 12) hour = 0;
        return TimeOfDay(hour: hour, minute: minute);
      }
    } catch (_) {}
    return null;
  }

  String _formatTimeOfDay(TimeOfDay tod) {
    final now = DateTime.now();
    final dt = DateTime(now.year, now.month, now.day, tod.hour, tod.minute);
    return DateFormat('hh:mm a').format(dt);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _venueController.dispose();
    _attendeesController.dispose();
    _descriptionController.dispose();
    _meetingUrlController.dispose();
    _registrationUrlController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickStartTime(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime ?? const TimeOfDay(hour: 6, minute: 0),
    );
    if (picked != null) {
      setState(() => _startTime = picked);
    }
  }

  Future<void> _pickEndTime(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime ?? const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked != null) {
      setState(() => _endTime = picked);
    }
  }

  void _navigateBackOrToEvents() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.events);
    }
  }

  Future<void> _handleSave({required AppUser? currentUser}) async {
    if (!_formKey.currentState!.validate()) return;

    final userRole = currentUser?.role ?? UserRole.volunteerMaster;
    final myDistrict = currentUser?.assignedDistrict;

    // Enforce district lock for District Coordinators
    String effectiveDistrict = _selectedDistrict;
    if (userRole == UserRole.districtCoordinator && myDistrict != null) {
      effectiveDistrict = myDistrict;
    }

    final expectedCount = int.tryParse(_attendeesController.text.trim()) ?? 0;
    final isOnlineOnly = _deliveryMode == 'online';

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final eventToSave = EventModel(
      id: widget.initialEvent?.id ?? '',
      title: _titleController.text.trim(),
      district: effectiveDistrict,
      centerId: isOnlineOnly ? null : _selectedCenterId,
      venue: isOnlineOnly ? 'Online' : _venueController.text.trim(),
      eventDate: _selectedDate,
      startTime: _startTime != null ? _formatTimeOfDay(_startTime!) : null,
      endTime: _endTime != null ? _formatTimeOfDay(_endTime!) : null,
      eventType: _selectedEventType,
      organizerId: widget.initialEvent?.organizerId ?? currentUser?.id ?? '',
      organizerName: widget.initialEvent?.organizerName ?? currentUser?.fullName ?? 'PSSM Coordinator',
      expectedAttendees: expectedCount,
      status: _selectedStatus,
      description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
      deliveryMode: _deliveryMode,
      meetingUrl: _deliveryMode == 'offline' || _meetingUrlController.text.trim().isEmpty
          ? null
          : _meetingUrlController.text.trim(),
      meetingPlatform: _deliveryMode == 'offline' ? null : _meetingPlatform,
      eventLanguage: _eventLanguage,
      registrationUrl: _registrationUrlController.text.trim().isEmpty
          ? null
          : _registrationUrlController.text.trim(),
    );

    try {
      final eventsService = ref.read(eventsServiceProvider);
      final EventModel savedEvent;
      if (widget.initialEvent == null) {
        savedEvent = await eventsService.createEvent(eventToSave);
      } else {
        savedEvent = await eventsService.updateEvent(eventToSave);
      }

      _savedEventId = savedEvent.id;

      ref.invalidate(eventsListProvider);
      ref.invalidate(eventPhotosProvider(savedEvent.id));

      if (_pendingPhotos.isNotEmpty) {
        await _uploadPendingPhotos(savedEvent.id);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.saffronDark,
              content: Text(
                widget.initialEvent == null
                    ? 'Event scheduled successfully! (କାର୍ଯ୍ୟକ୍ରମ ସଫଳତାର ସହ ଯୋଗ କରାଗଲା)'
                    : 'Event updated successfully! (କାର୍ଯ୍ୟକ୍ରମ ଅପଡେଟ୍ ହେଲା)',
              ),
            ),
          );
          _navigateBackOrToEvents();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _uploadPendingPhotos(String eventId) async {
    final storageService = ref.read(storageServiceProvider);
    final eventsService = ref.read(eventsServiceProvider);

    bool hasAnyFailure = false;

    for (var i = 0; i < _pendingPhotos.length; i++) {
      final item = _pendingPhotos[i];
      if (item.uploadState == PhotoUploadState.success) continue;

      setState(() {
        item.uploadState = PhotoUploadState.uploading;
        item.error = null;
      });

      try {
        final storagePath = await storageService.uploadEventPhoto(
          eventId: eventId,
          imageBytes: item.bytes,
          extension: item.extension,
        );

        await eventsService.addEventPhoto(
          eventId: eventId,
          storagePath: storagePath,
          isPrimary: item.isPrimary,
          sortOrder: i,
        );

        setState(() {
          item.uploadState = PhotoUploadState.success;
          item.uploadedStoragePath = storagePath;
        });
      } catch (e) {
        hasAnyFailure = true;
        setState(() {
          item.uploadState = PhotoUploadState.failed;
          item.error = e.toString().replaceAll('Exception: ', '');
        });
      }
    }

    ref.invalidate(eventsListProvider);
    ref.invalidate(eventPhotosProvider(eventId));

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (hasAnyFailure) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Event saved, but some photos failed to upload. Tap "Retry" on failed photos.'),
          backgroundColor: AppColors.alertWarning,
          duration: Duration(seconds: 4),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.saffronDark,
          content: Text(
            widget.initialEvent == null
                ? 'Event scheduled with photos successfully!'
                : 'Event and photos updated successfully!',
          ),
        ),
      );
      _navigateBackOrToEvents();
    }
  }

  Future<void> _retryUploadPhoto(PendingPhotoItem item) async {
    final eventId = _savedEventId ?? widget.initialEvent?.id;
    if (eventId == null) return;

    final storageService = ref.read(storageServiceProvider);
    final eventsService = ref.read(eventsServiceProvider);

    setState(() {
      item.uploadState = PhotoUploadState.uploading;
      item.error = null;
    });

    try {
      final storagePath = await storageService.uploadEventPhoto(
        eventId: eventId,
        imageBytes: item.bytes,
        extension: item.extension,
      );

      await eventsService.addEventPhoto(
        eventId: eventId,
        storagePath: storagePath,
        isPrimary: item.isPrimary,
      );

      setState(() {
        item.uploadState = PhotoUploadState.success;
        item.uploadedStoragePath = storagePath;
      });

      ref.invalidate(eventPhotosProvider(eventId));
      ref.invalidate(eventsListProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo uploaded successfully!')),
        );
      }
    } catch (e) {
      setState(() {
        item.uploadState = PhotoUploadState.failed;
        item.error = e.toString().replaceAll('Exception: ', '');
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Retry failed: ${item.error}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final userRole = currentUser?.role ?? UserRole.volunteerMaster;
    final isDistrictCoordinator = userRole == UserRole.districtCoordinator;

    // Default district to user's assigned district if DC
    if (isDistrictCoordinator && currentUser?.assignedDistrict != null) {
      _selectedDistrict = currentUser!.assignedDistrict!;
    }

    // Fetch centers for optional linking
    final centersAsync = ref.watch(centersListProvider(const CentersFilter()));
    final availableCenters = centersAsync.valueOrNull ?? [];

    final isEditing = widget.initialEvent != null;

    return AppScaffold(
      // [CUSTOMIZE HERE] Screen Title
      title: isEditing ? 'Edit Event (ସଂପାଦନ)' : 'Schedule Event (ନୂତନ କାର୍ଯ୍ୟକ୍ରମ)',
      child: SingleChildScrollView(
        padding: AppDimensions.screenPadding,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.saffronContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.event_note, color: AppColors.saffronDark, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEditing ? 'Update Event Details' : 'Plan a PSSM Odisha Gathering',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.saffronDark),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Published events appear on coordinator dashboards across Odisha.',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Error Banner
              if (_errorMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(color: Colors.red.shade800, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),

              // Event Title
              const Text('Event Title * (କାର୍ଯ୍ୟକ୍ରମର ନାମ)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  hintText: 'e.g. 108 Full Moon Meditation (ପୂର୍ଣ୍ଣିମା ମହାଧ୍ୟାନ)',
                  prefixIcon: Icon(Icons.title, color: AppColors.saffronPrimary),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter the event title';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Event Type Dropdown
              const Text('Event Type * (କାର୍ଯ୍ୟକ୍ରମର ପ୍ରକାର)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _selectedEventType,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.category, color: AppColors.saffronPrimary),
                ),
                items: AppConstants.eventTypes.map((type) {
                  return DropdownMenuItem<String>(
                    value: type,
                    child: Text(type, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedEventType = val);
                },
              ),
              const SizedBox(height: 16),

              // District Selection
              const Text('District * (ଜିଲ୍ଲା)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 6),
              if (isDistrictCoordinator)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.lock_outline, size: 18, color: AppColors.textSecondary),
                      const SizedBox(width: 8),
                      Text(
                        currentUser?.assignedDistrict ?? 'Assigned District',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      const Spacer(),
                      const Text(
                        '(Locked to your district)',
                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary, fontStyle: FontStyle.italic),
                      ),
                    ],
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _selectedDistrict,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.map, color: AppColors.saffronPrimary),
                  ),
                  items: AppConstants.odishaDistricts.map((d) {
                    return DropdownMenuItem<String>(
                      value: d,
                      child: Text(d, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedDistrict = val);
                  },
                ),
              const SizedBox(height: 16),

              // Delivery Mode & Language
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _deliveryMode,
                      decoration: const InputDecoration(labelText: 'Mode *'),
                      items: const [
                        DropdownMenuItem(value: 'offline', child: Text('Offline (Kendra)')),
                        DropdownMenuItem(value: 'online', child: Text('Online (Live)')),
                        DropdownMenuItem(value: 'hybrid', child: Text('Hybrid (Both)')),
                      ],
                      onChanged: (v) {
                        final mode = v ?? 'offline';
                        setState(() {
                          _deliveryMode = mode;
                          if (mode == 'online') {
                            _selectedCenterId = null;
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _eventLanguage,
                      decoration: const InputDecoration(labelText: 'Language *'),
                      items: const [
                        DropdownMenuItem(value: 'odia', child: Text('Odia (ଓଡ଼ିଆ)')),
                        DropdownMenuItem(value: 'hindi', child: Text('Hindi (हिन्दी)')),
                        DropdownMenuItem(value: 'english', child: Text('English')),
                        DropdownMenuItem(value: 'multilingual', child: Text('Multilingual')),
                      ],
                      onChanged: (v) => setState(() => _eventLanguage = v ?? 'odia'),
                    ),
                  ),
                ],
              ),
              if (_deliveryMode != 'offline') ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _meetingPlatform ?? 'zoom',
                  decoration: const InputDecoration(
                    labelText: 'Online Platform',
                    prefixIcon: Icon(Icons.video_call_outlined, color: AppColors.saffronPrimary),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'zoom', child: Text('Zoom')),
                    DropdownMenuItem(value: 'google_meet', child: Text('Google Meet')),
                    DropdownMenuItem(value: 'youtube', child: Text('YouTube Live')),
                    DropdownMenuItem(value: 'other', child: Text('Other Link')),
                  ],
                  onChanged: (v) => setState(() => _meetingPlatform = v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _meetingUrlController,
                  decoration: const InputDecoration(
                    labelText: 'Meeting / Stream URL *',
                    hintText: 'https://zoom.us/j/... or https://meet.google.com/...',
                    prefixIcon: Icon(Icons.link_rounded, color: AppColors.saffronPrimary),
                  ),
                  validator: (val) {
                    if (_deliveryMode != 'offline' && (val == null || val.trim().isEmpty)) {
                      return 'Enter the online meeting or stream URL';
                    }
                    return null;
                  },
                ),
              ],
              if (_deliveryMode != 'online') ...[
                const SizedBox(height: 16),

                // Venue Field (Offline & Hybrid only)
                const Text('Venue / Location * (ସ୍ଥାନ)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _venueController,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Town Hall, Nuapada or Kendra Premises',
                    prefixIcon: Icon(Icons.location_on, color: AppColors.saffronPrimary),
                  ),
                  validator: (val) {
                    if (_deliveryMode != 'online' && (val == null || val.trim().isEmpty)) {
                      return 'Please enter the venue location';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Optional Dhyana Kendra link (Offline & Hybrid only)
                const Text('Associated Dhyana Kendra (ଐଚ୍ଛିକ କେନ୍ଦ୍ର)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: _selectedCenterId,
                  decoration: const InputDecoration(
                    hintText: 'Select Kendra (Optional)',
                    prefixIcon: Icon(Icons.temple_buddhist, color: AppColors.saffronPrimary),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('None / Open Venue (କୌଣସି ନୁହେଁ)', style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                    ),
                    ...availableCenters.map((c) {
                      return DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text('${c.name} (${c.district})', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
                      );
                    }),
                  ],
                  onChanged: (val) => setState(() => _selectedCenterId = val),
                ),
              ],
              const SizedBox(height: 16),

              // Optional Registration / Enrolment Form Link (All Events)
              const Text(
                'Registration / Enrolment Form Link (Optional)',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _registrationUrlController,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  hintText: 'https://forms.gle/... (Google Form or registration link)',
                  prefixIcon: Icon(Icons.app_registration_rounded, color: AppColors.saffronPrimary),
                ),
                validator: (val) {
                  final trimmed = val?.trim() ?? '';
                  if (trimmed.isEmpty) return null;
                  final uri = Uri.tryParse(trimmed);
                  if (uri == null ||
                      !uri.hasScheme ||
                      (uri.scheme != 'http' && uri.scheme != 'https') ||
                      uri.host.isEmpty) {
                    return 'Enter a valid http:// or https:// URL';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Date & Time Row
              const Text('Event Date & Timings * (ତାରିଖ ଓ ସମୟ)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 6),
              Card(
                elevation: 0,
                color: Colors.grey.shade50,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      // Date Selector
                      InkWell(
                        onTap: () => _pickDate(context),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_month, color: AppColors.saffronPrimary, size: 20),
                              const SizedBox(width: 10),
                              Text(
                                DateFormat('EEEE, dd MMMM yyyy').format(_selectedDate),
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                              ),
                              const Spacer(),
                              const Text('Change', style: TextStyle(fontSize: 12, color: AppColors.saffronDark, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Time Pickers Row
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => _pickStartTime(context),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.grey.shade300),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.access_time, size: 16, color: AppColors.saffronPrimary),
                                    const SizedBox(width: 6),
                                    Text(
                                      _startTime != null ? _formatTimeOfDay(_startTime!) : 'Start Time',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text('to', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: InkWell(
                              onTap: () => _pickEndTime(context),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.grey.shade300),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.access_time_filled, size: 16, color: AppColors.saffronPrimary),
                                    const SizedBox(width: 6),
                                    Text(
                                      _endTime != null ? _formatTimeOfDay(_endTime!) : 'End Time',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Expected Attendees & Status Row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Expected Attendees *', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _attendeesController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.groups, color: AppColors.saffronPrimary),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Enter number';
                            if (int.tryParse(val.trim()) == null) return 'Valid number';
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Event Status *', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _selectedStatus,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                          ),
                          items: AppConstants.eventStatuses.map((st) {
                            return DropdownMenuItem<String>(
                              value: st,
                              child: Text(
                                AppConstants.eventStatusLabel(st),
                                style: const TextStyle(fontSize: 13),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedStatus = val);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Description / Instructions
              const Text('Description & Instructions (ବିବରଣୀ)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Add guidelines for participants (e.g. bring meditation mats, vegetarian prasadam will be served)...',
                ),
              ),
              const SizedBox(height: 24),

              // Photos Section
              MultiPhotoPickerWidget(
                maxPhotos: AppConstants.maxEventPhotos,
                bucket: AppConstants.eventPhotosBucket,
                entityName: 'Event',
                primaryLabel: 'Banner Photo',
                existingPhotos: _existingPhotos,
                pendingPhotos: _pendingPhotos,
                onPendingPhotosChanged: (updated) {
                  setState(() => _pendingPhotos = updated);
                },
                onExistingPhotoDeleted: _handleDeleteExistingPhoto,
                onSetExistingPrimary: _handleSetExistingPrimary,
                onRetryUpload: _retryUploadPhoto,
              ),
              const SizedBox(height: 24),

              // Action Buttons
              if (_isSaving)
                const Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: AppColors.saffronPrimary),
                      SizedBox(height: 8),
                      Text('Saving event details...', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                    ],
                  ),
                )
              else
                Column(
                  children: [
                    AppButton(
                      label: isEditing ? 'Update Event (ଅପଡେଟ୍ କରନ୍ତୁ)' : 'Schedule Event (କାର୍ଯ୍ୟକ୍ରମ ପ୍ରକାଶ କରନ୍ତୁ)',
                      onPressed: () => _handleSave(currentUser: currentUser),
                      icon: isEditing ? Icons.save : Icons.event_available,
                    ),
                    const SizedBox(height: 10),
                    AppButton(
                      label: 'Cancel (ବାତିଲ)',
                      onPressed: _navigateBackOrToEvents,
                      isOutlined: true,
                    ),
                  ],
                ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
