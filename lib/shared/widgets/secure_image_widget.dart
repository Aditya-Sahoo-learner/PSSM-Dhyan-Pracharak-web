// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - REUSABLE SECURE IMAGE WIDGET
// ==============================================================================
//
// What this file does:
// Provides a unified, production-grade image component used across all app screens:
// 1. Camera & Gallery image selection via ImagePicker.
// 2. Strict client-side validation (JPEG, PNG, WebP only; <= 5 MB; magic bytes).
// 3. Off-thread compression and resizing (target <= 1280px, quality ~80, EXIF stripped).
// 4. Live progress indicator, error handling, and 1-click retry.
// 5. Viewing with temporary time-limited signed URLs (zero public URLs).
// 6. Graceful fallbacks: initials badge, verified active mark, demo mode preview.
// 7. Interactive controls (upload, replace, remove) exclusively on My Profile.
// ==============================================================================

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../services/storage_service.dart';

class SecureImageWidget extends ConsumerStatefulWidget {
  /// The Supabase storage path (e.g. `{user_id}/avatar.jpg` or `{author}/{report}/photo_1.webp`)
  final String? storagePath;

  /// Supabase private bucket name (defaults to 'profile-photos')
  final String bucket;

  /// Initials or character displayed when no photo exists (e.g. 'RM' or 'P')
  final String fallbackInitials;

  /// Whether upload, replace, and remove controls are enabled (true only on My Profile)
  final bool canEdit;

  /// Circular avatar shape (true) or rounded rectangle (false)
  final bool isCircle;

  /// Radius when rendered as a circle
  final double radius;

  /// Explicit width (for non-circle mode)
  final double? width;

  /// Explicit height (for non-circle mode)
  final double? height;

  /// Border radius (for non-circle mode)
  final BorderRadius? borderRadius;

  /// Whether to display a green verified checkmark at the bottom-right corner
  final bool showActiveBadge;

  /// Optional label (e.g. 'Photo 1 - Banner') for report evidence slots
  final String? slotLabel;

  /// Callback when a photo is successfully uploaded
  final ValueChanged<String>? onPhotoUploaded;

  /// Callback when a photo is removed
  final VoidCallback? onPhotoRemoved;

  const SecureImageWidget({
    super.key,
    this.storagePath,
    this.bucket = AppConstants.profilePhotosBucket,
    required this.fallbackInitials,
    this.canEdit = false,
    this.isCircle = true,
    this.radius = 28.0,
    this.width,
    this.height,
    this.borderRadius,
    this.showActiveBadge = false,
    this.slotLabel,
    this.onPhotoUploaded,
    this.onPhotoRemoved,
  });

  @override
  ConsumerState<SecureImageWidget> createState() => _SecureImageWidgetState();
}

class _SecureImageWidgetState extends ConsumerState<SecureImageWidget> {
  bool _isProcessing = false;
  String _statusMessage = '';
  String? _errorMessage;
  Uint8List? _localPreviewBytes;

  // Cached bytes for retry if upload fails
  Uint8List? _pendingUploadBytes;
  String? _pendingExtension;

  double get _effectiveWidth => widget.width ?? (widget.radius * 2);
  double get _effectiveHeight => widget.height ?? (widget.radius * 2);
  BorderRadius get _effectiveBorderRadius =>
      widget.borderRadius ?? (widget.isCircle ? BorderRadius.circular(widget.radius) : BorderRadius.circular(12));

  // ---------------------------------------------------------------------------
  // INTERACTION: SOURCE SELECTION & ACTION SHEET
  // ---------------------------------------------------------------------------
  void _showImageOptions() {
    if (!widget.canEdit || _isProcessing) return;

    final hasPhoto = (_localPreviewBytes != null) || (widget.storagePath != null && widget.storagePath!.isNotEmpty);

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
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  hasPhoto ? 'Change Profile Photo (ଫଟୋ ବଦଳାନ୍ତୁ)' : 'Upload Profile Photo (ଫଟୋ ଅପଲୋଡ଼)',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),

