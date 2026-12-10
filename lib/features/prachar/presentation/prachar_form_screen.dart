// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - SUBMIT / EDIT PRACHAR REPORT FORM
// ==============================================================================
//
// What this file does:
// Enables meditation masters, volunteers, and coordinators to submit field
// outreach activity logs (participant count, first-time meditators, books distributed).
//
// Features & Workflow:
// 1. "Save Draft": saves report privately so author can continue editing later.
// 2. "Submit for Approval": locks the report and sends it to the State Admin review queue.
// 3. District Coordinator scope: district is locked to coordinator's assigned district.
// 4. Photo upload preparation: displays 3 clear placeholders with notice that live uploads
//    will activate in Phase 5 after private storage verification.
//
// Who can edit this:
// Safe to customize field hints, labels, and notice texts marked with `[CUSTOMIZE HERE]`.
// ==============================================================================

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/app_user.dart';
import '../../../models/prachar_report_model.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/centers_service.dart';
import '../../../services/connectivity_service.dart';
import '../../../services/offline_cache_service.dart';
import '../../../services/prachar_service.dart';
import '../../../services/storage_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';

// ==============================================================================
// PHOTO SLOT STATE HELPER
// ==============================================================================
// What this class does:
// Represents one of the 3 photo proof slots on the Prachar Report form:
// - existingStoragePath: relative path stored in Supabase (e.g. `<author_id>/<report_id>/photo_1.webp`)
// - localBytes: compressed photo bytes picked locally by the user and awaiting upload
// - isCompressing: true while background image compression runs in compute isolate
// - isUploading: true while photo binary data is transferring to private Supabase storage
// - error: friendly error message if file exceeds 5 MB or uses an unsupported format
//
// Why it is needed:
// Keeps the UI responsive and enables instant visual feedback before and during upload.
class PracharPhotoSlot {
  final int index;
  final String label;
  final String? existingStoragePath;
  final Uint8List? localBytes;
  final String? localExtension;
  final bool isCompressing;
  final bool isUploading;
  final String? error;

  const PracharPhotoSlot({
    required this.index,
    required this.label,
    this.existingStoragePath,
    this.localBytes,
    this.localExtension,
    this.isCompressing = false,
    this.isUploading = false,
    this.error,
  });

  bool get hasPhoto => (existingStoragePath != null && existingStoragePath!.isNotEmpty) || localBytes != null;
  bool get isLoading => isCompressing || isUploading;

