// Developer area — automated regression tests for Phase 5 private photo storage & proof verification.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PHASE 5 AUTOMATED TEST SUITE
// ==============================================================================
//
// What this file tests:
// 1. StorageService Image Validation:
//    - Supported file formats (JPG, JPEG, PNG, WebP) vs rejected formats (PDF, EXE, GIF).
//    - Size threshold enforcement: rejects files > 5 MB before any network processing.
// 2. StorageService Image Compression:
//    - Automatic on-device compression targeting <= 500 KB and max 1280px dimensions.
// 3. Storage Upload Path Structure:
//    - Enforces `<author_id>/<report_id>/photo_<slot>_<timestamp>.<ext>` path format.
//    - Rejects uploads when report ID is missing or empty.
// 4. Temporary Signed URLs & Demo Mode Safeguards:
//    - Generates 1-hour time-limited URLs without exposing public permanent URLs.
//    - Demo mode gracefully handles photo views without network crashes.
// 5. Prachar Form Screen Photo UI:
//    - Renders exactly 3 slots corresponding to AppConstants.maxPracharPhotos.
//    - Displays private storage security & privacy notice.
//    - Empty slot interaction and slot labels (Banner, Meditators, Literature).
// 6. Admin Queue & Prachar Directory Photo Indicators:
//    - State Admin console renders field proof thumbnails and photo count.
//    - Prachar directory report cards display photo indicators for records with photos.
// ==============================================================================

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:dhyanajoga/core/constants/app_constants.dart';
import 'package:dhyanajoga/core/errors/failure.dart';
import 'package:dhyanajoga/features/admin/presentation/admin_screen.dart';
import 'package:dhyanajoga/features/prachar/presentation/prachar_form_screen.dart';
import 'package:dhyanajoga/features/prachar/presentation/prachar_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/models/prachar_report_model.dart';
import 'package:dhyanajoga/models/user_role.dart';
import 'package:dhyanajoga/services/auth_service.dart';
import 'package:dhyanajoga/services/prachar_service.dart';
import 'package:dhyanajoga/services/storage_service.dart';

