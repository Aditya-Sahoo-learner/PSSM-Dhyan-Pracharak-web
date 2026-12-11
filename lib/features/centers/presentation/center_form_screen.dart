// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - ADD / EDIT DHYANA KENDRA FORM
// ==============================================================================
//
// What this file does:
// Provides a mobile-optimized form to register a new Dhyana Kendra or update
// an existing Kendra's details (code, timings, seating capacity, address, status,
// contacts, opening/closing hours, regular meditation days, GPS, photos).
//
// Role-based editing rules:
// - State Admin: Can create/edit centers in any of the 30 Odisha districts.
// - District Coordinator: Can create/edit centers only within their assigned district.
// - Center In-Charge: Can edit only their assigned center; cannot change district,
//   status, code, or in-charge. Cannot create new centers.
// - Volunteer: Cannot access this form.
// ==============================================================================

import 'package:flutter/material.dart';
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
import '../../../services/storage_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/multi_photo_picker_widget.dart';

class CenterFormScreen extends ConsumerStatefulWidget {
  /// The center to edit (null when creating a new center)
  final CenterModel? initialCenter;

  const CenterFormScreen({super.key, this.initialCenter});

  @override
  ConsumerState<CenterFormScreen> createState() => _CenterFormScreenState();
}

class _CenterFormScreenState extends ConsumerState<CenterFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _codeController;
  late TextEditingController _blockController;
  late TextEditingController _villageController;
  late TextEditingController _addressController;
  late TextEditingController _pinCodeController;
  late TextEditingController _contactPersonController;
  late TextEditingController _contactNumberController;
  late TextEditingController _emailController;
  late TextEditingController _mapUrlController;
  late TextEditingController _latController;
  late TextEditingController _lngController;
  late TextEditingController _capacityController;
  late TextEditingController _timingsController;
  late TextEditingController _openingTimeController;
  late TextEditingController _closingTimeController;
  late TextEditingController _descriptionController;
  late TextEditingController _notesController;

  late String _selectedDistrict;
  late String _selectedCenterType;
  late String _selectedStatus;
  List<String> _selectedMeditationDays = [];

  bool _isSaving = false;
  String? _errorMessage;

  List<PendingPhotoItem> _pendingPhotos = [];
  List<ExistingPhotoItem> _existingPhotos = [];
  String? _savedCenterId;

  bool get _isEditing => widget.initialCenter != null;

  static const List<String> _weekDays = [
    'Daily',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void initState() {
    super.initState();
    final center = widget.initialCenter;

    _nameController = TextEditingController(text: center?.name ?? '');
    _codeController = TextEditingController(text: center?.code ?? '');
    _blockController = TextEditingController(text: center?.block ?? '');
    _villageController = TextEditingController(text: center?.villageOrCity ?? '');
    _addressController = TextEditingController(text: center?.address ?? '');
    _pinCodeController = TextEditingController(text: center?.pinCode ?? '');
    _contactPersonController = TextEditingController(text: center?.contactPerson ?? '');
    _contactNumberController = TextEditingController(text: center?.contactNumber ?? '');
    _emailController = TextEditingController(text: center?.email ?? '');
    _mapUrlController = TextEditingController(text: center?.mapUrl ?? '');
    _latController = TextEditingController(text: center?.latitude != null ? center!.latitude.toString() : '');
    _lngController = TextEditingController(text: center?.longitude != null ? center!.longitude.toString() : '');
    _capacityController = TextEditingController(text: center != null ? center.seatingCapacity.toString() : '50');
    _timingsController = TextEditingController(text: center?.meditationTimings ?? '6:00 AM & 6:00 PM');
    _openingTimeController = TextEditingController(text: center?.openingTime ?? '06:00 AM');
    _closingTimeController = TextEditingController(text: center?.closingTime ?? '08:00 PM');
    _descriptionController = TextEditingController(text: center?.description ?? '');
    _notesController = TextEditingController(text: center?.notes ?? '');

    _selectedDistrict = center?.district ?? AppConstants.odishaDistricts.first;
    _selectedCenterType = center?.centerType ?? AppConstants.centerTypes.first;
    _selectedStatus = center?.status ?? AppConstants.statusActive;

    if (center?.regularMeditationDays?.isNotEmpty == true) {
      _selectedMeditationDays = center!.regularMeditationDays!.split(',').map((s) => s.trim()).toList();
    } else {
      _selectedMeditationDays = ['Daily'];
    }

    if (center != null) {
      _savedCenterId = center.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadExistingPhotos(center.id);
      });
    }
  }

  void _autoGenerateCode() {
    final cleanDist = _selectedDistrict.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '');
    final prefix = cleanDist.length >= 3 ? cleanDist.substring(0, 3) : 'KHO';
    final randomSuffix = (100 + (DateTime.now().millisecondsSinceEpoch % 900)).toString();
    _codeController.text = '$prefix-$randomSuffix';
  }

  Future<void> _loadExistingPhotos(String centerId) async {
    try {
      final photos = await ref.read(centersServiceProvider).fetchCenterPhotos(centerId);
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
    final centerId = _savedCenterId ?? widget.initialCenter?.id;
    if (centerId == null) return;
    try {
      await ref.read(centersServiceProvider).deleteCenterPhoto(
            photoId: photo.id,
            centerId: centerId,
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
    final centerId = _savedCenterId ?? widget.initialCenter?.id;
    if (centerId == null) return;
    try {
      await ref.read(centersServiceProvider).setCenterPrimaryPhoto(
            photoId: photoId,
            centerId: centerId,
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
          SnackBar(content: Text('Failed to set primary photo: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _blockController.dispose();
    _villageController.dispose();
    _addressController.dispose();
    _pinCodeController.dispose();
    _contactPersonController.dispose();
    _contactNumberController.dispose();
    _emailController.dispose();
    _mapUrlController.dispose();
    _latController.dispose();
    _lngController.dispose();
    _capacityController.dispose();
    _timingsController.dispose();
    _openingTimeController.dispose();
    _closingTimeController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _handleSave(dynamic currentUser) async {
    if (!_formKey.currentState!.validate()) return;

    final userRole = currentUser?.role as UserRole? ?? UserRole.volunteerMaster;
    final myDistrict = currentUser?.assignedDistrict as String?;

    // District Coordinator scope enforcement:
    String effectiveDistrict = _selectedDistrict;
    if (userRole == UserRole.districtCoordinator && myDistrict != null) {
      effectiveDistrict = myDistrict;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final capacity = int.tryParse(_capacityController.text.trim()) ?? 50;
    final lat = double.tryParse(_latController.text.trim());
    final lng = double.tryParse(_lngController.text.trim());

    final codeVal = _codeController.text.trim().isEmpty ? null : _codeController.text.trim().toUpperCase();
    final daysStr = _selectedMeditationDays.isNotEmpty ? _selectedMeditationDays.join(', ') : null;

    final centerToSave = CenterModel(
      id: widget.initialCenter?.id ?? '',
      code: codeVal,
      name: _nameController.text.trim(),
      district: effectiveDistrict,
      districtId: widget.initialCenter?.districtId,
      block: _blockController.text.trim().isEmpty ? null : _blockController.text.trim(),
      villageOrCity: _villageController.text.trim().isEmpty ? null : _villageController.text.trim(),
      address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
      pinCode: _pinCodeController.text.trim().isEmpty ? null : _pinCodeController.text.trim(),
      contactPerson: _contactPersonController.text.trim().isEmpty ? null : _contactPersonController.text.trim(),
      contactNumber: _contactNumberController.text.trim().isEmpty ? null : _contactNumberController.text.trim(),
      email: _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
      openingTime: _openingTimeController.text.trim().isEmpty ? null : _openingTimeController.text.trim(),
      closingTime: _closingTimeController.text.trim().isEmpty ? null : _closingTimeController.text.trim(),
      regularMeditationDays: daysStr,
      latitude: lat,
      longitude: lng,
      description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
      mapUrl: _mapUrlController.text.trim().isEmpty ? null : _mapUrlController.text.trim(),
      centerType: _selectedCenterType,
      seatingCapacity: capacity,
      meditationTimings: _timingsController.text.trim().isEmpty ? '6:00 AM & 6:00 PM' : _timingsController.text.trim(),
      status: _selectedStatus,
      notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      inchargeId: widget.initialCenter?.inchargeId,
      inchargeName: widget.initialCenter?.inchargeName,
    );

    try {
      final centersService = ref.read(centersServiceProvider);
      final CenterModel savedCenter;

      if (_isEditing) {
        savedCenter = await centersService.updateCenter(centerToSave);
      } else {
        savedCenter = await centersService.createCenter(centerToSave);
      }

      _savedCenterId = savedCenter.id;

      // Refresh centers list across all active filter variants
      ref.invalidate(centersListProvider);
      ref.invalidate(centerPhotosProvider(savedCenter.id));

      if (_pendingPhotos.isNotEmpty) {
        await _uploadPendingPhotos(savedCenter.id);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isEditing ? 'Center details updated successfully.' : 'New Dhyana Kendra registered!'),
            backgroundColor: AppColors.saffronPrimary,
          ),
        );
        context.go(RoutePaths.centers);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception: ', '').replaceAll('DatabaseFailure: ', '');
        _isSaving = false;
      });
    }
  }

  Future<void> _uploadPendingPhotos(String centerId) async {
    final storageService = ref.read(storageServiceProvider);
    final centersService = ref.read(centersServiceProvider);

    bool hasAnyFailure = false;
    String? firstError;

    for (var i = 0; i < _pendingPhotos.length; i++) {
      final item = _pendingPhotos[i];
      if (item.uploadState == PhotoUploadState.success) continue;

      setState(() {
        item.uploadState = PhotoUploadState.uploading;
        item.error = null;
      });

      try {
        final storagePath = await storageService.uploadCenterPhoto(
          centerId: centerId,
          imageBytes: item.bytes,
          extension: item.extension,
        );

        await centersService.addCenterPhoto(
          centerId: centerId,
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
        final msg = e.toString().replaceAll('Exception: ', '').replaceAll('DatabaseFailure: ', '');
        firstError ??= msg;
        setState(() {
          item.uploadState = PhotoUploadState.failed;
          item.error = msg;
        });
      }
    }

    ref.invalidate(centersListProvider);
    ref.invalidate(centerPhotosProvider(centerId));

    if (!mounted) return;
    setState(() {
      _isSaving = false;
      if (hasAnyFailure && firstError != null) {
        _errorMessage = 'Photo upload failed: $firstError';
      }
    });

    if (hasAnyFailure) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            firstError != null
                ? 'Kendra saved, but photo upload failed: $firstError'
                : 'Kendra saved, but some photos failed to upload. Tap "Retry" on failed photos.',
          ),
          backgroundColor: AppColors.alertWarning,
          duration: const Duration(seconds: 6),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isEditing ? 'Center and photos updated successfully!' : 'New Kendra registered with photos!'),
          backgroundColor: AppColors.saffronPrimary,
        ),
      );
      context.go(RoutePaths.centers);
    }
  }

  Future<void> _retryUploadPhoto(PendingPhotoItem item) async {
    final centerId = _savedCenterId ?? widget.initialCenter?.id;
    if (centerId == null) return;

    final storageService = ref.read(storageServiceProvider);
    final centersService = ref.read(centersServiceProvider);

    setState(() {
      item.uploadState = PhotoUploadState.uploading;
      item.error = null;
    });

    try {
      final storagePath = await storageService.uploadCenterPhoto(
        centerId: centerId,
        imageBytes: item.bytes,
        extension: item.extension,
      );

      await centersService.addCenterPhoto(
        centerId: centerId,
        storagePath: storagePath,
        isPrimary: item.isPrimary,
      );

      setState(() {
        item.uploadState = PhotoUploadState.success;
        item.uploadedStoragePath = storagePath;
      });

      ref.invalidate(centerPhotosProvider(centerId));
      ref.invalidate(centersListProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo uploaded successfully!')),
        );
      }
    } catch (e) {
      final msg = e.toString().replaceAll('Exception: ', '').replaceAll('DatabaseFailure: ', '');
      setState(() {
        item.uploadState = PhotoUploadState.failed;
        item.error = msg;
        _errorMessage = 'Photo upload failed: $msg';
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Photo retry failed: $msg'),
            backgroundColor: AppColors.alertError,
            duration: const Duration(seconds: 6),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final userRole = currentUser?.role ?? UserRole.volunteerMaster;
    final isDemo = ref.watch(isDemoModeProvider);
    final myDistrict = currentUser?.assignedDistrict;

    // Volunteers cannot access this form
    if (userRole == UserRole.volunteerMaster) {
      return AppScaffold(
        title: 'Access Restricted',
        child: Center(
          child: Padding(
            padding: AppDimensions.screenPadding,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline, size: 64, color: AppColors.alertWarning),
                const SizedBox(height: 16),
                const Text(
                  'Volunteers Cannot Edit Centers',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Only District Coordinators and State Admins can register or modify Dhyana Kendras.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 24),
                AppButton(
                  label: 'Back to Centers',
                  onPressed: () => context.go(RoutePaths.centers),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Pending District Coordinator cannot access this form before State Admin approval
    if (userRole == UserRole.districtCoordinator && (currentUser?.isPendingApproval == true || currentUser?.isApproved == false)) {
      return AppScaffold(
        title: 'Access Restricted',
        child: Center(
          child: Padding(
            padding: AppDimensions.screenPadding,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.hourglass_top_rounded, size: 64, color: AppColors.alertWarning),
                const SizedBox(height: 16),
                const Text(
                  'District Coordinator Application Pending',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your District Coordinator application is currently awaiting State Admin approval. Kendra registration privileges will unlock once your application is approved.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 24),
                AppButton(
                  label: 'Back to Centers',
                  onPressed: () => context.go(RoutePaths.centers),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Center In-Charge can only edit their assigned center; cannot create new center.
    if (!_isEditing && userRole == UserRole.centerInCharge) {
      return AppScaffold(
        title: 'Access Restricted',
        child: Center(
          child: Padding(
            padding: AppDimensions.screenPadding,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline, size: 64, color: AppColors.alertWarning),
                const SizedBox(height: 16),
                const Text(
                  'Center In-Charges Cannot Add New Kendras',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Center In-Charges can update their own assigned center, but new Kendra registrations require your District Coordinator or State Admin.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 24),
                AppButton(
                  label: 'Back to Centers',
                  onPressed: () => context.go(RoutePaths.centers),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Role-based field restrictions:
    // Centre In-charge cannot change district, status, or center code
    final isCenterInchargeEditing = _isEditing && userRole == UserRole.centerInCharge;
    final isDistrictLocked = (userRole == UserRole.districtCoordinator && myDistrict != null) || isCenterInchargeEditing;

    if (userRole == UserRole.districtCoordinator && myDistrict != null && _selectedDistrict != myDistrict) {
      _selectedDistrict = myDistrict;
    }

    return AppScaffold(
      title: _isEditing ? 'Edit Kendra (କେନ୍ଦ୍ର ସଂଶୋଧନ)' : 'Add New Kendra (ନୂତନ କେନ୍ଦ୍ର)',
      child: Form(
        key: _formKey,
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            // Demo notice banner when running in demo mode
            if (isDemo)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.saffronContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.4)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, size: 20, color: AppColors.onSaffronContainer),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Demo Mode: Changes will be stored in-memory for preview (not saved to Supabase).',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.onSaffronContainer),
                      ),
                    ),
                  ],
                ),
              ),

            // Incharge lock notice
            if (isCenterInchargeEditing)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.lock, size: 18, color: Colors.blue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'As Centre In-charge, you may edit address, timings, seating capacity, contact details, and photos. District, status, and center code are managed by your District Lead.',
                        style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                      ),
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

            // Section 1: Basic Information
            const Text(
              '1. Basic Information (ମୂଳ ବିବରଣୀ)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
            ),
            const SizedBox(height: 12),

            // Kendra Name Field
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Kendra Name *',
                hintText: 'e.g. Maha Pyramid Dhyana Kendra',
                prefixIcon: Icon(Icons.temple_buddhist_outlined),
              ),
              validator: (v) {
                if (v == null || v.trim().length < 3) {
                  return 'Please enter a Kendra name (at least 3 characters)';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),

            // Center Unique Code Field
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _codeController,
                    enabled: !isCenterInchargeEditing,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'Center Code (e.g. KHO-001) *',
                      hintText: 'Unique identifier',
                      prefixIcon: const Icon(Icons.tag),
                      suffixIcon: isCenterInchargeEditing ? const Icon(Icons.lock, size: 16) : null,
                    ),
                    validator: (v) {
                      if (v != null && v.trim().isNotEmpty && v.trim().length < 3) {
                        return 'Code should be at least 3 characters';
                      }
                      return null;
                    },
                  ),
                ),
                if (!isCenterInchargeEditing) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: const Text('Auto'),
                    onPressed: _autoGenerateCode,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),

            // District Selector
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _selectedDistrict,
              decoration: InputDecoration(
                labelText: 'Odisha District *',
                prefixIcon: const Icon(Icons.location_city_outlined),
                helperText: isDistrictLocked
                    ? (isCenterInchargeEditing ? 'Locked to assigned center district' : 'Locked to your assigned district')
                    : 'Select from 30 Odisha districts',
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
                        setState(() => _selectedDistrict = v);
                        if (!_isEditing && _codeController.text.isEmpty) {
                          _autoGenerateCode();
                        }
                      }
                    },
            ),
            const SizedBox(height: 14),

            // Center Type
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _selectedCenterType,
              decoration: const InputDecoration(
                labelText: 'Center Type *',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: AppConstants.centerTypes.map((t) {
                return DropdownMenuItem<String>(
                  value: t,
                  child: Text(t, style: const TextStyle(fontSize: 14)),
                );
              }).toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedCenterType = v);
              },
            ),
            const SizedBox(height: 24),

            // Section 2: Location & Address
            const Text(
              '2. Location & Address (ସ୍ଥାନ ଏବଂ ଠିକଣା)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _villageController,
                    decoration: const InputDecoration(
                      labelText: 'Town / Village',
                      hintText: 'e.g. Patia',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _blockController,
                    decoration: const InputDecoration(
                      labelText: 'Block / Tehsil',
                      hintText: 'e.g. Sadar',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _addressController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Full Street Address',
                hintText: 'Plot number, landmark, road name...',
                prefixIcon: Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _pinCodeController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'PIN Code',
                      hintText: 'e.g. 751024',
                      prefixIcon: Icon(Icons.pin_drop_outlined),
                    ),
                    validator: (v) {
                      if (v != null && v.trim().isNotEmpty) {
                        final clean = v.trim().replaceAll(RegExp(r'\D'), '');
                        if (clean.length != 6) return 'PIN must be 6 digits';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _mapUrlController,
                    decoration: const InputDecoration(
                      labelText: 'Google Maps Link',
                      hintText: 'https://maps.google.com/?q=...',
                      prefixIcon: Icon(Icons.map_outlined),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _latController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: 'Latitude',
                      hintText: 'e.g. 20.2961',
                      prefixIcon: Icon(Icons.my_location),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _lngController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: const InputDecoration(
                      labelText: 'Longitude',
                      hintText: 'e.g. 85.8245',
                      prefixIcon: Icon(Icons.location_searching),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Section 3: Contact Details
            const Text(
              '3. Contact Person & Helpline (ଯୋଗାଯୋଗ)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _contactPersonController,
                    decoration: const InputDecoration(
                      labelText: 'Contact Person',
                      hintText: 'e.g. Master Ramesh',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _contactNumberController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Contact Phone',
                      hintText: '10-digit mobile',
                      prefixIcon: Icon(Icons.phone),
                    ),
                    validator: (v) {
                      if (v != null && v.trim().isNotEmpty) {
                        final clean = v.trim().replaceAll(RegExp(r'\D'), '');
                        if (clean.length < 10) return 'Enter 10-digit phone';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Official Center Email',
                hintText: 'e.g. patia.kendra@pssmo.org',
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: (v) {
                if (v != null && v.trim().isNotEmpty) {
                  if (!v.contains('@') || !v.contains('.')) return 'Enter a valid email';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),

            // Section 4: Operations, Hours & Timings
            const Text(
              '4. Operations, Hours & Daily Sadhana (ସମୟ ଏବଂ ସାଧନା)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _openingTimeController,
                    decoration: const InputDecoration(
                      labelText: 'Opening Time',
                      hintText: '06:00 AM',
                      prefixIcon: Icon(Icons.access_time),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _closingTimeController,
                    decoration: const InputDecoration(
                      labelText: 'Closing Time',
                      hintText: '08:00 PM',
                      prefixIcon: Icon(Icons.access_time_filled),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _capacityController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Seating Capacity',
                      hintText: '50',
                      prefixIcon: Icon(Icons.airline_seat_recline_normal_outlined),
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      if (n == null || n < 0) return 'Enter a valid number';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _selectedStatus,
                    decoration: InputDecoration(
                      labelText: 'Status *',
                      prefixIcon: const Icon(Icons.toggle_on_outlined),
                      suffixIcon: isCenterInchargeEditing ? const Icon(Icons.lock, size: 16) : null,
                    ),
                    items: AppConstants.centerStatuses.map((s) {
                      return DropdownMenuItem<String>(
                        value: s,
                        child: Text(AppConstants.statusLabel(s), style: const TextStyle(fontSize: 13)),
                      );
                    }).toList(),
                    onChanged: isCenterInchargeEditing
                        ? null
                        : (v) {
                            if (v != null) setState(() => _selectedStatus = v);
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _timingsController,
              decoration: const InputDecoration(
                labelText: 'Meditation Timings',
                hintText: 'e.g. 6:00 AM & 6:00 PM',
                prefixIcon: Icon(Icons.schedule_outlined),
              ),
            ),
            const SizedBox(height: 14),

            // Regular Meditation Days
            const Text(
              'Regular Meditation Days (ନିୟମିତ ଧ୍ୟାନ ବାର):',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _weekDays.map((day) {
                final isSelected = _selectedMeditationDays.contains(day);
                return FilterChip(
                  label: Text(day),
                  selected: isSelected,
                  onSelected: (sel) {
                    setState(() {
                      if (day == 'Daily') {
                        if (sel) {
                          _selectedMeditationDays = ['Daily'];
                        } else {
                          _selectedMeditationDays.remove('Daily');
                        }
                      } else {
                        _selectedMeditationDays.remove('Daily');
                        if (sel) {
                          _selectedMeditationDays.add(day);
                        } else {
                          _selectedMeditationDays.remove(day);
                        }
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _descriptionController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Center Description (ବର୍ଣ୍ଣନା)',
                hintText: 'Overview of facilities, meditation halls, and activities...',
                prefixIcon: Icon(Icons.description_outlined),
              ),
            ),
            const SizedBox(height: 14),

            TextFormField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes / Pyramid Specifications',
                hintText: 'e.g. 30x30 ft pyramid, copper cap installed, sound system available...',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: 24),

            // Section 5: Kendra Photos & Gallery
            MultiPhotoPickerWidget(
              maxPhotos: AppConstants.maxCenterPhotos,
              bucket: AppConstants.centerPhotosBucket,
              entityName: 'Kendra',
              primaryLabel: 'Primary Photo',
              existingPhotos: _existingPhotos,
              pendingPhotos: _pendingPhotos,
              onPendingPhotosChanged: (updated) {
                setState(() => _pendingPhotos = updated);
              },
              onExistingPhotoDeleted: _handleDeleteExistingPhoto,
              onSetExistingPrimary: _handleSetExistingPrimary,
              onRetryUpload: _retryUploadPhoto,
            ),
            const SizedBox(height: 32),

            // Save Action Button
            AppButton(
              label: _isEditing ? 'Save Changes (ସଂରକ୍ଷଣ କରନ୍ତୁ)' : 'Register Kendra (ପଞ୍ଜୀକରଣ କରନ୍ତୁ)',
              isLoading: _isSaving,
              onPressed: _isSaving ? null : () => _handleSave(currentUser),
            ),
            const SizedBox(height: 16),

            OutlinedButton(
              onPressed: _isSaving ? null : () => context.go(RoutePaths.centers),
              child: const Text('Cancel'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
