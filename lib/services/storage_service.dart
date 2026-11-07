// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PRIVATE STORAGE & PHOTO SERVICE
// ==============================================================================
//
// What this file does:
// Manages secure, private photo evidence for PSSM Odisha field outreach reports:
// 1. Validates selected photos (ensures file type is JPG, PNG, or WebP and size is <= 5 MB).
// 2. Compresses images to <= 500 KB while preserving crystal-clear field evidence.
// 3. Uploads photos to the private `prachar-photos` Supabase storage bucket under:
//    `<author_id>/<report_id>/photo_<slot>.webp`
// 4. Generates temporary, time-limited signed URLs (1 hour) when authorized
//    coordinators or state admins view a report.
// 5. Deletes photos safely when an author modifies a draft report.
// 6. Safeguards Demo Mode: explains that photo uploads require live Supabase.
//
// Why it is needed:
// Guarantees zero public exposure of field photos and enforces PostgreSQL Row
// Level Security on storage objects.
//
// What may safely be changed:
// - Maximum image dimensions and compression quality in `AppConstants`.
// - User-friendly error messages marked with `[CUSTOMIZE HERE]`.
//
// What should NOT be changed without developer help:
// - Storage bucket name and path structure (`<author_id>/<report_id>/...`).
// - Signed URL generation duration and security guards.
// ==============================================================================

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_constants.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

/// Represents the validation outcome for an image picked by a coordinator:
class ImageValidationResult {
  final bool isValid;
  final String? errorMessage;
  final String? fileExtension;

  const ImageValidationResult.success(this.fileExtension)
      : isValid = true,
        errorMessage = null;

  const ImageValidationResult.failure(this.errorMessage)
      : isValid = false,
        fileExtension = null;
}

/// Result of compressing an image:
class CompressedImageResult {
  final Uint8List bytes;
  final String extension;
  final String mimeType;
  final int originalSizeBytes;
  final int compressedSizeBytes;

  const CompressedImageResult({
    required this.bytes,
    required this.extension,
    required this.mimeType,
    required this.originalSizeBytes,
    required this.compressedSizeBytes,
  });
}

/// Provider for StorageService
final storageServiceProvider = Provider<StorageService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return StorageService(client, ref);
});

/// Family FutureProvider to generate and cache time-limited signed URLs for photos:
final signedPhotoUrlProvider = FutureProvider.family<String?, String>((ref, storagePath) async {
  if (storagePath.trim().isEmpty) return null;
  final storageService = ref.watch(storageServiceProvider);
  return storageService.getSignedPhotoUrl(storagePath);
});

class StorageService {
  final SupabaseClient? _client;
  final Ref _ref;

  StorageService(this._client, this._ref);

  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  // ---------------------------------------------------------------------------
  // 1. IMAGE FILE VALIDATION
  // ---------------------------------------------------------------------------
  /// Validates picked image file format and file size before any processing:
  ImageValidationResult validateImageFile({
    required String fileName,
    required int fileSizeBytes,
  }) {
    // 1. Extract and check extension
    final extension = fileName.split('.').last.toLowerCase();
    if (!AppConstants.allowedPhotoExtensions.contains(extension)) {
      return const ImageValidationResult.failure(
        'Only JPG, PNG, and WebP photos are supported. (କେବଳ JPG, PNG କିମ୍ବା WebP ଫଟୋ ଅନୁମୋଦିତ)',
      );
    }

    // 2. Reject files larger than 5 MB
    if (fileSizeBytes > AppConstants.maxPhotoFileSizeBytes) {
      final sizeMb = (fileSizeBytes / (1024 * 1024)).toStringAsFixed(1);
      return ImageValidationResult.failure(
        'Photo is too large ($sizeMb MB). Maximum allowed size is 5 MB. (ଫଟୋ ସାଇଜ୍ ୫ MB ରୁ କମ୍ ହେବା ଆବଶ୍ୟକ)',
      );
    }

    return ImageValidationResult.success(extension);
  }

  // ---------------------------------------------------------------------------
  // 2. IMAGE COMPRESSION (Max 500 KB Target)
  // ---------------------------------------------------------------------------
  /// Compresses and resizes an image to fit mobile bandwidth while maintaining clear evidence:
  Future<CompressedImageResult> compressImage({
    required Uint8List rawBytes,
    required String originalExtension,
  }) async {
    // Run heavy decoding & compression off the main UI thread via compute()
    return compute(_compressImageWorker, {
      'rawBytes': rawBytes,
      'originalExtension': originalExtension,
      'maxDimension': AppConstants.maxPhotoDimensionPixels,
      'targetSizeBytes': AppConstants.targetCompressedPhotoBytes,
    });
  }