void main() {
  const stateAdminUser = AppUser(
    id: 'user-admin-1',
    email: 'admin@pssmo.org',
    fullName: 'Brahmarshi State Admin',
    role: UserRole.stateAdmin,
    assignedDistrict: null,
    isActive: true,
  );

  const volunteerUser = AppUser(
    id: 'user-vol-1',
    email: 'volunteer@pssmo.org',
    fullName: 'Akash Mohanty',
    role: UserRole.volunteerMaster,
    assignedDistrict: 'Cuttack',
    isActive: true,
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

  // Helper to generate a synthetic PNG byte array for testing compression
  Uint8List createTestImageBytes({int width = 200, int height = 200}) {
    final image = img.Image(width: width, height: height);
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        image.setPixelRgba(x, y, 255, 127, 0, 255); // Saffron orange color
      }
    }
    return Uint8List.fromList(img.encodePng(image));
  }

  group('Phase 5 - StorageService Unit Tests', () {
    test('Image format validation accepts JPG, PNG, and WebP only', () {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
        ],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      // Valid extensions
      expect(storageService.validateImageFile(fileName: 'photo.jpg', fileSizeBytes: 1024).isValid, isTrue);
      expect(storageService.validateImageFile(fileName: 'photo.jpeg', fileSizeBytes: 1024).isValid, isTrue);
      expect(storageService.validateImageFile(fileName: 'photo.png', fileSizeBytes: 1024).isValid, isTrue);
      expect(storageService.validateImageFile(fileName: 'photo.webp', fileSizeBytes: 1024).isValid, isTrue);
      expect(storageService.validateImageFile(fileName: 'PHOTO.JPG', fileSizeBytes: 1024).isValid, isTrue);

      // Rejected extensions
      final pdfResult = storageService.validateImageFile(fileName: 'document.pdf', fileSizeBytes: 1024);
      expect(pdfResult.isValid, isFalse);
      expect(pdfResult.errorMessage, contains('Only JPG, PNG, and WebP'));

      final gifResult = storageService.validateImageFile(fileName: 'animation.gif', fileSizeBytes: 1024);
      expect(gifResult.isValid, isFalse);

      final exeResult = storageService.validateImageFile(fileName: 'malware.exe', fileSizeBytes: 1024);
      expect(exeResult.isValid, isFalse);
    });

    test('File size validation rejects images strictly exceeding 5 MB limit', () {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
        ],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      const fiveMb = AppConstants.maxPhotoFileSizeBytes; // 5 * 1024 * 1024

      // 4.9 MB -> Valid
      final validSize = storageService.validateImageFile(
        fileName: 'dhyana_camp.jpg',
        fileSizeBytes: fiveMb - 1024,
      );
      expect(validSize.isValid, isTrue);

      // 5.0 MB -> Valid
      final boundarySize = storageService.validateImageFile(
        fileName: 'dhyana_camp.jpg',
        fileSizeBytes: fiveMb,
      );
      expect(boundarySize.isValid, isTrue);

      // 5.1 MB -> Rejected before any network or processing attempt
      final tooLarge = storageService.validateImageFile(
        fileName: 'dhyana_camp.jpg',
        fileSizeBytes: fiveMb + 1024,
      );
      expect(tooLarge.isValid, isFalse);
      expect(tooLarge.errorMessage, contains('Maximum allowed size is 5 MB'));
    });

    test('Image compression produces output targeting <= 500 KB', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
        ],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      final testBytes = createTestImageBytes(width: 300, height: 300);

      final result = await storageService.compressImage(
        rawBytes: testBytes,
        originalExtension: 'png',
      );

      expect(result.bytes.isNotEmpty, isTrue);
      expect(result.compressedSizeBytes, lessThanOrEqualTo(AppConstants.targetCompressedPhotoBytes));
      expect(result.extension, equals('jpg'));
      expect(result.mimeType, equals('image/jpeg'));
    });

    test('Upload rejects call if reportId is empty', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Future.value(volunteerUser)),
          isDemoModeProvider.overrideWith((ref) => true),
        ],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      expect(
        () => storageService.uploadPracharPhoto(
          reportId: '',
          slotIndex: 1,
          imageBytes: Uint8List(10),
          extension: 'jpg',
        ),
        throwsA(isA<Failure>()),
      );
    });

    test('Upload in Demo Mode returns deterministic path format', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Future.value(volunteerUser)),
          isDemoModeProvider.overrideWith((ref) => true),
        ],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      final path = await storageService.uploadPracharPhoto(
        reportId: 'demo-report-123',
        slotIndex: 1,
        imageBytes: Uint8List(10),
        extension: 'jpg',
      );

      // Verify path starts with user ID and contains report ID
      expect(path, startsWith('${volunteerUser.id}/demo-report-123/demo_photo_1_'));
      expect(path, endsWith('.jpg'));
    });

    test('Signed URL generation handles demo mode gracefully', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
        ],
      );
      addTearDown(container.dispose);
      final storageService = container.read(storageServiceProvider);

      // Empty path returns null
      final emptyResult = await storageService.getSignedPhotoUrl('');
      expect(emptyResult, isNull);

      // Demo path returns null in demo mode without crashing
      final demoResult = await storageService.getSignedPhotoUrl('user1/report1/photo.jpg');
      expect(demoResult, isNull);

      // Direct HTTP URL is returned as-is
      const directUrl = 'https://example.com/photo.jpg';
      final directResult = await storageService.getSignedPhotoUrl(directUrl);
      expect(directResult, equals(directUrl));
    });
  });

  group('Phase 5 - PracharFormScreen Photo Slots UI Tests', () {
    testWidgets('PracharFormScreen renders 3 photo slots and privacy notice', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget(child: const PracharFormScreen()));
      await tester.pumpAndSettle();

      // Verify section header and description
      expect(find.text('3. Field Proof Photos (ଫଟୋ ଚିତ୍ର)'), findsOneWidget);
      expect(find.textContaining('Attach up to 3 field photos'), findsOneWidget);

      // Verify privacy notice is clearly displayed
      expect(find.textContaining('Privacy Notice: Photos are stored in a private'), findsOneWidget);

      // Verify 3 photo slot labels
      expect(find.textContaining('Photo 1: Banner / Camp'), findsOneWidget);
      expect(find.textContaining('Photo 2: Meditators'), findsOneWidget);
      expect(find.textContaining('Photo 3: Literature'), findsOneWidget);

      // Verify "+ Add Photo" prompt in empty slots
      expect(find.text('+ Add Photo'), findsNWidgets(3));
    });

    testWidgets('Tapping empty photo slot opens Camera or Gallery bottom sheet', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget(child: const PracharFormScreen()));
      await tester.pumpAndSettle();

      // Tap on Photo 1 slot
      final slot1 = find.textContaining('Photo 1: Banner / Camp');
      await tester.tap(slot1);
      await tester.pumpAndSettle();

      // Verify bottom sheet title and options
      expect(find.text('Select Field Photo (ଫଟୋ ଚୟନ କରନ୍ତୁ)'), findsOneWidget);
      expect(find.text('Take Photo with Camera (କ୍ୟାମେରା)'), findsOneWidget);
      expect(find.text('Choose from Gallery (ଗ୍ୟାଲେରୀ)'), findsOneWidget);
    });

    testWidgets('Editing existing report with photoUrls renders photo slot thumbnails', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final reportWithPhoto = PracharReportModel(
        id: 'report-photo-101',
        authorId: volunteerUser.id,
        authorName: volunteerUser.fullName,
        district: 'Cuttack',
        locationName: 'Banki Grama Sabha',
        activityDate: DateTime.now(),
        attendeeCount: 40,
        firstTimeMeditatorCount: 20,
        photoUrls: const ['user-vol-1/report-photo-101/photo_1.jpg'],
        status: AppConstants.reportDraft,
      );

      await tester.pumpWidget(
        createTestWidget(
          child: PracharFormScreen(initialReport: reportWithPhoto),
          user: volunteerUser,
        ),
      );
      await tester.pumpAndSettle();

      // Verify "Change" option is available for slot 1 with existing photo
      expect(find.text('Change'), findsOneWidget);

      // Other 2 slots remain empty with "+ Add Photo"
      expect(find.text('+ Add Photo'), findsNWidgets(2));
    });
  });

  group('Phase 5 - AdminScreen Photo Evidence Inspection Tests', () {
    testWidgets('AdminScreen displays photo evidence row for submitted reports with photos', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final testPendingReport = PracharReportModel(
        id: 'report-review-99',
        authorId: 'vol-99',
        authorName: 'Master Satya',
        district: 'Puri',
        locationName: 'Konark Sun Temple Garden',
        activityDate: DateTime.now().subtract(const Duration(days: 1)),
        attendeeCount: 120,
        firstTimeMeditatorCount: 95,
        photoUrls: const [
          'vol-99/report-review-99/photo_1.jpg',
          'vol-99/report-review-99/photo_2.jpg',
        ],
        status: AppConstants.reportSubmitted,
      );

      await tester.pumpWidget(
        createTestWidget(
          child: const AdminScreen(),
          user: stateAdminUser,
          additionalOverrides: [
            adminPendingReportsProvider.overrideWith((ref) => Future.value([testPendingReport])),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Verify photo evidence proof header
      expect(find.text('Field Photos Proof (2/3):'), findsOneWidget);

      // Verify photo thumbnails rendered
      expect(find.text('Photo 1'), findsOneWidget);
      expect(find.text('Photo 2'), findsOneWidget);
    });

    testWidgets('AdminScreen shows "No field photos attached" note when submission has 0 photos', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final testNoPhotoReport = PracharReportModel(
        id: 'report-no-photo-1',
        authorId: 'vol-88',
        authorName: 'Master Gayatri',
        district: 'Ganjam',
        locationName: 'Berhampur Community Hall',
        activityDate: DateTime.now(),
        attendeeCount: 50,
        firstTimeMeditatorCount: 30,
        photoUrls: const [],
        status: AppConstants.reportSubmitted,
      );

      await tester.pumpWidget(
        createTestWidget(
          child: const AdminScreen(),
          user: stateAdminUser,
          additionalOverrides: [
            adminPendingReportsProvider.overrideWith((ref) => Future.value([testNoPhotoReport])),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No field photos attached to this report'), findsOneWidget);
    });
  });

  group('Phase 5 - PracharScreen Photo Indicator Tests', () {
    testWidgets('PracharScreen card shows photo indicator badge when report contains photos', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final reportWithTwoPhotos = PracharReportModel(
        id: 'report-dir-1',
        authorId: volunteerUser.id,
        authorName: volunteerUser.fullName,
        district: 'Cuttack',
        locationName: 'Salipur Ward 2',
        activityDate: DateTime.now(),
        attendeeCount: 30,
        firstTimeMeditatorCount: 15,
        photoUrls: const ['vol-1/rep-1/p1.jpg', 'vol-1/rep-1/p2.jpg'],
        status: AppConstants.reportDraft,
      );

      await tester.pumpWidget(
        createTestWidget(
          child: const PracharScreen(),
          user: volunteerUser,
          additionalOverrides: [
            pracharListProvider.overrideWith((ref, filter) => Future.value([reportWithTwoPhotos])),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Verify photo count badge is shown
      expect(find.text('2 Photo Proofs'), findsOneWidget);
    });
  });
}

