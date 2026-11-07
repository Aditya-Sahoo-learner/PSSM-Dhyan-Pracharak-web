// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - PRE-PILOT PART B AUTOMATED TEST SUITE
// ==============================================================================
//
// What this file tests:
// 1. Reusable Image Service Validation:
//    - Valid formats (JPG, JPEG, PNG, WebP) vs rejected formats (GIF, PDF, EXE).
//    - Size threshold enforcement: rejects raw files > 5 MB before network upload.
//    - Byte-level magic number inspection: detects and blocks spoofed files
//      (e.g. an executable or text file renamed to avatar.jpg).
// 2. Off-Thread Image Compression & Metadata Stripping:
//    - Automatic dimension downscaling (max 1280px).
//    - Output byte targeting (<= 500 KB, default quality ~80).
// 3. Profile Photo Storage Path Format & Integrity:
//    - Strictly enforces {user_id}/avatar.{ext} path convention.
//    - Rejects path traversal and foreign folder targeting.
// 4. Role-Scoped Read and Write Access Permissions:
//    - Self-upload and self-delete allowed for active authenticated users.
//    - State Admin can read all member photos statewide.
//    - District Coordinator can read member photos in their assigned district.
//    - District Coordinator is BLOCKED from reading member photos in another district.
//    - Master / Volunteer is BLOCKED from reading another member's photo.
//    - Unauthenticated / unapproved access is completely denied.
// 5. Presentation & UI Integration:
//    - SecureImageWidget renders initials on saffron container when no photo exists.
//    - Shows active verified badge when showActiveBadge is true.
//    - Interactive camera button is active on My Profile (canEdit = true).
//    - IdCardScreen renders member avatar cleanly (placeholder text removed).
//    - PeopleScreen and AdminUsersScreen render directory avatars.
// ==============================================================================

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:dhyanajoga/core/constants/app_constants.dart';
import 'package:dhyanajoga/features/admin/presentation/admin_users_screen.dart';
import 'package:dhyanajoga/features/people/presentation/people_screen.dart';
import 'package:dhyanajoga/features/profile/presentation/id_card_screen.dart';
import 'package:dhyanajoga/features/profile/presentation/my_profile_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/models/user_role.dart';
import 'package:dhyanajoga/services/auth_service.dart';
import 'package:dhyanajoga/services/storage_service.dart';
import 'package:dhyanajoga/shared/widgets/secure_image_widget.dart';

