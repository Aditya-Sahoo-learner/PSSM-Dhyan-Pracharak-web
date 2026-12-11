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

import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_constants.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import 'auth_service.dart';
import 'people_service.dart';
import 'supabase_service.dart';

/// Generates a standard RFC4122 v4 UUID string without external dependencies:
String generateUuidV4() {
  final random = Random.secure();
  final values = List<int>.generate(16, (i) => random.nextInt(256));
  values[6] = (values[6] & 0x0f) | 0x40; // RFC4122 v4
  values[8] = (values[8] & 0x3f) | 0x80; // variant
  final hex = values.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Checks file byte headers to verify genuine JPEG, PNG, or WebP format:
bool isSupportedImageBytes(Uint8List bytes) {
  if (bytes.length < 12) return false;

  // JPEG magic bytes: 0xFF, 0xD8, 0xFF
  if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
    return true;
  }

  // PNG magic bytes: 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A
  if (bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return true;
  }

  // WebP magic bytes: RIFF at 0..3 and WEBP at 8..11
  if (bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return true;
  }

  return false;
}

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

/// Family FutureProvider to generate and cache time-limited signed URLs for field photos:
final signedPhotoUrlProvider = FutureProvider.family<String?, String>((ref, storagePath) async {
  if (storagePath.trim().isEmpty) return null;
  final storageService = ref.watch(storageServiceProvider);
  return storageService.getSignedPhotoUrl(storagePath);
});

/// Family FutureProvider to generate and cache time-limited signed URLs for profile photos:
final signedProfilePhotoUrlProvider = FutureProvider.family<String?, String>((ref, storagePath) async {
  if (storagePath.trim().isEmpty) return null;
  final storageService = ref.watch(storageServiceProvider);
  return storageService.getSignedProfilePhotoUrl(storagePath);
});

/// Family FutureProvider to generate and cache time-limited signed URLs for center photos:
final signedCenterPhotoUrlProvider = FutureProvider.family<String?, String>((ref, storagePath) async {
  if (storagePath.trim().isEmpty) return null;
  final storageService = ref.read(storageServiceProvider);
  return storageService.getSignedCenterPhotoUrl(storagePath);
});

/// Family FutureProvider to generate and cache time-limited signed URLs for event photos:
final signedEventPhotoUrlProvider = FutureProvider.family<String?, String>((ref, storagePath) async {
  if (storagePath.trim().isEmpty) return null;
  final storageService = ref.read(storageServiceProvider);
  return storageService.getSignedEventPhotoUrl(storagePath);
});

final signedAnnouncementPhotoUrlProvider = FutureProvider.family<String?, String>((ref, storagePath) async {
  if (storagePath.trim().isEmpty) return null;
  final storageService = ref.read(storageServiceProvider);
  return storageService.getSignedAnnouncementPhotoUrl(storagePath);
});

class StorageService {
  final SupabaseClient? _client;
  final Ref _ref;

  // In-memory demo photo cache for offline interactive preview and testing
  static final Map<String, Uint8List> _demoImageCache = {};

  static Uint8List? getCachedDemoBytes(String path) => _demoImageCache[path];

  static void clearDemoCache() => _demoImageCache.clear();

  StorageService(this._client, this._ref);

  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  // ---------------------------------------------------------------------------
  // 1. IMAGE FILE VALIDATION (Extension, Size, and Byte Inspection)
  // ---------------------------------------------------------------------------
  /// Validates image file format, size, and genuine byte magic numbers:
  ImageValidationResult validateImageFile({
    required String fileName,
    required int fileSizeBytes,
    Uint8List? rawBytes,
  }) {
    // 1. Extract and check extension
    final extension = fileName.split('.').last.toLowerCase();
    if (!AppConstants.allowedPhotoExtensions.contains(extension)) {
      return const ImageValidationResult.failure(
        'Only JPG, PNG, and WebP photos are supported. (କେବଳ JPG, PNG କିମ୍ବା WebP ଫଟୋ ଅନୁମୋଦିତ)',
      );
    }

    // 2. Reject files larger than 2 MB
    if (fileSizeBytes > AppConstants.maxPhotoFileSizeBytes) {
      final sizeMb = (fileSizeBytes / (1024 * 1024)).toStringAsFixed(1);
      return ImageValidationResult.failure(
        'Photo is too large ($sizeMb MB). Maximum allowed size is 2 MB. (ଫଟୋ ସାଇଜ୍ ୨ MB ରୁ କମ୍ ହେବା ଆବଶ୍ୟକ)',
      );
    }

    // 3. Byte-level magic verification (guards against spoofed extensions, e.g. .exe or .txt renamed to .jpg)
    if (rawBytes != null && rawBytes.isNotEmpty) {
      if (!isSupportedImageBytes(rawBytes)) {
        return const ImageValidationResult.failure(
          'Corrupted or spoofed image: File bytes do not match valid JPEG, PNG, or WebP image data.',
        );
      }
    }

    return ImageValidationResult.success(extension);
  }

