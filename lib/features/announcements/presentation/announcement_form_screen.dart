import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/announcement_model.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/announcements_service.dart';
import '../../../services/auth_service.dart';
import '../../../services/storage_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';

class AnnouncementFormScreen extends ConsumerStatefulWidget {
  final AnnouncementModel? initialAnnouncement;

  const AnnouncementFormScreen({super.key, this.initialAnnouncement});

  @override
  ConsumerState<AnnouncementFormScreen> createState() => _AnnouncementFormScreenState();
}

class _AnnouncementFormScreenState extends ConsumerState<AnnouncementFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _actionUrlController = TextEditingController();
  final _actionLabelController = TextEditingController();

  String _category = 'general';
  String _visibility = 'public';
  String _selectedDistrict = 'All Odisha';
  bool _isPinned = false;
  DateTime? _expiresAt;

  Uint8List? _localFlyerBytes;
  String? _localFlyerExt;
  String? _existingImagePath;

  bool _isSaving = false;
  String? _errorMessage;

  bool get _isEditing => widget.initialAnnouncement != null;

  @override
  void initState() {
    super.initState();
    final a = widget.initialAnnouncement;
    if (a != null) {
      _titleController.text = a.title;
      _bodyController.text = a.body;
      _actionUrlController.text = a.actionUrl ?? '';
      _actionLabelController.text = a.actionLabel ?? '';
      _category = a.category;
      _visibility = a.visibility;
      _selectedDistrict = a.district ?? 'All Odisha';
      _isPinned = a.isPinned;
      _expiresAt = a.expiresAt;
      _existingImagePath = a.imagePath;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _actionUrlController.dispose();
    _actionLabelController.dispose();
    super.dispose();
  }

  Future<void> _pickFlyer() async {
    final storageService = ref.read(storageServiceProvider);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;

      final rawBytes = await picked.readAsBytes();
      final validation = storageService.validateImageFile(
        fileName: picked.name,
        fileSizeBytes: rawBytes.lengthInBytes,
        rawBytes: rawBytes,
      );
      if (!validation.isValid) {
        setState(() => _errorMessage = validation.errorMessage);
        return;
      }

      final compressed = await storageService.compressImage(
        rawBytes: rawBytes,
        originalExtension: validation.fileExtension ?? 'jpg',
      );
      if (!mounted) return;
      setState(() {
        _localFlyerBytes = compressed.bytes;
        _localFlyerExt = compressed.extension;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to pick flyer: $e');
    }
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiresAt ?? now.add(const Duration(days: 7)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _expiresAt = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
      });
    }
  }

  Future<void> _handleSave(dynamic currentUser) async {
    if (!_formKey.currentState!.validate()) return;

    final userRole = currentUser?.role as UserRole? ?? UserRole.volunteerMaster;
    final myDistrict = currentUser?.assignedDistrict as String?;

    String? effectiveDistrict = _selectedDistrict == 'All Odisha' ? null : _selectedDistrict;
    if (userRole == UserRole.districtCoordinator) {
      effectiveDistrict = myDistrict;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final storageService = ref.read(storageServiceProvider);
      final announcementsService = ref.read(announcementsServiceProvider);

      String? finalImagePath = _existingImagePath;
      if (_localFlyerBytes != null) {
        finalImagePath = await storageService.uploadAnnouncementPhoto(
          imageBytes: _localFlyerBytes!,
          extension: _localFlyerExt ?? 'jpg',
        );
      }

      final model = AnnouncementModel(
        id: widget.initialAnnouncement?.id ?? '',
        title: _titleController.text.trim(),
        body: _bodyController.text.trim(),
        category: _category,
        visibility: _visibility,
        district: effectiveDistrict,
        imagePath: finalImagePath,
        actionUrl: _actionUrlController.text.trim().isEmpty ? null : _actionUrlController.text.trim(),
        actionLabel: _actionLabelController.text.trim().isEmpty ? null : _actionLabelController.text.trim(),
        isPinned: _isPinned,
        expiresAt: _expiresAt,
        authorId: widget.initialAnnouncement?.authorId ?? (currentUser?.id as String? ?? ''),
      );

      if (_isEditing) {
        await announcementsService.updateAnnouncement(model);
      } else {
        await announcementsService.createAnnouncement(model);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isEditing ? 'Announcement updated!' : 'Announcement published!'),
          backgroundColor: AppColors.saffronPrimary,
        ),
      );
      context.go(RoutePaths.dashboard);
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
    final currentUser = userProfileAsync.valueOrNull;
    final isStateAdmin = currentUser?.isStateAdmin == true;
    final isDistrictLead = currentUser?.isApprovedDistrictCoordinator == true;

    if (!isStateAdmin && !isDistrictLead) {
      return AppScaffold(
        title: 'Post Announcement',
        child: Center(
          child: Padding(
            padding: AppDimensions.screenPadding,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.campaign_outlined, size: 56, color: AppColors.saffronPrimary),
                const SizedBox(height: 16),
                const Text(
                  'Only State Admins and District Leads can publish announcements.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                AppButton(label: 'Back', onPressed: () => context.go(RoutePaths.dashboard)),
              ],
            ),
          ),
        ),
      );
    }

    if (isDistrictLead && !isStateAdmin && currentUser?.assignedDistrict != null) {
      _selectedDistrict = currentUser!.assignedDistrict!;
    }

    return AppScaffold(
      title: _isEditing ? 'Edit Announcement' : 'Post Announcement',
      child: SingleChildScrollView(
        padding: AppDimensions.screenPadding,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_errorMessage!, style: const TextStyle(color: AppColors.alertError)),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Announcement Title *',
                  hintText: 'e.g. Full Moon Dhyana Mahotsav — Puri',
                ),
                validator: (v) => (v == null || v.trim().length < 3) ? 'Enter a title (min 3 chars)' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _bodyController,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Message / Details *',
                  hintText: 'Share clear details, timings, or circular instructions...',
                  alignLabelWithHint: true,
                ),
                validator: (v) => (v == null || v.trim().length < 5) ? 'Enter announcement details' : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: const [
                        DropdownMenuItem(value: 'general', child: Text('General')),
                        DropdownMenuItem(value: 'camp', child: Text('Meditation Camp')),
                        DropdownMenuItem(value: 'urgent', child: Text('Urgent')),
                        DropdownMenuItem(value: 'circular', child: Text('Circular')),
                      ],
                      onChanged: (v) => setState(() => _category = v ?? 'general'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _visibility,
                      decoration: const InputDecoration(labelText: 'Audience'),
                      items: const [
                        DropdownMenuItem(value: 'public', child: Text('Public (Everyone)')),
                        DropdownMenuItem(value: 'all_logged_in', child: Text('Logged-in Members')),
                        DropdownMenuItem(value: 'leads_and_admins_only', child: Text('Leads & Admins Only')),
                      ],
                      onChanged: (v) => setState(() => _visibility = v ?? 'public'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _selectedDistrict,
                decoration: const InputDecoration(labelText: 'Target District'),
                items: [
                  if (isStateAdmin) const DropdownMenuItem(value: 'All Odisha', child: Text('All Odisha (Statewide)')),
                  ...AppConstants.odishaDistricts.map(
                    (d) => DropdownMenuItem(value: d, child: Text(d)),
                  ),
                ],
                onChanged: isStateAdmin ? (v) => setState(() => _selectedDistrict = v ?? 'All Odisha') : null,
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pin to Top of Feed'),
                subtitle: Text(
                  isStateAdmin && _selectedDistrict == 'All Odisha'
                      ? 'Max 2 active statewide pins allowed'
                      : 'Max 1 active pin per district',
                ),
                value: _isPinned,
                onChanged: (v) => setState(() => _isPinned = v),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_busy_outlined, color: AppColors.saffronPrimary),
                title: const Text('Optional Expiry Date'),
                subtitle: Text(
                  _expiresAt != null
                      ? 'Expires on ${DateFormat('dd MMM yyyy').format(_expiresAt!)}'
                      : 'No expiry (stays active until deleted)',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_expiresAt != null)
                      IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() => _expiresAt = null),
                      ),
                    TextButton(onPressed: _pickExpiryDate, child: const Text('Select')),
                  ],
                ),
              ),
              const Divider(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _actionUrlController,
                      decoration: const InputDecoration(
                        labelText: 'Optional Action Link (URL)',
                        hintText: 'https://...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _actionLabelController,
                      decoration: const InputDecoration(
                        labelText: 'Button Label',
                        hintText: 'e.g. Register / View PDF',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _pickFlyer,
                icon: const Icon(Icons.image_outlined),
                label: Text(
                  _localFlyerBytes != null
                      ? 'Flyer Selected (${(_localFlyerBytes!.lengthInBytes / 1024).round()} KB)'
                      : (_existingImagePath != null ? 'Replace Flyer Image' : 'Attach Optional Flyer Image (<= 300 KB)'),
                ),
              ),
              if (_localFlyerBytes != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(_localFlyerBytes!, height: 160, fit: BoxFit.cover),
                ),
              ],
              const SizedBox(height: 24),
              AppButton(
                label: _isEditing ? 'Save Changes' : 'Publish Announcement',
                icon: Icons.campaign_rounded,
                isLoading: _isSaving,
                onPressed: _isSaving ? null : () => _handleSave(currentUser),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