                // Option 1: Camera
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.saffronContainer,
                    child: Icon(Icons.camera_alt, color: AppColors.saffronDark),
                  ),
                  title: const Text('Take Photo (କ୍ୟାମେରା)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Capture using device camera', style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndProcessImage(ImageSource.camera);
                  },
                ),

                // Option 2: Gallery
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.saffronContainer,
                    child: Icon(Icons.photo_library, color: AppColors.saffronDark),
                  ),
                  title: const Text('Choose from Gallery (ଗ୍ୟାଲେରୀ)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Select JPG, PNG, or WebP photo', style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndProcessImage(ImageSource.gallery);
                  },
                ),

                // Option 3: Remove photo (if one exists)
                if (hasPhoto) ...[
                  const Divider(height: 24),
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.red.shade50,
                      child: const Icon(Icons.delete_outline, color: Colors.red),
                    ),
                    title: const Text('Remove Photo (ଫଟୋ ହଟାନ୍ତୁ)', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.pop(ctx);
                      _confirmAndRemovePhoto();
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // PROCESS: PICK, VALIDATE, COMPRESS, UPLOAD
  // ---------------------------------------------------------------------------
  Future<void> _pickAndProcessImage(ImageSource source) async {
    final storageService = ref.read(storageServiceProvider);

    try {
      setState(() {
        _isProcessing = true;
        _statusMessage = 'Selecting image...';
        _errorMessage = null;
      });

      final pickedFile = await storageService.pickImage(source: source);
      if (pickedFile == null) {
        setState(() => _isProcessing = false);
        return;
      }

      final bytes = await pickedFile.readAsBytes();
      final fileName = pickedFile.name;

      // 1. Validation (extension, size, and byte-level magic inspection)
      final validation = storageService.validateImageFile(
        fileName: fileName,
        fileSizeBytes: bytes.length,
        rawBytes: bytes,
      );

      if (!validation.isValid) {
        setState(() {
          _isProcessing = false;
          _errorMessage = validation.errorMessage;
        });
        _showSnackBar(validation.errorMessage ?? 'Invalid image file.');
        return;
      }

      // 2. Off-thread Compression & EXIF Stripping
      setState(() => _statusMessage = 'Compressing photo...');
      final compressed = await storageService.compressImage(
        rawBytes: bytes,
        originalExtension: validation.fileExtension ?? 'jpg',
      );

      // Cache for retry if upload fails
      _pendingUploadBytes = compressed.bytes;
      _pendingExtension = compressed.extension;

      // 3. Upload to private storage
      await _executeUpload(compressed.bytes, compressed.extension);
    } catch (e) {
      setState(() {
        _isProcessing = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
      _showSnackBar('Photo upload failed: $_errorMessage');
    }
  }

  Future<void> _executeUpload(Uint8List bytes, String extension) async {
    final storageService = ref.read(storageServiceProvider);
    setState(() => _statusMessage = 'Uploading to private storage...');

    try {
      final storagePath = await storageService.uploadProfilePhoto(
        imageBytes: bytes,
        extension: extension,
      );

      setState(() {
        _localPreviewBytes = bytes;
        _isProcessing = false;
        _errorMessage = null;
        _pendingUploadBytes = null;
        _pendingExtension = null;
      });

      widget.onPhotoUploaded?.call(storagePath);
      _showSnackBar('Profile photo updated successfully. (ଫଟୋ ସଫଳତାର ସହ ଯୋଡ଼ାଗଲା)');
    } catch (e) {
      setState(() {
        _isProcessing = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
      _showSnackBar('Upload error: $_errorMessage');
    }
  }

  void _retryUpload() {
    if (_pendingUploadBytes != null && _pendingExtension != null) {
      setState(() {
        _isProcessing = true;
        _errorMessage = null;
      });
      _executeUpload(_pendingUploadBytes!, _pendingExtension!);
    }
  }

  // ---------------------------------------------------------------------------
  // REMOVE PHOTO
  // ---------------------------------------------------------------------------
  Future<void> _confirmAndRemovePhoto() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Photo (ଫଟୋ ହଟାଇବେ କି?)'),
        content: const Text('Are you sure you want to remove your profile photo? Your initials will be displayed instead.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel (ନାହିଁ)'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove (ହଟାନ୍ତୁ)'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        _isProcessing = true;
        _statusMessage = 'Removing photo...';
      });

      try {
        final storageService = ref.read(storageServiceProvider);
        await storageService.deleteProfilePhoto();

        setState(() {
          _localPreviewBytes = null;
          _isProcessing = false;
          _errorMessage = null;
          _pendingUploadBytes = null;
          _pendingExtension = null;
        });

        widget.onPhotoRemoved?.call();
        _showSnackBar('Profile photo removed. (ଫଟୋ ହଟାଗଲା)');
      } catch (e) {
        setState(() {
          _isProcessing = false;
          _errorMessage = e.toString();
        });
        _showSnackBar('Failed to remove photo.');
      }
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BUILD METHOD & PRESENTATION
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final width = _effectiveWidth;
    final height = _effectiveHeight;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          clipBehavior: Clip.none,
          children: [
            // Main Photo / Avatar Container
            GestureDetector(
              onTap: widget.canEdit ? _showImageOptions : null,
              child: Container(
                width: width,
                height: height,
                decoration: BoxDecoration(
                  borderRadius: _effectiveBorderRadius,
                  border: Border.all(
                    color: _errorMessage != null
                        ? Colors.red
                        : (_isProcessing ? AppColors.saffronPrimary : AppColors.saffronLight.withValues(alpha: 0.5)),
                    width: widget.canEdit ? 2.0 : 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: _effectiveBorderRadius,
                  child: _buildImageContent(),
                ),
              ),
            ),

            // Active Verified Badge
            if (widget.showActiveBadge)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: AppColors.alertSuccess,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
              ),

            // Edit Overlay Badge (Camera icon on My Profile)
            if (widget.canEdit && !_isProcessing)
              Positioned(
                bottom: -4,
                right: -4,
                child: Material(
                  color: AppColors.saffronPrimary,
                  shape: const CircleBorder(),
                  elevation: 2,
                  child: InkWell(
                    onTap: _showImageOptions,
                    customBorder: const CircleBorder(),
                    child: const Padding(
                      padding: EdgeInsets.all(6.0),
                      child: Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ),

            // In-flight progress overlay
            if (_isProcessing)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: _effectiveBorderRadius,
                  ),
                  child: const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),

        // Error & Retry row
        if (_errorMessage != null && widget.canEdit) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 14, color: Colors.red),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(fontSize: 11, color: Colors.red),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_pendingUploadBytes != null) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: _retryUpload,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      'Retry (ପୁନଃଚେଷ୍ଟା)',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],

        // Status text during compression/upload
        if (_isProcessing && _statusMessage.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            _statusMessage,
            style: const TextStyle(fontSize: 11, color: AppColors.saffronDark, fontStyle: FontStyle.italic),
          ),
        ],

        // Optional label
        if (widget.slotLabel != null) ...[
          const SizedBox(height: 4),
          Text(
            widget.slotLabel!,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // IMAGE CONTENT RESOLUTION
  // ---------------------------------------------------------------------------
  Widget _buildImageContent() {
    // 1. Local preview bytes (just picked or compressed)
    if (_localPreviewBytes != null) {
      return Image.memory(
        _localPreviewBytes!,
        fit: BoxFit.cover,
        width: _effectiveWidth,
        height: _effectiveHeight,
      );
    }

    // 2. Demo mode in-memory cache check
    final storagePath = widget.storagePath;
    if (storagePath != null && storagePath.isNotEmpty) {
      final demoBytes = StorageService.getCachedDemoBytes(storagePath);
      if (demoBytes != null) {
        return Image.memory(
          demoBytes,
          fit: BoxFit.cover,
          width: _effectiveWidth,
          height: _effectiveHeight,
        );
      }

      // If full external URL
      if (storagePath.startsWith('http://') || storagePath.startsWith('https://')) {
        return Image.network(
          storagePath,
          fit: BoxFit.cover,
          width: _effectiveWidth,
          height: _effectiveHeight,
          errorBuilder: (_, __, ___) => _buildFallback(),
        );
      }

      // 3. Resolve time-limited signed URL via Riverpod provider
      final signedUrlAsync = ref.watch(signedProfilePhotoUrlProvider(storagePath));

      return signedUrlAsync.when(
        data: (signedUrl) {
          if (signedUrl != null && signedUrl.isNotEmpty) {
            return Image.network(
              signedUrl,
              fit: BoxFit.cover,
              width: _effectiveWidth,
              height: _effectiveHeight,
              loadingBuilder: (ctx, child, progress) {
                if (progress == null) return child;
                return _buildFallback(isLoading: true);
              },
              errorBuilder: (_, __, ___) => _buildFallback(),
            );
          }
          return _buildFallback();
        },
        loading: () => _buildFallback(isLoading: true),
        error: (_, __) => _buildFallback(),
      );
    }

    // 4. Fallback initials
    return _buildFallback();
  }

  Widget _buildFallback({bool isLoading = false}) {
    final initials = widget.fallbackInitials.trim().isNotEmpty ? widget.fallbackInitials.trim() : 'P';

    return Container(
      color: AppColors.saffronContainer,
      child: Center(
        child: isLoading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.saffronPrimary),
                ),
              )
            : Text(
                initials,
                style: TextStyle(
                  fontSize: (_effectiveHeight * 0.42).clamp(12.0, 38.0),
                  fontWeight: FontWeight.bold,
                  color: AppColors.onSaffronContainer,
                ),
              ),
      ),
    );
  }
}