  // ---------------------------------------------------------------------------
  // 2. IMAGE PICKER INTEGRATION
  // ---------------------------------------------------------------------------
  /// Picks an image from camera or gallery
  Future<XFile?> pickImage({required ImageSource source}) {
    final picker = ImagePicker();
    return picker.pickImage(
      source: source,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 90,
    );
  }

  // ---------------------------------------------------------------------------
  // 3. IMAGE COMPRESSION & METADATA STRIPPING (Max 500 KB, Max 1280px)
  // ---------------------------------------------------------------------------
  /// Compresses and resizes an image off the UI thread, stripping EXIF/location metadata:
  Future<CompressedImageResult> compressImage({
    required Uint8List rawBytes,
    required String originalExtension,
  }) async {
    return compute(_compressImageWorker, {
      'rawBytes': rawBytes,
      'originalExtension': originalExtension,
      'maxDimension': AppConstants.maxPhotoDimensionPixels,
      'targetSizeBytes': AppConstants.targetCompressedPhotoBytes,
    });
  }

  /// Ensures any image larger than `targetCompressedPhotoBytes` is compressed
  /// (max 1280px dimension, ~300 KB) before upload.
  Future<({Uint8List bytes, String ext})> _ensureCompressed(
    Uint8List imageBytes,
    String extension,
  ) async {
    if (imageBytes.lengthInBytes <= AppConstants.targetCompressedPhotoBytes) {
      return (bytes: imageBytes, ext: extension);
    }
    try {
      final compressed = await compressImage(
        rawBytes: imageBytes,
        originalExtension: extension,
      );
      return (bytes: compressed.bytes, ext: compressed.extension);
    } catch (_) {
      return (bytes: imageBytes, ext: extension);
    }
  }

