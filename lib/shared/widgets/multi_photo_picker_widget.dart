// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - REUSABLE SECURE MULTI-PHOTO PICKER WIDGET
// ==============================================================================
//
// What this file does:
// 1. Manages multi-photo picking (Camera & Gallery) with client-side byte checks (<= 5 MB).
// 2. Off-thread compression to <= 1280px with EXIF metadata stripping.
// 3. Previews pending and existing photos with primary/banner designation.
// 4. Per-photo removal and failure state handling with retry.
// 5. Enforces database photo limits (Centers: 6, Events: 9).
// ==============================================================================

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../services/storage_service.dart';

enum PhotoUploadState { idle, uploading, success, failed }

/// Holds a newly picked photo awaiting upload after the main record is saved:
class PendingPhotoItem {
  final String id;
  final Uint8List bytes;
  final String extension;
  final int originalSize;
  final int compressedSize;
  bool isPrimary;
  PhotoUploadState uploadState;
  String? error;
  String? uploadedStoragePath;

  PendingPhotoItem({
    required this.id,
    required this.bytes,
    required this.extension,
    required this.originalSize,
    required this.compressedSize,
    this.isPrimary = false,
    this.uploadState = PhotoUploadState.idle,
    this.error,
    this.uploadedStoragePath,
  });
}

/// Represents an existing photo already saved in the database:
class ExistingPhotoItem {
  final String id;
  final String storagePath;
  final bool isPrimary;
  final int sortOrder;

  const ExistingPhotoItem({
    required this.id,
    required this.storagePath,
    required this.isPrimary,
    this.sortOrder = 0,
  });
}

class MultiPhotoPickerWidget extends ConsumerStatefulWidget {
  final int maxPhotos;
  final String bucket;
  final String entityName; // e.g. 'Kendra' or 'Event'
  final String primaryLabel; // e.g. 'Primary' or 'Banner'
  final List<ExistingPhotoItem> existingPhotos;
  final List<PendingPhotoItem> pendingPhotos;
  final ValueChanged<List<PendingPhotoItem>> onPendingPhotosChanged;
  final ValueChanged<ExistingPhotoItem>? onExistingPhotoDeleted;
  final ValueChanged<String>? onSetExistingPrimary;
  final ValueChanged<PendingPhotoItem>? onRetryUpload;
  final bool isReadOnly;

  const MultiPhotoPickerWidget({
    super.key,
    required this.maxPhotos,
    required this.bucket,
    this.entityName = 'Kendra',
    this.primaryLabel = 'Primary Photo',
    required this.existingPhotos,
    required this.pendingPhotos,
    required this.onPendingPhotosChanged,
    this.onExistingPhotoDeleted,
    this.onSetExistingPrimary,
    this.onRetryUpload,
    this.isReadOnly = false,
  });

  @override
  ConsumerState<MultiPhotoPickerWidget> createState() => _MultiPhotoPickerWidgetState();
}

class _MultiPhotoPickerWidgetState extends ConsumerState<MultiPhotoPickerWidget> {
  bool _isProcessingSelection = false;
  String _processingMessage = '';

  int get _totalPhotos => widget.existingPhotos.length + widget.pendingPhotos.length;
  bool get _canAddMore => _totalPhotos < widget.maxPhotos && !widget.isReadOnly;

  Future<void> _pickPhoto(ImageSource source) async {
    if (!_canAddMore || _isProcessingSelection) return;

    final storageService = ref.read(storageServiceProvider);

    try {
      setState(() {
        _isProcessingSelection = true;
        _processingMessage = 'Selecting image...';
      });

      final pickedFile = await storageService.pickImage(source: source);
      if (pickedFile == null) {
        setState(() => _isProcessingSelection = false);
        return;
      }

      final bytes = await pickedFile.readAsBytes();
      final fileName = pickedFile.name;

      // 1. Strict validation (byte headers, extension, <= 5 MB limit)
      final validation = storageService.validateImageFile(
        fileName: fileName,
        fileSizeBytes: bytes.length,
        rawBytes: bytes,
      );

      if (!validation.isValid) {
        setState(() => _isProcessingSelection = false);
        _showSnackBar(validation.errorMessage ?? 'Invalid image file.');
        return;
      }

      // 2. Off-thread compression and EXIF metadata stripping
      setState(() => _processingMessage = 'Compressing image...');
      final compressed = await storageService.compressImage(
        rawBytes: bytes,
        originalExtension: validation.fileExtension ?? 'jpg',
      );

      // 3. Primary photo determination
      final hasPrimaryExisting = widget.existingPhotos.any((p) => p.isPrimary);
      final hasPrimaryPending = widget.pendingPhotos.any((p) => p.isPrimary);
      final shouldBePrimary = !hasPrimaryExisting && !hasPrimaryPending;

      final newItem = PendingPhotoItem(
        id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
        bytes: compressed.bytes,
        extension: compressed.extension,
        originalSize: bytes.length,
        compressedSize: compressed.bytes.length,
        isPrimary: shouldBePrimary,
      );

      final updatedList = List<PendingPhotoItem>.from(widget.pendingPhotos)..add(newItem);
      widget.onPendingPhotosChanged(updatedList);
    } catch (e) {
      _showSnackBar('Failed to process image: $e');
    } finally {
      if (mounted) {
        setState(() => _isProcessingSelection = false);
      }
    }
  }