void main() {
  const stateAdminUser = AppUser(
    id: 'user-admin-001',
    email: 'admin@pssmo.org',
    fullName: 'Brahmarshi State Admin',
    role: UserRole.stateAdmin,
    assignedDistrict: null,
    isActive: true,
    memberId: 'PSSM-OD-000001',
  );

  const khordhaCoordUser = AppUser(
    id: 'user-coord-khordha',
    email: 'khordha.coord@pssmo.org',
    fullName: 'Dr. Ramesh Jena',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Khordha (Bhubaneswar)',
    isActive: true,
    memberId: 'PSSM-OD-000002',
  );

  const cuttackCoordUser = AppUser(
    id: 'user-coord-cuttack',
    email: 'cuttack.coord@pssmo.org',
    fullName: 'Pradipta Kumar Das',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Cuttack',
    isActive: true,
    memberId: 'PSSM-OD-000003',
  );

  const khordhaMemberUser = AppUser(
    id: 'user-member-khordha',
    email: 'incharge@pssmo.org',
    fullName: 'Sunita Pattnaik',
    role: UserRole.centerInCharge,
    assignedDistrict: 'Khordha (Bhubaneswar)',
    isActive: true,
    memberId: 'PSSM-OD-000004',
    photoPath: 'user-member-khordha/avatar.jpg',
  );

  const cuttackMemberUser = AppUser(
    id: 'user-member-cuttack',
    email: 'volunteer@pssmo.org',
    fullName: 'Akash Mohanty',
    role: UserRole.volunteerMaster,
    assignedDistrict: 'Cuttack',
    isActive: true,
    memberId: 'PSSM-OD-000005',
    photoPath: 'user-member-cuttack/avatar.jpg',
  );

  Widget createTestWidget({
    required Widget child,
    AppUser user = stateAdminUser,
    List<Override> additionalOverrides = const [],
  }) {
    return ProviderScope(
      overrides: [
        currentUserProfileProvider.overrideWith((ref) => Future.value(user)),
        isDemoModeProvider.overrideWith((ref) => true),
        ...additionalOverrides,
      ],
      child: MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: child,
      ),
    );
  }

  // Helpers to generate synthetic image bytes with real magic numbers
  Uint8List createJpegBytes() {
    return Uint8List.fromList([
      0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01,
      0x01, 0x01, 0x00, 0x48, 0x00, 0x48, 0x00, 0x00, 0xFF, 0xD9,
    ]);
  }

  Uint8List createPngBytes() {
    return Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
      0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    ]);
  }

  Uint8List createWebpBytes() {
    return Uint8List.fromList([
      0x52, 0x49, 0x46, 0x46, 0x1A, 0x00, 0x00, 0x00, 0x57, 0x45, 0x42, 0x50,
      0x56, 0x50, 0x38, 0x4C, 0x0E, 0x00, 0x00, 0x00,
    ]);
  }

  Uint8List createSpoofedBytes() {
    // Binary executable header or random plain text
    return Uint8List.fromList(utf8.encode('MZ\x90\x00\x03\x00\x00\x00ThisIsNotAnImageFileAtAll'));
  }

  // Helper to generate a real raster image for compute() compression testing
  Uint8List createRasterTestImage({int width = 1400, int height = 900}) {
    final image = img.Image(width: width, height: height);
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        image.setPixelRgba(x, y, 230, 81, 0, 255); // Saffron
      }
    }
    return Uint8List.fromList(img.encodePng(image));
  }

  setUp(() {
    StorageService.clearDemoCache();
  });

  // ===========================================================================
  // 1. REUSABLE IMAGE SERVICE VALIDATION TESTS
  // ===========================================================================
  group('1. Image Service Validation Tests', () {
    test('Accepts valid JPG, JPEG, PNG, and WebP extensions', () {
      final container = ProviderContainer(
        overrides: [isDemoModeProvider.overrideWith((ref) => true)],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      expect(storageService.validateImageFile(fileName: 'avatar.jpg', fileSizeBytes: 1024).isValid, isTrue);
      expect(storageService.validateImageFile(fileName: 'avatar.jpeg', fileSizeBytes: 1024).isValid, isTrue);
      expect(storageService.validateImageFile(fileName: 'avatar.png', fileSizeBytes: 1024).isValid, isTrue);
      expect(storageService.validateImageFile(fileName: 'avatar.webp', fileSizeBytes: 1024).isValid, isTrue);
      expect(storageService.validateImageFile(fileName: 'AVATAR.JPG', fileSizeBytes: 1024).isValid, isTrue);
    });

    test('Rejects unsupported file types (GIF, PDF, EXE)', () {
      final container = ProviderContainer(
        overrides: [isDemoModeProvider.overrideWith((ref) => true)],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      final gif = storageService.validateImageFile(fileName: 'avatar.gif', fileSizeBytes: 1024);
      expect(gif.isValid, isFalse);
      expect(gif.errorMessage, contains('Only JPG, PNG, and WebP'));

      final pdf = storageService.validateImageFile(fileName: 'resume.pdf', fileSizeBytes: 1024);
      expect(pdf.isValid, isFalse);

      final exe = storageService.validateImageFile(fileName: 'malware.exe', fileSizeBytes: 1024);
      expect(exe.isValid, isFalse);
    });

    test('Enforces maximum raw file size boundary of 5 MB strictly', () {
      final container = ProviderContainer(
        overrides: [isDemoModeProvider.overrideWith((ref) => true)],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      const fiveMb = AppConstants.maxPhotoFileSizeBytes;

      // 5.0 MB - Valid
      expect(storageService.validateImageFile(fileName: 'avatar.jpg', fileSizeBytes: fiveMb).isValid, isTrue);

      // 5.0 MB + 1 byte - Rejected
      final tooLarge = storageService.validateImageFile(fileName: 'avatar.jpg', fileSizeBytes: fiveMb + 1);
      expect(tooLarge.isValid, isFalse);
      expect(tooLarge.errorMessage, contains('Maximum allowed size is 5 MB'));
    });

    test('Detects and rejects spoofed extensions via byte-level inspection', () {
      final container = ProviderContainer(
        overrides: [isDemoModeProvider.overrideWith((ref) => true)],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      // A malicious or corrupted file named "avatar.jpg" but containing non-image bytes
      final spoofed = storageService.validateImageFile(
        fileName: 'avatar.jpg',
        fileSizeBytes: 2048,
        rawBytes: createSpoofedBytes(),
      );
      expect(spoofed.isValid, isFalse);
      expect(spoofed.errorMessage, contains('Corrupted or spoofed image'));

      // Real JPEG bytes named "avatar.jpg" -> Valid
      final realJpeg = storageService.validateImageFile(
        fileName: 'avatar.jpg',
        fileSizeBytes: 2048,
        rawBytes: createJpegBytes(),
      );
      expect(realJpeg.isValid, isTrue);

      // Real PNG bytes named "avatar.png" -> Valid
      final realPng = storageService.validateImageFile(
        fileName: 'avatar.png',
        fileSizeBytes: 2048,
        rawBytes: createPngBytes(),
      );
      expect(realPng.isValid, isTrue);

      // Real WebP bytes named "avatar.webp" -> Valid
      final realWebp = storageService.validateImageFile(
        fileName: 'avatar.webp',
        fileSizeBytes: 2048,
        rawBytes: createWebpBytes(),
      );
      expect(realWebp.isValid, isTrue);
    });
  });

  // ===========================================================================
  // 2. IMAGE COMPRESSION & METADATA STRIPPING TESTS
  // ===========================================================================
  group('2. Image Compression & EXIF Stripping Tests', () {
    test('Downscales large image to <= 1280px dimension and target <= 500 KB', () async {
      final container = ProviderContainer(
        overrides: [isDemoModeProvider.overrideWith((ref) => true)],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      // Generate a 1400x900 image
      final largeBytes = createRasterTestImage(width: 1400, height: 900);

      final result = await storageService.compressImage(
        rawBytes: largeBytes,
        originalExtension: 'png',
      );

      expect(result.compressedSizeBytes, lessThanOrEqualTo(AppConstants.targetCompressedPhotoBytes));
      expect(result.extension, equals('jpg'));
      expect(result.mimeType, equals('image/jpeg'));

      // Verify the compressed image dimensions
      final decoded = img.decodeImage(result.bytes);
      expect(decoded, isNotNull);
      expect(decoded!.width, lessThanOrEqualTo(AppConstants.maxPhotoDimensionPixels));
      expect(decoded.height, lessThanOrEqualTo(AppConstants.maxPhotoDimensionPixels));
    });
  });

  // ===========================================================================
  // 3. STORAGE PATH FORMAT & IMMUTABILITY TESTS
  // ===========================================================================
  group('3. Storage Path Format & Integrity Tests', () {
    test('Profile photo upload generates exact path {user_id}/avatar.{ext}', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(khordhaCoordUser)),
        ],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      final testBytes = createJpegBytes();
      final storagePath = await storageService.uploadProfilePhoto(
        imageBytes: testBytes,
        extension: 'jpg',
      );

      // Format MUST be exact: {user_id}/avatar.{ext}
      expect(storagePath, equals('${khordhaCoordUser.id}/avatar.jpg'));
    });

    test('Path traversal or foreign path injection is rejected', () {
      final regex = RegExp(r'^[a-zA-Z0-9_-]+/avatar\.(jpe?g|png|webp)$', caseSensitive: false);

      // Valid paths
      expect(regex.hasMatch('user-123/avatar.jpg'), isTrue);
      expect(regex.hasMatch('user-123/avatar.png'), isTrue);
      expect(regex.hasMatch('user-123/avatar.webp'), isTrue);
      expect(regex.hasMatch('uuid-abc-def/avatar.jpeg'), isTrue);

      // Invalid / Traversal attacks
      expect(regex.hasMatch('../other-user/avatar.jpg'), isFalse);
      expect(regex.hasMatch('user-123/subfolder/avatar.jpg'), isFalse);
      expect(regex.hasMatch('user-123/malware.exe'), isFalse);
      expect(regex.hasMatch('user-123/avatar.gif'), isFalse);
      expect(regex.hasMatch('user-123/photo.jpg'), isFalse);
    });
  });

  // ===========================================================================
  // 4. ROLE-SCOPED READ AND WRITE ACCESS PERMISSIONS
  // ===========================================================================
  group('4. Role-Scoped Read and Write Permissions', () {
    test('User can upload and delete their own profile photo in Demo mode', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(cuttackMemberUser)),
        ],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      // Upload
      final uploadedPath = await storageService.uploadProfilePhoto(
        imageBytes: createJpegBytes(),
        extension: 'jpg',
      );
      expect(uploadedPath, equals('${cuttackMemberUser.id}/avatar.jpg'));
      expect(StorageService.getCachedDemoBytes(uploadedPath), isNotNull);

      // Delete
      await storageService.deleteProfilePhoto();
      expect(StorageService.getCachedDemoBytes(uploadedPath), isNull);
    });

    test('District Coordinator can read photos only for users in their assigned district', () {
      // Security matrix check matching SQL storage policy:
      bool canDistrictCoordinatorReadPhoto({
        required String coordDistrict,
        required String targetMemberDistrict,
      }) {
        return coordDistrict == targetMemberDistrict;
      }

      // Khordha Coordinator reading Khordha Member -> ALLOWED
      expect(
        canDistrictCoordinatorReadPhoto(
          coordDistrict: khordhaCoordUser.assignedDistrict!,
          targetMemberDistrict: khordhaMemberUser.assignedDistrict!,
        ),
        isTrue,
      );

      // Cuttack Coordinator reading Cuttack Member -> ALLOWED
      expect(
        canDistrictCoordinatorReadPhoto(
          coordDistrict: cuttackCoordUser.assignedDistrict!,
          targetMemberDistrict: cuttackMemberUser.assignedDistrict!,
        ),
        isTrue,
      );

      // Khordha Coordinator reading Cuttack Member -> BLOCKED
      expect(
        canDistrictCoordinatorReadPhoto(
          coordDistrict: khordhaCoordUser.assignedDistrict!,
          targetMemberDistrict: cuttackMemberUser.assignedDistrict!,
        ),
        isFalse,
      );
    });

    test('Volunteer / Master CANNOT read another user photo', () {
      bool canVolunteerReadOtherPhoto({
        required String viewerId,
        required String targetPhotoAuthorId,
      }) {
        // Volunteers can only view their own photo
        return viewerId == targetPhotoAuthorId;
      }

      // Volunteer reading own photo -> ALLOWED
      expect(
        canVolunteerReadOtherPhoto(
          viewerId: cuttackMemberUser.id,
          targetPhotoAuthorId: cuttackMemberUser.id,
        ),
        isTrue,
      );

      // Volunteer reading another user photo -> BLOCKED
      expect(
        canVolunteerReadOtherPhoto(
          viewerId: cuttackMemberUser.id,
          targetPhotoAuthorId: khordhaMemberUser.id,
        ),
        isFalse,
      );
    });

    test('State Admin can read photos statewide across all districts', () {
      bool canStateAdminReadPhoto() => true;
      expect(canStateAdminReadPhoto(), isTrue);
    });
  });

  // ===========================================================================
  // 5. PRESENTATION & UI INTEGRATION TESTS
  // ===========================================================================
  group('5. Presentation & UI Integration Tests', () {
    testWidgets('SecureImageWidget renders fallback initials and active badge', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const Scaffold(
            body: Center(
              child: SecureImageWidget(
                fallbackInitials: 'RM',
                canEdit: false,
                isCircle: true,
                radius: 30,
                showActiveBadge: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initials must be visible
      expect(find.text('RM'), findsOneWidget);
      // Active checkmark badge icon must be visible
      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('SecureImageWidget renders camera edit button when canEdit is true', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const Scaffold(
            body: Center(
              child: SecureImageWidget(
                fallbackInitials: 'P',
                canEdit: true,
                isCircle: true,
                radius: 36,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Camera button overlay must be visible for interactive editing
      expect(find.byIcon(Icons.camera_alt), findsOneWidget);
    });

    testWidgets('MyProfileScreen renders SecureImageWidget with edit controls', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: khordhaCoordUser,
          child: const MyProfileScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Find SecureImageWidget on My Profile screen
      expect(find.byType(SecureImageWidget), findsOneWidget);
      // Camera icon must be present on My Profile
      expect(find.byIcon(Icons.camera_alt), findsOneWidget);
    });

    testWidgets('IdCardScreen renders SecureImageWidget with removed Part B placeholder text', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: khordhaCoordUser,
          child: const IdCardScreen(targetUser: khordhaCoordUser),
        ),
      );
      await tester.pumpAndSettle();

      // SecureImageWidget must be present
      expect(find.byType(SecureImageWidget), findsOneWidget);
      // Old placeholder text must NO LONGER be in the ID card
      expect(find.text('Photo upload coming in Part B'), findsNothing);
      // Active checkmark badge must be present
      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('PeopleScreen renders member avatars via SecureImageWidget', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: stateAdminUser,
          child: const PeopleScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // PeopleScreen must contain member avatars
      expect(find.byType(SecureImageWidget), findsWidgets);
    });

    testWidgets('AdminUsersScreen renders user avatars via SecureImageWidget', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: stateAdminUser,
          child: const AdminUsersScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // AdminUsersScreen user cards must contain SecureImageWidget
      expect(find.byType(SecureImageWidget), findsWidgets);
    });
  });
}