  PracharPhotoSlot copyWith({
    String? existingStoragePath,
    Uint8List? localBytes,
    String? localExtension,
    bool? isCompressing,
    bool? isUploading,
    String? error,
    bool clearExisting = false,
    bool clearLocal = false,
    bool clearError = false,
  }) {
    return PracharPhotoSlot(
      index: index,
      label: label,
      existingStoragePath: clearExisting ? null : (existingStoragePath ?? this.existingStoragePath),
      localBytes: clearLocal ? null : (localBytes ?? this.localBytes),
      localExtension: clearLocal ? null : (localExtension ?? this.localExtension),
      isCompressing: isCompressing ?? this.isCompressing,
      isUploading: isUploading ?? this.isUploading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class PracharFormScreen extends ConsumerStatefulWidget {
  final PracharReportModel? initialReport;

  const PracharFormScreen({super.key, this.initialReport});

  @override
  ConsumerState<PracharFormScreen> createState() => _PracharFormScreenState();
}

class _PracharFormScreenState extends ConsumerState<PracharFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late DateTime _selectedDate;
  late String _selectedDistrict;
  String? _selectedCenterId;
  late String _selectedActivityType;

  late TextEditingController _locationController;
  late TextEditingController _leadMasterController;
  late TextEditingController _attendeeController;
  late TextEditingController _firstTimerController;
  late TextEditingController _literatureController;
  late TextEditingController _summaryController;

  // Photo slots state for up to 3 field proof photos
  late List<PracharPhotoSlot> _photoSlots;
  final List<String> _deletedPhotoPaths = [];

  bool _isSaving = false;
  String? _errorMessage;

  bool get _isEditing => widget.initialReport != null;

  @override
  void initState() {
    super.initState();
    final r = widget.initialReport;

    _selectedDate = r?.activityDate ?? DateTime.now();
    _selectedDistrict = (r != null && AppConstants.odishaDistricts.contains(r.district))
        ? r.district
        : AppConstants.odishaDistricts.first;
    _selectedCenterId = r?.centerId;
    _selectedActivityType = (r != null && AppConstants.pracharActivityTypes.contains(r.activityType))
        ? r.activityType
        : AppConstants.pracharActivityTypes.first;

    _locationController = TextEditingController(text: r?.locationName ?? '');
    _leadMasterController = TextEditingController(text: r?.leadMasterName ?? '');
    _attendeeController = TextEditingController(text: r != null ? r.attendeeCount.toString() : '');
    _firstTimerController = TextEditingController(text: r != null ? r.firstTimeMeditatorCount.toString() : '');
    _literatureController = TextEditingController(text: r != null ? r.literatureDistributed.toString() : '0');
    _summaryController = TextEditingController(text: r?.summary ?? '');

    // Initialize 3 photo slots with labels and any existing photo paths
    final labels = [
      'Photo 1: Banner / Camp\n(ବ୍ୟାନର / ଶିବିର)',
      'Photo 2: Meditators\n(ଧ୍ୟାନରତ ସାଧକ)',
      'Photo 3: Literature\n(ପୁସ୍ତକ ବିତରଣ)',
    ];
    final initialPhotos = r?.photoUrls ?? const [];
    _photoSlots = List.generate(AppConstants.maxPracharPhotos, (i) {
      final path = i < initialPhotos.length ? initialPhotos[i] : null;
      return PracharPhotoSlot(
        index: i,
        label: labels[i],
        existingStoragePath: path,
      );
    });
  }

  @override
  void dispose() {
    _locationController.dispose();
    _leadMasterController.dispose();
    _attendeeController.dispose();
    _firstTimerController.dispose();
    _literatureController.dispose();
    _summaryController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  // ---------------------------------------------------------------------------
  // PHOTO PICKING, VALIDATION, AND BACKGROUND COMPRESSION
  // ---------------------------------------------------------------------------
  // What this does:
  // 1. Opens the camera or gallery only when the user explicitly taps an option.
  // 2. Checks file extension (JPG, PNG, WebP) and ensures file is <= 5 MB.
  // 3. Runs image compression in a background isolate to keep UI smooth.
  // 4. Previews the compressed image immediately in the selected slot.
  Future<void> _handlePickPhoto(int slotIndex, ImageSource source) async {
    final storageService = ref.read(storageServiceProvider);

    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source);
      if (picked == null) return; // User cancelled

      final rawBytes = await picked.readAsBytes();
      final validation = storageService.validateImageFile(
        fileName: picked.name,
        fileSizeBytes: rawBytes.lengthInBytes,
      );

      if (!validation.isValid) {
        setState(() {
          _photoSlots[slotIndex] = _photoSlots[slotIndex].copyWith(
            error: validation.errorMessage,
          );
        });
        return;
      }

      setState(() {
        _photoSlots[slotIndex] = _photoSlots[slotIndex].copyWith(
          isCompressing: true,
          clearError: true,
        );
      });

      // Compress off the main UI thread via compute() in StorageService
      final compressed = await storageService.compressImage(
        rawBytes: rawBytes,
        originalExtension: validation.fileExtension!,
      );

      if (!mounted) return;

      setState(() {
        _photoSlots[slotIndex] = _photoSlots[slotIndex].copyWith(
          localBytes: compressed.bytes,
          localExtension: compressed.extension,
          isCompressing: false,
          clearError: true,
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _photoSlots[slotIndex] = _photoSlots[slotIndex].copyWith(
          isCompressing: false,
          error: 'Failed to process photo: ${e.toString().replaceAll('Exception: ', '')}',
        );
      });
    }
  }

  // Removes a photo from the slot and schedules it for deletion from storage upon save
  void _handleRemovePhoto(int slotIndex) {
    final slot = _photoSlots[slotIndex];
    if (slot.existingStoragePath != null && slot.existingStoragePath!.isNotEmpty) {
      _deletedPhotoPaths.add(slot.existingStoragePath!);
    }
    setState(() {
      _photoSlots[slotIndex] = _photoSlots[slotIndex].copyWith(
        clearExisting: true,
        clearLocal: true,
        clearError: true,
      );
    });
  }

  // Opens a bottom sheet for user to choose Camera or Gallery
  void _showPhotoSourceSheet(BuildContext context, int slotIndex) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select Field Photo (ଫଟୋ ଚୟନ କରନ୍ତୁ)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 6),
              const Text(
                'Attach evidence photo (Max 5 MB • JPG, PNG, or WebP). Compressed automatically.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.saffronContainer,
                  child: Icon(Icons.camera_alt, color: AppColors.saffronDark),
                ),
                title: const Text('Take Photo with Camera (କ୍ୟାମେରା)'),
                subtitle: const Text('Capture live meditation session or banner'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _handlePickPhoto(slotIndex, ImageSource.camera);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.surfaceVariant,
                  child: Icon(Icons.photo_library, color: AppColors.saffronPrimary),
                ),
                title: const Text('Choose from Gallery (ଗ୍ୟାଲେରୀ)'),
                subtitle: const Text('Select photo from device storage'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _handlePickPhoto(slotIndex, ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SAVE / SUBMIT PRACHAR REPORT WITH PHOTO EVIDENCE
  // ---------------------------------------------------------------------------
  // Developer area — change carefully.
  // Workflow:
  // 1. Validates text fields and cross-field logic (first timers <= total attendees).
  // 2. Creates the report record first if new to guarantee a valid database report ID.
  // 3. Uploads newly picked photos to the private bucket: `<author_id>/<report_id>/photo_<slot>_<ts>.<ext>`
  // 4. Deletes any photos that were removed by the author.
  // 5. Updates the report's `photo_urls` array with the relative storage paths.
  Future<void> _handleSave({required bool submitForApproval, required AppUser? currentUser}) async {
    if (!_formKey.currentState!.validate()) return;

    final userRole = currentUser?.role ?? UserRole.volunteerMaster;
    final myDistrict = currentUser?.assignedDistrict;

    // Lock district for District Coordinator
    String effectiveDistrict = _selectedDistrict;
    if (userRole == UserRole.districtCoordinator && myDistrict != null) {
      effectiveDistrict = myDistrict;
    }

    final totalAttendees = int.tryParse(_attendeeController.text.trim()) ?? 0;
    final firstTimers = int.tryParse(_firstTimerController.text.trim()) ?? 0;
    final literature = int.tryParse(_literatureController.text.trim()) ?? 0;

    // Cross-field validation: first timers cannot exceed total attendees
    if (firstTimers > totalAttendees) {
      setState(() {
        _errorMessage = 'First-time meditators count cannot exceed total participants.';
      });
      return;
    }

    // Mandatory photo proof check when submitting for review (drafts allow 0 photos)
    final hasAnyPhoto = _photoSlots.any(
      (s) => s.localBytes != null || (s.existingStoragePath != null && s.existingStoragePath!.isNotEmpty),
    );
    if (submitForApproval && !hasAnyPhoto) {
      setState(() {
        _errorMessage =
            'At least 1 photo proof is required to submit a Prachar report. You can still save as a Draft without photos.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final hasNewLocalPhotos = _photoSlots.any((s) => s.localBytes != null);
    final initialStatus = (submitForApproval && hasNewLocalPhotos)
        ? AppConstants.reportDraft
        : (submitForApproval ? AppConstants.reportSubmitted : AppConstants.reportDraft);

    final reportBase = PracharReportModel(
      id: widget.initialReport?.id ?? '',
      authorId: widget.initialReport?.authorId ?? currentUser?.id ?? '',
      authorName: widget.initialReport?.authorName ?? currentUser?.fullName,
      district: effectiveDistrict,
      centerId: _selectedCenterId,
      activityType: _selectedActivityType,
      locationName: _locationController.text.trim(),
      activityDate: _selectedDate,
      leadMasterName: _leadMasterController.text.trim().isEmpty ? null : _leadMasterController.text.trim(),
      attendeeCount: totalAttendees,
      firstTimeMeditatorCount: firstTimers,
      literatureDistributed: literature,
      summary: _summaryController.text.trim().isEmpty ? null : _summaryController.text.trim(),
      photoUrls: widget.initialReport?.photoUrls ?? const [],
      status: initialStatus,
      adminComment: widget.initialReport?.adminComment,
      approvedAt: widget.initialReport?.approvedAt,
    );

    final isOffline = ref.read(networkStateProvider) == NetworkState.offline;
    if (isOffline && !_isEditing) {
      final localPhotos = _photoSlots
          .where((s) => s.localBytes != null)
          .map((s) => (bytes: s.localBytes!, extension: s.localExtension ?? 'jpg'))
          .toList();
      await ref.read(offlinePracharQueueProvider.notifier).enqueueReport(
            report: reportBase,
            targetStatus: submitForApproval ? AppConstants.reportSubmitted : AppConstants.reportDraft,
            localPhotos: localPhotos,
          );
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Working offline: report saved to local queue and will sync when online.'),
          backgroundColor: AppColors.saffronDark,
        ),
      );
      context.go(RoutePaths.prachar);
      return;
    }

    try {
      final pracharService = ref.read(pracharServiceProvider);
      final storageService = ref.read(storageServiceProvider);

      // Step 1: Ensure we have a saved report with a valid database ID
      PracharReportModel savedReport;
      if (_isEditing) {
        savedReport = await pracharService.updateReport(reportBase);
      } else {
        savedReport = await pracharService.createReport(reportBase);
      }

      // Step 2: Upload any newly selected photos using the valid report ID
      final updatedPhotoUrls = <String>[];
      for (int i = 0; i < _photoSlots.length; i++) {
        final slot = _photoSlots[i];
        if (slot.localBytes != null) {
          setState(() {
            _photoSlots[i] = _photoSlots[i].copyWith(isUploading: true);
          });

          final storagePath = await storageService.uploadPracharPhoto(
            reportId: savedReport.id,
            slotIndex: i + 1,
            imageBytes: slot.localBytes!,
            extension: slot.localExtension ?? 'jpg',
          );

          updatedPhotoUrls.add(storagePath);

          if (mounted) {
            setState(() {
              _photoSlots[i] = _photoSlots[i].copyWith(
                isUploading: false,
                existingStoragePath: storagePath,
                clearLocal: true,
              );
            });
          }
        } else if (slot.existingStoragePath != null && slot.existingStoragePath!.isNotEmpty) {
          updatedPhotoUrls.add(slot.existingStoragePath!);
        }
      }

      // Step 3: Delete removed photos from private storage
      for (final path in _deletedPhotoPaths) {
        await storageService.deletePracharPhoto(path);
      }
      _deletedPhotoPaths.clear();

      // Step 4: Update report with final photo storage paths and/or target submitted status
      final finalStatus = submitForApproval ? AppConstants.reportSubmitted : AppConstants.reportDraft;
      if (updatedPhotoUrls.toString() != savedReport.photoUrls.toString() ||
          savedReport.status != finalStatus) {
        savedReport = await pracharService.updateReport(
          savedReport.copyWith(photoUrls: updatedPhotoUrls, status: finalStatus),
        );
      }

      // Invalidate prachar report lists for fresh data
      ref.invalidate(pracharListProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(submitForApproval
              ? 'Prachar report submitted for District Lead / State Admin review!'
              : 'Report saved as draft.'),
          backgroundColor: AppColors.saffronPrimary,
        ),
      );

      context.go(RoutePaths.prachar);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '').replaceAll('DatabaseFailure: ', '');
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    if (userProfileAsync.isLoading) {
      return const AppScaffold(
        title: 'Prachar Report',
        child: Center(child: CircularProgressIndicator(color: AppColors.saffronPrimary)),
      );
    }
    final currentUser = userProfileAsync.valueOrNull;
    final userRole = currentUser?.role ?? UserRole.volunteerMaster;
    final myDistrict = currentUser?.assignedDistrict;
    final isDemo = ref.watch(isDemoModeProvider);

    // Editing restrictions:
    // If report is already submitted or approved, authors cannot edit it
    if (_isEditing && widget.initialReport != null) {
      final isAuthor = widget.initialReport!.authorId == (currentUser?.id ?? '');
      if (isAuthor && widget.initialReport!.isSubmitted) {
        return AppScaffold(
          title: 'Report Submitted',
          child: Center(
            child: Padding(
              padding: AppDimensions.screenPadding,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.hourglass_top, size: 56, color: AppColors.saffronPrimary),
                  const SizedBox(height: 16),
                  const Text('Report Awaiting Admin Review', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text(
                    'This report has been submitted and is currently locked while awaiting State Admin approval. '
                    'If corrections are requested, you will be able to edit and resubmit it.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  AppButton(label: 'Back to Reports', onPressed: () => context.go(RoutePaths.prachar)),
                ],
              ),
            ),
          ),
        );
      }

      if (isAuthor && widget.initialReport!.isApproved && !widget.initialReport!.isWithin24hEditWindow) {
        return AppScaffold(
          title: 'Report Approved',
          child: Center(
            child: Padding(
              padding: AppDimensions.screenPadding,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_outline, size: 56, color: AppColors.meditationGreen),
                  const SizedBox(height: 16),
                  const Text('Report Finalized & Approved', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text(
                    'Approved prachar reports cannot be modified. They are preserved for state meditation statistics.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  AppButton(label: 'Back to Reports', onPressed: () => context.go(RoutePaths.prachar)),
                ],
              ),
            ),
          ),
        );
      }
    }

    // Lock district for District Coordinator
    final isDistrictLocked = userRole == UserRole.districtCoordinator && myDistrict != null;
    if (isDistrictLocked && _selectedDistrict != myDistrict) {
      _selectedDistrict = myDistrict;
    }

    // Fetch centers in selected district for optional Kendra link
    final centersFilter = CentersFilter(district: _selectedDistrict);
    final centersAsync = ref.watch(centersListProvider(centersFilter));

    return AppScaffold(
      // [CUSTOMIZE HERE] Screen Title
      title: _isEditing ? 'Edit Prachar Report' : 'Submit Prachar Report (ପ୍ରଚାର)',
      child: Form(
        key: _formKey,
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            // Demo notice banner when in demo mode
            if (isDemo)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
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
                        'Demo data — not saved. Report submission and approval queue are previewed locally.',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.onSaffronContainer),
                      ),
                    ),
                  ],
                ),
              ),

            // Admin Comment Callout (if report was returned for correction)
            if (_isEditing && widget.initialReport?.needsCorrection == true && widget.initialReport?.adminComment != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.alertError),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.feedback_outlined, color: AppColors.alertError, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Correction Requested by State Admin:',
                          style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.onErrorContainer, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.initialReport!.adminComment!,
                      style: const TextStyle(fontSize: 13, color: AppColors.onErrorContainer),
                    ),
                  ],
                ),
              ),

            // Error display banner
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.alertError.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.alertError),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.alertError, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(_errorMessage!, style: const TextStyle(color: AppColors.alertError, fontSize: 13)),
                    ),
                  ],
                ),
              ),

            // Section 1: When & Where
            const Text(
              '1. Activity Date & Location (ତାରିଖ ଏବଂ ସ୍ଥାନ)',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
            ),
            const SizedBox(height: 12),

            // Date Picker Field
            InkWell(
              onTap: () => _pickDate(context),
              borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Activity Date *',
                  prefixIcon: Icon(Icons.calendar_today_outlined),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      DateFormat('dd MMMM yyyy').format(_selectedDate),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const Icon(Icons.edit_calendar, size: 20, color: AppColors.saffronPrimary),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // District Selector
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _selectedDistrict,
              decoration: InputDecoration(
                labelText: 'District *',
                prefixIcon: const Icon(Icons.location_city_outlined),
                helperText: isDistrictLocked ? 'Locked to your assigned district' : null,
              ),
              items: AppConstants.odishaDistricts.map((d) {
                return DropdownMenuItem<String>(
                  value: d,
                  child: Text(d, style: const TextStyle(fontSize: 14)),
                );
              }).toList(),
              onChanged: isDistrictLocked
                  ? null
                  : (v) {
                      if (v != null) {
                        setState(() {
                          _selectedDistrict = v;
                          _selectedCenterId = null; // Reset center on district change
                        });
                      }
                    },
            ),
            const SizedBox(height: 14),

            // Optional Dhyana Kendra Link
            centersAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => const SizedBox.shrink(),
              data: (centers) {
                final districtCenters = centers.where((c) => c.district == _selectedDistrict).toList();
                return DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: _selectedCenterId,
                  decoration: const InputDecoration(
                    labelText: 'Linked Dhyana Kendra (Optional)',
                    prefixIcon: Icon(Icons.temple_buddhist_outlined),
                    helperText: 'Select if prachar was affiliated with a specific Kendra',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('None / Independent Outreach', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                    ),
                    ...districtCenters.map((c) {
                      return DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text(c.name, style: const TextStyle(fontSize: 13)),
                      );
                    }),
                  ],
                  onChanged: (v) {
                    setState(() => _selectedCenterId = v);
                  },
                );
              },
            ),
            const SizedBox(height: 14),

            // Activity Type Dropdown
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _selectedActivityType,
              decoration: const InputDecoration(
                labelText: 'Activity Type *',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: AppConstants.pracharActivityTypes.map((t) {
                return DropdownMenuItem<String>(
                  value: t,
                  child: Text(t, style: const TextStyle(fontSize: 13)),
                );
              }).toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedActivityType = v);
              },
            ),
            const SizedBox(height: 14),

            // Village / School / Location Name
            TextFormField(
              controller: _locationController,
              decoration: const InputDecoration(
                labelText: 'Village / School / Venue Name *',
                hintText: 'e.g. Athagarh Panchayat Hall, Govt High School',
                prefixIcon: Icon(Icons.place_outlined),
              ),
              validator: (v) {
                if (v == null || v.trim().length < 3) {
                  return 'Please enter location name (at least 3 characters)';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),

            // Lead Master Name
            TextFormField(
              controller: _leadMasterController,
              decoration: const InputDecoration(
                labelText: 'Lead Master / Facilitator',
                hintText: 'e.g. Master Akash Mohanty',
                prefixIcon: Icon(Icons.person_pin_outlined),
              ),
            ),
            const SizedBox(height: 24),

            // Section 2: Participant Numbers
            const Text(
              '2. Attendance & Distribution (ଅଂଶଗ୍ରହଣ ଏବଂ ସାହିତ୍ୟ)',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _attendeeController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Total Meditators *',
                      hintText: 'e.g. 50',
                      prefixIcon: Icon(Icons.groups_outlined),
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      if (n == null || n < 0) return 'Enter valid count';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _firstTimerController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'First-Timers *',
                      hintText: 'e.g. 35',
                      prefixIcon: Icon(Icons.person_add_outlined),
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      if (n == null || n < 0) return 'Enter valid count';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _literatureController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Literature / Books Distributed',
                hintText: 'e.g. 40 leaflets/books',
                prefixIcon: Icon(Icons.menu_book_outlined),
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _summaryController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Summary / Experiences / Feedback',
                hintText: 'Brief notes on how meditation was received, key questions asked, or follow-up plans...',
                prefixIcon: Icon(Icons.description_outlined),
              ),
            ),
            const SizedBox(height: 24),

            // Section 3: Photo Upload Preparation
            // Section 3: Secure Field Proof Photos (Up to 3 Photos)
            const Row(
              children: [
                Icon(Icons.photo_library_outlined, size: 20, color: AppColors.saffronPrimary),
                SizedBox(width: 8),
                Text(
                  '3. Field Proof Photos (ଫଟୋ ଚିତ୍ର)',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Attach up to 3 field photos (Banner/Camp, Meditators, Literature distribution). '
              'Images are automatically compressed to save mobile data.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.3),
            ),
            const SizedBox(height: 10),

            // [PRIVACY & SECURITY NOTICE]
            // What this notice does:
            // Reassures volunteers that photos are stored in private Supabase storage
            // and never exposed publicly on the internet.
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.meditationGreen.withValues(alpha: 0.3)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline, size: 18, color: AppColors.meditationGreen),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Privacy Notice: Photos are stored in a private, encrypted storage bucket and visible only to authorized PSSM Odisha coordinators and state administrators for activity verification. '
                      '(ଫଟୋଗୁଡ଼ିକ କେବଳ ଅନୁମୋଦିତ ଅଧିକାରୀଙ୍କ ଦ୍ୱାରା ଯାଞ୍ଚ ପାଇଁ ସୁରକ୍ଷିତ ଭାବେ ରଖାଯାଏ)',
                      style: TextStyle(fontSize: 11, color: AppColors.textPrimary, height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Interactive 3-slot photo proof row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < _photoSlots.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _buildPhotoSlotCard(context, _photoSlots[i]),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 32),

            // Section 4: Action Buttons (Save Draft & Submit for Review)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSaving ? null : () => _handleSave(submitForApproval: false, currentUser: currentUser),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      side: const BorderSide(color: AppColors.saffronPrimary),
                    ),
                    child: const Text('Save Draft (ଖସଡ଼ା)'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton(
                    label: 'Submit for Review',
                    isLoading: _isSaving,
                    onPressed: _isSaving ? null : () => _handleSave(submitForApproval: true, currentUser: currentUser),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            OutlinedButton(
              onPressed: _isSaving ? null : () => context.go(RoutePaths.prachar),
              child: const Text('Cancel'),
            ),
            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }

  // ============================================================================
  // SINGLE PHOTO SLOT CARD WIDGET
  // ============================================================================
  // What this widget does:
  // Renders a card for Photo Slot 1, 2, or 3 with:
  // - Loading spinner while image is compressing or uploading
  // - Local image preview when user picks a fresh photo
  // - Signed private URL preview for existing report photos
  // - Change and Remove action buttons
  // - Clear error alert if size > 5 MB or wrong format
  Widget _buildPhotoSlotCard(BuildContext context, PracharPhotoSlot slot) {
    // 1. Loading State (Compressing or Uploading)
    if (slot.isLoading) {
      return Container(
        height: 130,
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.5)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.saffronPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              slot.isCompressing ? 'Compressing...' : 'Uploading...',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
            ),
          ],
        ),
      );
    }

    // 2. Error State (e.g. file > 5 MB, invalid format)
    if (slot.error != null) {
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.alertError.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.alertError),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 24, color: AppColors.alertError),
            const SizedBox(height: 4),
            Text(
              slot.error!,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: AppColors.alertError),
            ),
            const SizedBox(height: 6),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                minimumSize: const Size(40, 24),
              ),
              onPressed: () => _showPhotoSourceSheet(context, slot.index),
              child: const Text('Retry', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    }

    // 3. Has Photo (Local bytes preview or existing storage path)
    if (slot.hasPhoto) {
      return Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.outlineVariant),
        ),
        child: Column(
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                  child: slot.localBytes != null
                      ? Image.memory(
                          slot.localBytes!,
                          height: 85,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        )
                      : Consumer(
                          builder: (ctx, ref, _) {
                            final signedUrlAsync = ref.watch(signedPhotoUrlProvider(slot.existingStoragePath!));
                            return signedUrlAsync.when(
                              loading: () => Container(
                                height: 85,
                                color: AppColors.surfaceVariant,
                                child: const Center(
                                  child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                ),
                              ),
                              error: (_, __) => Container(
                                height: 85,
                                color: AppColors.surfaceVariant,
                                child: const Icon(Icons.broken_image, size: 24, color: AppColors.textTertiary),
                              ),
                              data: (url) {
                                if (url == null) {
                                  return Container(
                                    height: 85,
                                    color: AppColors.surfaceVariant,
                                    child: const Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.photo, size: 24, color: AppColors.saffronPrimary),
                                        SizedBox(height: 2),
                                        Text('Demo Photo', style: TextStyle(fontSize: 9, color: AppColors.textSecondary)),
                                      ],
                                    ),
                                  );
                                }
                                return Image.network(
                                  url,
                                  height: 85,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                );
                              },
                            );
                          },
                        ),
                ),
                Positioned(
                  top: 2,
                  right: 2,
                  child: GestureDetector(
                    onTap: () => _handleRemovePhoto(slot.index),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close, size: 14, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: () => _showPhotoSourceSheet(context, slot.index),
                    child: const Text(
                      'Change',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // 4. Empty State (Tap to Pick)
    return InkWell(
      onTap: () => _showPhotoSourceSheet(context, slot.index),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 120,
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.outlineVariant, style: BorderStyle.solid),
        ),
        child: Padding(
          padding: const EdgeInsets.all(6.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add_a_photo_outlined, size: 24, color: AppColors.saffronPrimary),
              const SizedBox(height: 4),
              Text(
                slot.label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 4),
              const Text(
                '+ Add Photo',
                style: TextStyle(fontSize: 9, color: AppColors.textTertiary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