  void _showSourceSheet() {
    if (!_canAddMore || _isProcessingSelection) return;

    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  'Add ${widget.entityName} Photo (ଫଟୋ ଯୋଡ଼ନ୍ତୁ)',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.saffronContainer,
                    child: Icon(Icons.camera_alt, color: AppColors.saffronDark),
                  ),
                  title: const Text('Take Photo (କ୍ୟାମେରା)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Capture using device camera', style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickPhoto(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.saffronContainer,
                    child: Icon(Icons.photo_library, color: AppColors.saffronDark),
                  ),
                  title: const Text('Choose from Gallery (ଗ୍ୟାଲେରୀ)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Select JPG, PNG, or WebP (max 5 MB)', style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickPhoto(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _removePendingPhoto(int index) {
    final updated = List<PendingPhotoItem>.from(widget.pendingPhotos);
    final removed = updated.removeAt(index);

    // If removed photo was primary, make the first remaining photo primary if needed
    if (removed.isPrimary) {
      if (widget.existingPhotos.isEmpty && updated.isNotEmpty) {
        updated[0].isPrimary = true;
      }
    }

    widget.onPendingPhotosChanged(updated);
  }

  void _setPendingPrimary(int index) {
    final updated = List<PendingPhotoItem>.from(widget.pendingPhotos);
    for (var i = 0; i < updated.length; i++) {
      updated[i].isPrimary = (i == index);
    }
    widget.onPendingPhotosChanged(updated);
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasFailedPhotos = widget.pendingPhotos.any((p) => p.uploadState == PhotoUploadState.failed);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Row: Title & Counter
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.photo_library_outlined, size: 20, color: AppColors.saffronPrimary),
                const SizedBox(width: 8),
                Text(
                  '${widget.entityName} Photos (ଫଟୋ)',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _totalPhotos >= widget.maxPhotos
                    ? AppColors.alertWarning.withValues(alpha: 0.15)
                    : AppColors.saffronContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$_totalPhotos / ${widget.maxPhotos}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: _totalPhotos >= widget.maxPhotos ? AppColors.alertWarning : AppColors.onSaffronContainer,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        Text(
          '1 ${widget.primaryLabel} + up to ${widget.maxPhotos - 1} additional photos. Photos upload after saving.',
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),

        // Failed Photos Alert Banner with Retry Action
        if (hasFailedPhotos)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.alertError.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.alertError.withValues(alpha: 0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.error_outline, color: AppColors.alertError, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Some photos failed to upload. The record is saved. You can retry failed photos below.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.alertError),
                  ),
                ),
              ],
            ),
          ),

        // Photos Grid Preview
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            // 1. Existing Photos
            ...widget.existingPhotos.map((photo) => _buildExistingPhotoCard(photo)),

            // 2. Pending Photos
            ...widget.pendingPhotos.asMap().entries.map((entry) {
              return _buildPendingPhotoCard(entry.value, entry.key);
            }),

            // 3. Add Photo Button
            if (_canAddMore) _buildAddPhotoButton(),
          ],
        ),

        if (_isProcessingSelection) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.saffronPrimary),
              ),
              const SizedBox(width: 8),
              Text(
                _processingMessage,
                style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.saffronDark),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildAddPhotoButton() {
    return InkWell(
      onTap: _showSourceSheet,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 105,
        height: 105,
        decoration: BoxDecoration(
          color: AppColors.saffronContainer.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.saffronPrimary, style: BorderStyle.solid, width: 1.5),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add_a_photo, size: 28, color: AppColors.saffronPrimary),
            const SizedBox(height: 6),
            const Text(
              'Add Photo',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.saffronDark),
            ),
            Text(
              '${widget.maxPhotos - _totalPhotos} left',
              style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingPhotoCard(PendingPhotoItem item, int index) {
    final isUploading = item.uploadState == PhotoUploadState.uploading;
    final isFailed = item.uploadState == PhotoUploadState.failed;
    final isSuccess = item.uploadState == PhotoUploadState.success;

    return Stack(
      children: [
        Container(
          width: 105,
          height: 105,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: item.isPrimary
                  ? AppColors.saffronPrimary
                  : (isFailed ? AppColors.alertError : Colors.grey.shade300),
              width: item.isPrimary ? 2.5 : 1.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(
              item.bytes,
              fit: BoxFit.cover,
              width: 105,
              height: 105,
            ),
          ),
        ),

        // Primary / Banner Badge
        if (item.isPrimary)
          Positioned(
            bottom: 4,
            left: 4,
            right: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.saffronPrimary,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                widget.primaryLabel,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          )
        else if (!widget.isReadOnly && !isUploading)
          Positioned(
            bottom: 4,
            left: 4,
            right: 4,
            child: InkWell(
              onTap: () => _setPendingPrimary(index),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'Make Primary',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 8, color: Colors.white),
                ),
              ),
            ),
          ),

        // Uploading Overlay
        if (isUploading)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),

        // Success Checkmark
        if (isSuccess)
          Positioned(
            top: 4,
            left: 4,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                color: AppColors.alertSuccess,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, size: 12, color: Colors.white),
            ),
          ),

        // Remove / Cancel Button
        if (!widget.isReadOnly && !isUploading)
          Positioned(
            top: 4,
            right: 4,
            child: InkWell(
              onTap: () => _removePendingPhoto(index),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),

        // Failed Retry Overlay Button
        if (isFailed)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.refresh, color: Colors.white, size: 22),
                  const SizedBox(height: 2),
                  InkWell(
                    onTap: () => widget.onRetryUpload?.call(item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'Retry',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.red),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildExistingPhotoCard(ExistingPhotoItem photo) {
    final signedUrlAsync = widget.bucket == AppConstants.centerPhotosBucket
        ? ref.watch(signedCenterPhotoUrlProvider(photo.storagePath))
        : ref.watch(signedEventPhotoUrlProvider(photo.storagePath));

    final demoBytes = StorageService.getCachedDemoBytes(photo.storagePath);

    return Stack(
      children: [
        Container(
          width: 105,
          height: 105,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: photo.isPrimary ? AppColors.saffronPrimary : Colors.grey.shade300,
              width: photo.isPrimary ? 2.5 : 1.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: demoBytes != null
                ? Image.memory(demoBytes, fit: BoxFit.cover)
                : signedUrlAsync.when(
                    data: (url) {
                      if (url != null && url.isNotEmpty) {
                        return Image.network(
                          url,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _buildFallbackThumbnail(),
                        );
                      }
                      return _buildFallbackThumbnail();
                    },
                    loading: () => Container(
                      color: Colors.grey.shade100,
                      child: const Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.saffronPrimary),
                        ),
                      ),
                    ),
                    error: (_, __) => _buildFallbackThumbnail(),
                  ),
          ),
        ),

        // Primary / Banner Badge
        if (photo.isPrimary)
          Positioned(
            bottom: 4,
            left: 4,
            right: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.saffronPrimary,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                widget.primaryLabel,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          )
        else if (!widget.isReadOnly && widget.onSetExistingPrimary != null)
          Positioned(
            bottom: 4,
            left: 4,
            right: 4,
            child: InkWell(
              onTap: () => widget.onSetExistingPrimary?.call(photo.id),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'Make Primary',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 8, color: Colors.white),
                ),
              ),
            ),
          ),

        // Delete Existing Photo
        if (!widget.isReadOnly && widget.onExistingPhotoDeleted != null)
          Positioned(
            top: 4,
            right: 4,
            child: InkWell(
              onTap: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete Photo? (ଫଟୋ ହଟାଇବେ କି?)'),
                    content: const Text('Are you sure you want to remove this photo?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  widget.onExistingPhotoDeleted?.call(photo);
                }
              },
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.red.shade700,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.delete_outline, size: 14, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFallbackThumbnail() {
    return Container(
      color: AppColors.saffronContainer,
      child: const Center(
        child: Icon(Icons.image, size: 28, color: AppColors.saffronPrimary),
      ),
    );
  }
}