  // ---------------------------------------------------------------------------
  // 4. UPLOAD TO PRIVATE FIELD PRACHAR STORAGE
  // ---------------------------------------------------------------------------
  /// Uploads a compressed photo to the private `prachar-photos` bucket:
  /// Target path format: `<author_id>/<report_id>/photo_<slotIndex>_<timestamp>.<ext>`
  Future<String> uploadPracharPhoto({
    required String reportId,
    required int slotIndex,
    required Uint8List imageBytes,
    required String extension,
  }) async {
    if (reportId.trim().isEmpty) {
      throw const DatabaseFailure('Cannot upload photos without a valid Prachar Report ID.');
    }

    final currentUser = await _ref.read(currentUserProfileProvider.future);
    final authorId = currentUser?.id ?? '';

    if (authorId.isEmpty) {
      throw const AuthFailure('You must be signed in to upload report photos.');
    }

    // Demo Mode Handling
    if (_isDemoMode || _client == null) {
      AppLogger.info('Demo Mode: Simulating photo upload for slot $slotIndex', 'StorageService');
      final path = '$authorId/$reportId/demo_photo_${slotIndex}_${DateTime.now().millisecondsSinceEpoch}.$extension';
      _demoImageCache[path] = imageBytes;
      return path;
    }

    // Live Supabase Storage Upload
    try {
      final prepared = await _ensureCompressed(imageBytes, extension);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storagePath = '$authorId/$reportId/photo_${slotIndex}_$timestamp.${prepared.ext}';
      final mimeType = prepared.ext == 'png' ? 'image/png' : (prepared.ext == 'webp' ? 'image/webp' : 'image/jpeg');

      AppLogger.info('Uploading photo to private bucket path: $storagePath', 'StorageService');

      await _client.storage.from(AppConstants.pracharPhotosBucket).uploadBinary(
            storagePath,
            prepared.bytes,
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
  // 5. UPLOAD TO PRIVATE PROFILE PHOTO STORAGE (Pre-Pilot Part B)
  // ---------------------------------------------------------------------------
  /// Uploads a profile photo to private `profile-photos` bucket under `{user_id}/avatar.{ext}`:
  Future<String> uploadProfilePhoto({
    required Uint8List imageBytes,
    required String extension,
  }) async {
    final currentUser = await _ref.read(currentUserProfileProvider.future);
    final userId = currentUser?.id ?? '';

    if (userId.isEmpty) {
      throw const AuthFailure('You must be signed in to upload a profile photo.');
    }

    final ext = (extension == 'png' || extension == 'webp') ? extension : 'jpg';
    final storagePath = '$userId/avatar.$ext';
    final mimeType = ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg');

    // 1. Demo Mode Handling
    if (_isDemoMode || _client == null) {
      AppLogger.info('Demo Mode: Simulating profile photo upload for $userId', 'StorageService');
      _demoImageCache[storagePath] = imageBytes;
      _ref.read(demoPeopleProvider.notifier).updatePhoto(userId, storagePath);
      _ref.invalidate(currentUserProfileProvider);
      return storagePath;
    }

    // 2. Live Supabase Storage Upload
    try {
      AppLogger.info('Uploading profile photo to private path: $storagePath', 'StorageService');

      await _client.storage.from(AppConstants.profilePhotosBucket).uploadBinary(
            storagePath,
            imageBytes,
            fileOptions: FileOptions(
              contentType: mimeType,
              upsert: true,
            ),
          );

      // Call secure update_my_profile_photo RPC to update profiles table
      try {
        await _client.rpc<dynamic>('update_my_profile_photo', params: {
          'p_photo_path': storagePath,
        });
      } catch (rpcErr) {
        AppLogger.info('RPC update_my_profile_photo fallback: $rpcErr', 'StorageService');
        await _client.from('profiles').update({
          'photo_path': storagePath,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', userId);
      }

      _ref.invalidate(currentUserProfileProvider);
      _ref.invalidate(signedProfilePhotoUrlProvider(storagePath));
      return storagePath;
    } on StorageException catch (e) {
      AppLogger.error('Supabase StorageException during profile photo upload', e, null, 'StorageService');
      throw DatabaseFailure(
        e.statusCode == '403'
            ? 'Storage access denied: You can only upload your own profile photo.'
            : (e.message.isNotEmpty ? e.message : 'Profile photo upload failed. Please check connection.'),
        code: e.statusCode,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error uploading profile photo', e, stack, 'StorageService');
      throw const DatabaseFailure('Failed to upload profile photo. Please try again.');
    }
  }

  // ---------------------------------------------------------------------------
  // 6. DELETE PROFILE PHOTO
  // ---------------------------------------------------------------------------
  /// Deletes profile photo from storage and clears profiles.photo_path:
  Future<void> deleteProfilePhoto() async {
    final currentUser = await _ref.read(currentUserProfileProvider.future);
    final userId = currentUser?.id ?? '';
    final existingPath = currentUser?.photoPath;

    if (userId.isEmpty) {
      throw const AuthFailure('You must be signed in to remove your profile photo.');
    }

    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      AppLogger.info('Demo Mode: Simulating profile photo deletion for $userId', 'StorageService');
      if (existingPath != null) {
        _demoImageCache.remove(existingPath);
      }
      _ref.read(demoPeopleProvider.notifier).updatePhoto(userId, null);
      _ref.invalidate(currentUserProfileProvider);
      return;
    }

    // 2. Live Supabase Storage Delete
    try {
      if (existingPath != null && existingPath.isNotEmpty) {
        AppLogger.info('Deleting profile photo from storage: $existingPath', 'StorageService');
        await _client.storage.from(AppConstants.profilePhotosBucket).remove([existingPath]);
      }

      try {
        await _client.rpc<dynamic>('update_my_profile_photo', params: {
          'p_photo_path': null,
        });
      } catch (rpcErr) {
        AppLogger.info('RPC update_my_profile_photo null fallback: $rpcErr', 'StorageService');
        await _client.from('profiles').update({
          'photo_path': null,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', userId);
      }

      _ref.invalidate(currentUserProfileProvider);
      if (existingPath != null) {
        _ref.invalidate(signedProfilePhotoUrlProvider(existingPath));
      }
    } on StorageException catch (e) {
      AppLogger.error('StorageException deleting profile photo $existingPath', e, null, 'StorageService');
    } catch (e, stack) {
      AppLogger.error('Error deleting profile photo $existingPath', e, stack, 'StorageService');
      throw const DatabaseFailure('Failed to remove profile photo.');
    }
  }

  // ---------------------------------------------------------------------------
  // 7. TIME-LIMITED SIGNED URL GENERATION
  // ---------------------------------------------------------------------------
  /// Generates a temporary 1-hour signed URL for viewing a private field photo:
  Future<String?> getSignedPhotoUrl(
    String storagePath, {
    int expiresInSeconds = AppConstants.photoSignedUrlDurationSeconds,
  }) async {
    if (storagePath.trim().isEmpty) return null;

    if (storagePath.startsWith('http://') || storagePath.startsWith('https://')) {
      return storagePath;
    }

    if (_isDemoMode || _client == null) {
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

  /// Generates a temporary 1-hour signed URL for viewing a profile photo:
  Future<String?> getSignedProfilePhotoUrl(
    String storagePath, {
    int expiresInSeconds = AppConstants.photoSignedUrlDurationSeconds,
  }) async {
    if (storagePath.trim().isEmpty) return null;

    if (storagePath.startsWith('http://') || storagePath.startsWith('https://')) {
      return storagePath;
    }

    if (_isDemoMode || _client == null) {
      return null;
    }

    try {
      final signedUrl = await _client.storage
          .from(AppConstants.profilePhotosBucket)
          .createSignedUrl(storagePath, expiresInSeconds);

      return signedUrl;
    } on StorageException catch (e) {
      AppLogger.error('StorageException creating signed profile photo URL for $storagePath', e, null, 'StorageService');
      return null;
    } catch (e, stack) {
      AppLogger.error('Error creating signed profile photo URL for $storagePath', e, stack, 'StorageService');
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // 8. DELETE FIELD PRACHAR PHOTO
  // ---------------------------------------------------------------------------
  Future<void> deletePracharPhoto(String storagePath) async {
    if (storagePath.trim().isEmpty) return;

    if (_isDemoMode || _client == null) {
      AppLogger.info('Demo Mode: Simulating photo deletion for $storagePath', 'StorageService');
      _demoImageCache.remove(storagePath);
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

  // ---------------------------------------------------------------------------
  // 9. UPLOAD & SIGNED URL FOR CENTER PHOTOS (Pre-Pilot Part C)
  // ---------------------------------------------------------------------------
  /// Uploads a center photo to private `center-photos` bucket under `{center_id}/{uuid}.{ext}`:
  Future<String> uploadCenterPhoto({
    required String centerId,
    required Uint8List imageBytes,
    required String extension,
  }) async {
    if (centerId.trim().isEmpty) {
      throw const DatabaseFailure('Center ID is required to upload center photos.');
    }

    final ext = (extension == 'png' || extension == 'webp') ? extension : 'jpg';
    final uuid = generateUuidV4();
    final storagePath = '$centerId/$uuid.$ext';

    if (_isDemoMode || _client == null) {
      AppLogger.info('Demo Mode: Simulating center photo upload: $storagePath', 'StorageService');
      _demoImageCache[storagePath] = imageBytes;
      return storagePath;
    }

    try {
      final prepared = await _ensureCompressed(imageBytes, ext);
      final finalPath = '$centerId/$uuid.${prepared.ext}';
      final finalMime = prepared.ext == 'png' ? 'image/png' : (prepared.ext == 'webp' ? 'image/webp' : 'image/jpeg');
      AppLogger.info('Uploading center photo to private bucket: $finalPath', 'StorageService');
      await _client.storage.from(AppConstants.centerPhotosBucket).uploadBinary(
            finalPath,
            prepared.bytes,
            fileOptions: FileOptions(
              contentType: finalMime,
              upsert: true,
            ),
          );
      return finalPath;
    } on StorageException catch (e) {
      AppLogger.error('StorageException uploading center photo', e, null, 'StorageService');
      throw DatabaseFailure(
        e.statusCode == '403'
            ? 'Storage access denied: You do not have permission to upload photos for this center.'
            : (e.message.isNotEmpty ? e.message : 'Center photo upload failed.'),
        code: e.statusCode,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error uploading center photo', e, stack, 'StorageService');
      throw const DatabaseFailure('Failed to upload center photo. Please try again.');
    }
  }

  /// Generates a temporary signed URL for viewing a center photo:
  Future<String?> getSignedCenterPhotoUrl(
    String storagePath, {
    int expiresInSeconds = AppConstants.photoSignedUrlDurationSeconds,
  }) async {
    if (storagePath.trim().isEmpty) return null;
    if (storagePath.startsWith('http://') || storagePath.startsWith('https://')) {
      return storagePath;
    }
    if (_isDemoMode || _client == null) {
      return null;
    }
    try {
      return await _client.storage
          .from(AppConstants.centerPhotosBucket)
          .createSignedUrl(storagePath, expiresInSeconds);
    } catch (e) {
      AppLogger.error('Error creating signed center photo URL for $storagePath', e, null, 'StorageService');
      return null;
    }
  }

  /// Deletes a center photo from the storage bucket:
  Future<void> deleteCenterPhotoFromStorage(String storagePath) async {
    if (storagePath.trim().isEmpty) return;
    if (_isDemoMode || _client == null) {
      _demoImageCache.remove(storagePath);
      return;
    }
    try {
      await _client.storage.from(AppConstants.centerPhotosBucket).remove([storagePath]);
    } catch (e) {
      AppLogger.error('Error deleting center photo $storagePath from storage', e, null, 'StorageService');
    }
  }

  // ---------------------------------------------------------------------------
  // 10. UPLOAD & SIGNED URL FOR EVENT PHOTOS (Pre-Pilot Part C)
  // ---------------------------------------------------------------------------
  /// Uploads an event photo to private `event-photos` bucket under `{event_id}/{uuid}.{ext}`:
  Future<String> uploadEventPhoto({
    required String eventId,
    required Uint8List imageBytes,
    required String extension,
  }) async {
    if (eventId.trim().isEmpty) {
      throw const DatabaseFailure('Event ID is required to upload event photos.');
    }

    final ext = (extension == 'png' || extension == 'webp') ? extension : 'jpg';
    final uuid = generateUuidV4();
    final storagePath = '$eventId/$uuid.$ext';

    if (_isDemoMode || _client == null) {
      AppLogger.info('Demo Mode: Simulating event photo upload: $storagePath', 'StorageService');
      _demoImageCache[storagePath] = imageBytes;
      return storagePath;
    }

    try {
      final prepared = await _ensureCompressed(imageBytes, ext);
      final finalPath = '$eventId/$uuid.${prepared.ext}';
      final finalMime = prepared.ext == 'png' ? 'image/png' : (prepared.ext == 'webp' ? 'image/webp' : 'image/jpeg');
      AppLogger.info('Uploading event photo to private bucket: $finalPath', 'StorageService');
      await _client.storage.from(AppConstants.eventPhotosBucket).uploadBinary(
            finalPath,
            prepared.bytes,
            fileOptions: FileOptions(
              contentType: finalMime,
              upsert: true,
            ),
          );
      return finalPath;
    } on StorageException catch (e) {
      AppLogger.error('StorageException uploading event photo', e, null, 'StorageService');
      throw DatabaseFailure(
        e.statusCode == '403'
            ? 'Storage access denied: You do not have permission to upload photos for this event.'
            : (e.message.isNotEmpty ? e.message : 'Event photo upload failed.'),
        code: e.statusCode,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error uploading event photo', e, stack, 'StorageService');
      throw const DatabaseFailure('Failed to upload event photo. Please try again.');
    }
  }

  /// Generates a temporary signed URL for viewing an event photo:
  Future<String?> getSignedEventPhotoUrl(
    String storagePath, {
    int expiresInSeconds = AppConstants.photoSignedUrlDurationSeconds,
  }) async {
    if (storagePath.trim().isEmpty) return null;
    if (storagePath.startsWith('http://') || storagePath.startsWith('https://')) {
      return storagePath;
    }
    if (_isDemoMode || _client == null) {
      return null;
    }
    try {
      return await _client.storage
          .from(AppConstants.eventPhotosBucket)
          .createSignedUrl(storagePath, expiresInSeconds);
    } catch (e) {
      AppLogger.error('Error creating signed event photo URL for $storagePath', e, null, 'StorageService');
      return null;
    }
  }

  /// Deletes an event photo from the storage bucket:
  Future<void> deleteEventPhotoFromStorage(String storagePath) async {
    if (storagePath.trim().isEmpty) return;
    if (_isDemoMode || _client == null) {
      _demoImageCache.remove(storagePath);
      return;
    }
    try {
      await _client.storage.from(AppConstants.eventPhotosBucket).remove([storagePath]);
    } catch (e) {
      AppLogger.error('Error deleting event photo $storagePath from storage', e, null, 'StorageService');
    }
  }

  // ---------------------------------------------------------------------------
  // 11. UPLOAD & SIGNED URL FOR ANNOUNCEMENT FLYER PHOTOS
  // ---------------------------------------------------------------------------
  Future<String> uploadAnnouncementPhoto({
    required Uint8List imageBytes,
    required String extension,
  }) async {
    final currentUser = await _ref.read(currentUserProfileProvider.future);
    final authorId = currentUser?.id ?? '';
    if (authorId.isEmpty) {
      throw const AuthFailure('You must be signed in to upload announcement flyers.');
    }

    final ext = (extension == 'png' || extension == 'webp') ? extension : 'jpg';
    final uuid = generateUuidV4();

    if (_isDemoMode || _client == null) {
      final path = '$authorId/$uuid.$ext';
      _demoImageCache[path] = imageBytes;
      return path;
    }

    try {
      final prepared = await _ensureCompressed(imageBytes, ext);
      final storagePath = '$authorId/$uuid.${prepared.ext}';
      final mimeType =
          prepared.ext == 'png' ? 'image/png' : (prepared.ext == 'webp' ? 'image/webp' : 'image/jpeg');

      await _client.storage.from(AppConstants.announcementPhotosBucket).uploadBinary(
            storagePath,
            prepared.bytes,
            fileOptions: FileOptions(contentType: mimeType, upsert: true),
          );
      return storagePath;
    } on StorageException catch (e) {
      throw DatabaseFailure(
        e.statusCode == '403'
            ? 'Storage access denied: Only State Admins and District Leads can upload announcement flyers.'
            : (e.message.isNotEmpty ? e.message : 'Announcement flyer upload failed.'),
        code: e.statusCode,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error uploading announcement flyer', e, stack, 'StorageService');
      throw const DatabaseFailure('Failed to upload announcement flyer. Please try again.');
    }
  }

  Future<String?> getSignedAnnouncementPhotoUrl(
    String storagePath, {
    int expiresInSeconds = AppConstants.photoSignedUrlDurationSeconds,
  }) async {
    if (storagePath.trim().isEmpty) return null;
    if (storagePath.startsWith('http://') || storagePath.startsWith('https://')) {
      return storagePath;
    }
    if (_isDemoMode || _client == null) return null;
    try {
      return await _client.storage
          .from(AppConstants.announcementPhotosBucket)
          .createSignedUrl(storagePath, expiresInSeconds);
    } catch (e) {
      AppLogger.error('Error creating signed announcement photo URL for $storagePath', e, null, 'StorageService');
      return null;
    }
  }

  Future<void> deleteAnnouncementPhotoFromStorage(String storagePath) async {
    if (storagePath.trim().isEmpty) return;
    if (_isDemoMode || _client == null) {
      _demoImageCache.remove(storagePath);
      return;
    }
    try {
      await _client.storage.from(AppConstants.announcementPhotosBucket).remove([storagePath]);
    } catch (e) {
      AppLogger.error('Error deleting announcement photo $storagePath from storage', e, null, 'StorageService');
    }
  }
}

// -----------------------------------------------------------------------------
// WORKER FUNCTION RUN BY compute() (Background thread image compression & EXIF stripping)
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

  // 2. Strip EXIF & Geolocation Metadata
  try {
    decoded.exif.clear();
  } catch (_) {
    // Ignore if exif is absent
  }

  // 3. Resize if either width or height exceeds maximum dimension (1280px)
  if (decoded.width > maxDim || decoded.height > maxDim) {
    if (decoded.width >= decoded.height) {
      decoded = img.copyResize(decoded, width: maxDim);
    } else {
      decoded = img.copyResize(decoded, height: maxDim);
    }
  }

  // 4. Compress: Convert to clean, optimized JPEG with quality 80
  int quality = AppConstants.defaultPhotoQuality;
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