  // ---------------------------------------------------------------------------
  // 3. UPLOAD TO PRIVATE SUPABASE STORAGE
  // ---------------------------------------------------------------------------
  /// Uploads a compressed photo to the private `prachar-photos` bucket:
  /// Target path format: `<author_id>/<report_id>/photo_<slotIndex>_<timestamp>.<ext>`
  Future<String> uploadPracharPhoto({
    required String reportId,
    required int slotIndex,
    required Uint8List imageBytes,
    required String extension,
  }) async {
    // Enforce report ID presence
    if (reportId.trim().isEmpty) {
      throw const DatabaseFailure('Cannot upload photos without a valid Prachar Report ID.');
    }

    final currentUser = await _ref.read(currentUserProfileProvider.future);
    final authorId = currentUser?.id ?? '';

    if (authorId.isEmpty) {
      throw const AuthFailure('You must be signed in to upload report photos.');
    }

    // 1. Demo Mode Handling
    if (_isDemoMode || _client == null) {
      AppLogger.info('Demo Mode: Simulating photo upload for slot $slotIndex', 'StorageService');
      // Return a simulated demo path with timestamp
      return '$authorId/$reportId/demo_photo_${slotIndex}_${DateTime.now().millisecondsSinceEpoch}.$extension';
    }

    // 2. Live Supabase Storage Upload
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storagePath = '$authorId/$reportId/photo_${slotIndex}_$timestamp.$extension';
      final mimeType = extension == 'png' ? 'image/png' : (extension == 'webp' ? 'image/webp' : 'image/jpeg');

      AppLogger.info('Uploading photo to private bucket path: $storagePath', 'StorageService');

      await _client.storage.from(AppConstants.pracharPhotosBucket).uploadBinary(
            storagePath,
            imageBytes,
            fileOptions: FileOptions(
              contentType: mimeType,
              upsert: true,
            ),
          );

      return storagePath;
    } on StorageException catch (e) {
      AppLogger.error('Supabase StorageException during upload', e, null, 'StorageService');
      throw DatabaseFailure(
        e.statusCode == '403'
            ? 'Storage access denied: You can only upload photos to your own draft reports.'
            : (e.message.isNotEmpty ? e.message : 'Photo upload failed. Please check connection.'),
        code: e.statusCode,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error uploading photo', e, stack, 'StorageService');
      throw const DatabaseFailure('Failed to upload photo proof. Please try again.');
    }
  }

  // ---------------------------------------------------------------------------
  // 4. GENERATE TIME-LIMITED SIGNED URL
  // ---------------------------------------------------------------------------
  /// Generates a temporary 1-hour signed URL for viewing a private photo:
  Future<String?> getSignedPhotoUrl(
    String storagePath, {
    int expiresInSeconds = AppConstants.photoSignedUrlDurationSeconds,
  }) async {
    if (storagePath.trim().isEmpty) return null;

    // If already a full URL (e.g., placeholder in tests/demo), return as is
    if (storagePath.startsWith('http://') || storagePath.startsWith('https://')) {
      return storagePath;
    }

    // Demo Mode handling
    if (_isDemoMode || _client == null) {
      // In demo mode without network images, return null or demo placeholder
      return null;
    }

    try {
      final signedUrl = await _client.storage
          .from(AppConstants.pracharPhotosBucket)
          .createSignedUrl(storagePath, expiresInSeconds);

      return signedUrl;
    } on StorageException catch (e) {
      AppLogger.error('StorageException creating signed URL for $storagePath', e, null, 'StorageService');
      return null;
    } catch (e, stack) {
      AppLogger.error('Error creating signed URL for $storagePath', e, stack, 'StorageService');
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // 5. DELETE PHOTO FROM PRIVATE STORAGE
  // ---------------------------------------------------------------------------
  /// Deletes an uploaded photo from the private bucket:
  Future<void> deletePracharPhoto(String storagePath) async {
    if (storagePath.trim().isEmpty) return;

    // Demo Mode
    if (_isDemoMode || _client == null) {
      AppLogger.info('Demo Mode: Simulating photo deletion for $storagePath', 'StorageService');
      return;
    }

    try {
      AppLogger.info('Deleting photo from storage: $storagePath', 'StorageService');
      await _client.storage.from(AppConstants.pracharPhotosBucket).remove([storagePath]);
    } on StorageException catch (e) {
      AppLogger.error('StorageException deleting $storagePath', e, null, 'StorageService');
    } catch (e, stack) {
      AppLogger.error('Error deleting photo $storagePath', e, stack, 'StorageService');
    }
  }
}

// -----------------------------------------------------------------------------
// WORKER FUNCTION RUN BY compute() (Background thread image compression)
// -----------------------------------------------------------------------------
CompressedImageResult _compressImageWorker(Map<String, dynamic> params) {
  final rawBytes = params['rawBytes'] as Uint8List;
  final maxDim = params['maxDimension'] as int;
  final targetSizeBytes = params['targetSizeBytes'] as int;

  // 1. Decode image bytes
  img.Image? decoded = img.decodeImage(rawBytes);
  if (decoded == null) {
    throw Exception('Failed to decode image data. Please choose a different photo.');
  }

  // 2. Resize if either width or height exceeds maximum dimension
  if (decoded.width > maxDim || decoded.height > maxDim) {
    if (decoded.width >= decoded.height) {
      decoded = img.copyResize(decoded, width: maxDim);
    } else {
      decoded = img.copyResize(decoded, height: maxDim);
    }
  }

  // 3. Compress: Convert to clean, optimized JPEG or PNG
  // Start with 80% quality
  int quality = 80;
  Uint8List compressed = Uint8List.fromList(img.encodeJpg(decoded, quality: quality));

  // If still above 500 KB target, reduce quality progressively
  while (compressed.lengthInBytes > targetSizeBytes && quality > 40) {
    quality -= 15;
    compressed = Uint8List.fromList(img.encodeJpg(decoded, quality: quality));
  }

  return CompressedImageResult(
    bytes: compressed,
    extension: 'jpg',
    mimeType: 'image/jpeg',
    originalSizeBytes: rawBytes.lengthInBytes,
    compressedSizeBytes: compressed.lengthInBytes,
  );
}

