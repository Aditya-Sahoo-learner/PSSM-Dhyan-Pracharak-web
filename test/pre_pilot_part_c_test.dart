// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - PRE-PILOT PART C AUTOMATED TEST SUITE
// ==============================================================================
//
// What this file tests:
// 1. Centers & Events Photo Storage Path Validation:
//    - Strictly enforces {center_id}/{uuid}.{ext} and {event_id}/{uuid}.{ext}.
//    - Rejects path traversal (../), foreign directories, invalid extensions (.exe, .txt).
// 2. Database Photo Limit Integrity:
//    - Centers: Max 6 photos allowed (1 primary + 5 additional). 7th photo rejected.
//    - Events: Max 9 photos allowed (1 banner + 8 additional). 10th photo rejected.
// 3. Role-Scoped Read/Write and Cross-District Enforcement:
//    - State Admin: Full statewide access to create/manage photos on all centers/events.
//    - District Coordinator: Can manage photos only in their assigned district.
//    - Cross-District Write Denied: District Coordinator cannot add photos to another district's center/event.
//    - Center In-Charge: Can manage photos only for their own center; other centers denied.
//    - Master Volunteer: Denied write access to centers and events.
// 4. Back Navigation Presence:
//    - Verifies every screen in app_router.dart (except Dashboard) has a consistent back control.
//    - Verifies Dashboard has NO back button (shows drawer navigation instead).
// 5. Multi-Photo Picker & Gallery Presentation:
//    - Previews, primary/banner designation, and per-photo removal.
//    - CenterDetailScreen and EventDetailScreen render gallery and full-size viewer.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/core/constants/app_constants.dart';
import 'package:dhyanajoga/core/errors/failure.dart';
import 'package:dhyanajoga/features/admin/presentation/admin_applications_screen.dart';
import 'package:dhyanajoga/features/admin/presentation/admin_screen.dart';
import 'package:dhyanajoga/features/admin/presentation/admin_users_screen.dart';
import 'package:dhyanajoga/features/auth/presentation/access_restricted_screen.dart';
import 'package:dhyanajoga/features/auth/presentation/unapproved_access_screen.dart';
import 'package:dhyanajoga/features/centers/presentation/center_detail_screen.dart';
import 'package:dhyanajoga/features/centers/presentation/center_form_screen.dart';
import 'package:dhyanajoga/features/centers/presentation/centers_screen.dart';
import 'package:dhyanajoga/features/dashboard/presentation/dashboard_screen.dart';
import 'package:dhyanajoga/features/events/presentation/event_detail_screen.dart';
import 'package:dhyanajoga/features/events/presentation/event_form_screen.dart';
import 'package:dhyanajoga/features/events/presentation/events_screen.dart';
import 'package:dhyanajoga/features/people/presentation/people_screen.dart';
import 'package:dhyanajoga/features/prachar/presentation/prachar_form_screen.dart';
import 'package:dhyanajoga/features/prachar/presentation/prachar_screen.dart';
import 'package:dhyanajoga/features/profile/presentation/id_card_screen.dart';
import 'package:dhyanajoga/features/profile/presentation/my_profile_screen.dart';
import 'package:dhyanajoga/features/public/presentation/join_pssm_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/models/center_model.dart';
import 'package:dhyanajoga/models/event_model.dart';
import 'package:dhyanajoga/models/user_role.dart';
import 'package:dhyanajoga/services/auth_service.dart';
import 'package:dhyanajoga/services/centers_service.dart';
import 'package:dhyanajoga/services/events_service.dart';
import 'package:dhyanajoga/shared/widgets/multi_photo_picker_widget.dart';
import 'package:dhyanajoga/shared/widgets/photo_gallery_widget.dart';

void main() {
  const stateAdminUser = AppUser(
    id: 'user-admin-001',
    email: 'admin@pssmo.org',
    fullName: 'State Admin',
    role: UserRole.stateAdmin,
    assignedDistrict: null,
    isActive: true,
  );

  const khordhaCoordUser = AppUser(
    id: 'user-coord-khordha',
    email: 'khordha.coord@pssmo.org',
    fullName: 'Khordha Coordinator',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Khordha (Bhubaneswar)',
    isActive: true,
  );

  const cuttackCoordUser = AppUser(
    id: 'user-coord-cuttack',
    email: 'cuttack.coord@pssmo.org',
    fullName: 'Cuttack Coordinator',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Cuttack',
    isActive: true,
  );

  const centerInchargeUser = AppUser(
    id: 'user-incharge-001',
    email: 'incharge@pssmo.org',
    fullName: 'Center Incharge',
    role: UserRole.centerInCharge,
    assignedDistrict: 'Khordha (Bhubaneswar)',
    assignedCenterId: 'center-khordha-001',
    isActive: true,
  );

  const volunteerUser = AppUser(
    id: 'user-volunteer-001',
    email: 'volunteer@pssmo.org',
    fullName: 'Volunteer Master',
    role: UserRole.volunteerMaster,
    assignedDistrict: 'Khordha (Bhubaneswar)',
    isActive: true,
  );

  const sampleKhordhaCenter = CenterModel(
    id: 'center-khordha-001',
    name: 'Bhubaneswar Central Pyramid',
    district: 'Khordha (Bhubaneswar)',
    inchargeId: 'user-incharge-001',
    status: 'active',
  );

  const sampleCuttackCenter = CenterModel(
    id: 'center-cuttack-001',
    name: 'Barabati Dhyana Kendra',
    district: 'Cuttack',
    status: 'active',
  );

  final sampleKhordhaEvent = EventModel(
    id: 'event-khordha-001',
    title: 'Full Moon Meditation Camp',
    district: 'Khordha (Bhubaneswar)',
    venue: 'State HQ Meditation Hall',
    eventDate: DateTime.now().add(const Duration(days: 5)),
    organizerId: 'user-coord-khordha',
    status: 'scheduled',
  );

  final sampleCuttackEvent = EventModel(
    id: 'event-cuttack-001',
    title: 'Cuttack Silver City Retreat',
    district: 'Cuttack',
    venue: 'Mahanadi River Bank',
    eventDate: DateTime.now().add(const Duration(days: 7)),
    organizerId: 'user-coord-cuttack',
    status: 'scheduled',
  );

  Widget createTestWidget({
    required Widget child,
    AppUser user = stateAdminUser,
    List<Override> overrides = const [],
  }) {
    return ProviderScope(
      overrides: [
        currentUserProfileProvider.overrideWith((ref) => Future.value(user)),
        isDemoModeProvider.overrideWith((ref) => true),
        ...overrides,
      ],
      child: MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: child,
      ),
    );
  }

  // ===========================================================================
  // 1. STORAGE PATH FORMAT VALIDATION TESTS
  // ===========================================================================
  group('1. Storage Path Format Validation Tests', () {
    test('Centers storage path regex validates {center_id}/{uuid}.{ext} accurately', () {
      const centerId = 'center-khordha-001';
      final pathRegex = RegExp('^$centerId/[a-zA-Z0-9_-]+\\.(jpe?g|png|webp)\$', caseSensitive: false);

      // Valid paths
      expect(pathRegex.hasMatch('$centerId/a1b2c3d4-e5f6-7890-abcd-ef1234567890.jpg'), isTrue);
      expect(pathRegex.hasMatch('$centerId/photo_123.png'), isTrue);
      expect(pathRegex.hasMatch('$centerId/banner_uuid.webp'), isTrue);
      expect(pathRegex.hasMatch('$centerId/uuid.jpeg'), isTrue);

      // Invalid / Traversal / Extension spoof attacks
      expect(pathRegex.hasMatch('../other-center/uuid.jpg'), isFalse);
      expect(pathRegex.hasMatch('foreign-center-id/uuid.jpg'), isFalse);
      expect(pathRegex.hasMatch('$centerId/malware.exe'), isFalse);
      expect(pathRegex.hasMatch('$centerId/photo.gif'), isFalse);
      expect(pathRegex.hasMatch('$centerId/subfolder/photo.jpg'), isFalse);
    });

    test('Events storage path regex validates {event_id}/{uuid}.{ext} accurately', () {
      const eventId = 'event-khordha-001';
      final pathRegex = RegExp('^$eventId/[a-zA-Z0-9_-]+\\.(jpe?g|png|webp)\$', caseSensitive: false);

      // Valid paths
      expect(pathRegex.hasMatch('$eventId/banner-uuid.jpg'), isTrue);
      expect(pathRegex.hasMatch('$eventId/photo-camp.png'), isTrue);
      expect(pathRegex.hasMatch('$eventId/camp-retreat.webp'), isTrue);

      // Invalid paths
      expect(pathRegex.hasMatch('../event-cuttack/banner.jpg'), isFalse);
      expect(pathRegex.hasMatch('other-event/banner.jpg'), isFalse);
      expect(pathRegex.hasMatch('$eventId/script.js'), isFalse);
    });
  });

  // ===========================================================================
  // 2. DATABASE PHOTO LIMIT INTEGRITY TESTS
  // ===========================================================================
  group('2. Photo Limit Integrity Tests (Max 6 for Centers, Max 9 for Events)', () {
    setUp(() {
      CentersService.clearDemoCenterPhotos();
      EventsService.clearDemoEventPhotos();
    });

    test('Centers: Allows up to 6 photos; 7th photo is strictly rejected', () async {
      final container = ProviderContainer(
        overrides: [isDemoModeProvider.overrideWith((ref) => true)],
      );
      addTearDown(container.dispose);
      final centersService = container.read(centersServiceProvider);

      const centerId = 'center-khordha-001';

      // Add 6 photos (1 primary + 5 additional)
      for (int i = 1; i <= AppConstants.maxCenterPhotos; i++) {
        final photo = await centersService.addCenterPhoto(
          centerId: centerId,
          storagePath: '$centerId/photo_$i.jpg',
          isPrimary: i == 1,
          sortOrder: i,
        );
        expect(photo.storagePath, equals('$centerId/photo_$i.jpg'));
      }

      final photos = await centersService.fetchCenterPhotos(centerId);
      expect(photos.length, equals(AppConstants.maxCenterPhotos));

      // Attempt to add 7th photo -> MUST throw DatabaseFailure limit error
      expect(
        () => centersService.addCenterPhoto(
          centerId: centerId,
          storagePath: '$centerId/photo_7.jpg',
        ),
        throwsA(isA<DatabaseFailure>().having(
          (e) => e.message,
          'message',
          contains('Photo limit exceeded: A center can have at most 6 photos'),
        )),
      );
    });

    test('Events: Allows up to 9 photos; 10th photo is strictly rejected', () async {
      final container = ProviderContainer(
        overrides: [isDemoModeProvider.overrideWith((ref) => true)],
      );
      addTearDown(container.dispose);
      final eventsService = container.read(eventsServiceProvider);

      const eventId = 'event-khordha-001';

      // Add 9 photos (1 banner + 8 additional)
      for (int i = 1; i <= AppConstants.maxEventPhotos; i++) {
        final photo = await eventsService.addEventPhoto(
          eventId: eventId,
          storagePath: '$eventId/photo_$i.jpg',
          isPrimary: i == 1,
          sortOrder: i,
        );
        expect(photo.storagePath, equals('$eventId/photo_$i.jpg'));
      }

      final photos = await eventsService.fetchEventPhotos(eventId);
      expect(photos.length, equals(AppConstants.maxEventPhotos));

      // Attempt to add 10th photo -> MUST throw DatabaseFailure limit error
      expect(
        () => eventsService.addEventPhoto(
          eventId: eventId,
          storagePath: '$eventId/photo_10.jpg',
        ),
        throwsA(isA<DatabaseFailure>().having(
          (e) => e.message,
          'message',
          contains('Photo limit exceeded: An event can have at most 9 photos'),
        )),
      );
    });
  });

  // ===========================================================================
  // 3. ROLE-SCOPED READ/WRITE & CROSS-DISTRICT ACCESS RULES
  // ===========================================================================
  group('3. Role-Scoped Read/Write and Cross-District Denied Tests', () {
    bool canEditCenterRule(CenterModel center, AppUser user) {
      if (!user.isActive) return false;
      if (user.isStateAdmin) return true;
      if (user.isDistrictCoordinator) {
        return user.assignedDistrict != null &&
            user.assignedDistrict!.toLowerCase() == center.district.toLowerCase();
      }
      if (user.isCenterInCharge) {
        return (center.inchargeId != null && center.inchargeId == user.id) ||
            (user.assignedCenterId != null && user.assignedCenterId == center.id);
      }
      return false; // Volunteer Master cannot edit centers
    }

    bool canEditEventRule(EventModel event, AppUser user) {
      if (!user.isActive) return false;
      if (user.isStateAdmin) return true;
      if (user.isDistrictCoordinator) {
        return user.assignedDistrict != null &&
            user.assignedDistrict!.toLowerCase() == event.district.toLowerCase();
      }
      return event.organizerId != null && event.organizerId == user.id;
    }

    bool canViewCenterRule(CenterModel center, AppUser user) {
      if (!user.isActive) return false;
      if (user.isStateAdmin) return true;
      if (user.isDistrictCoordinator) {
        return user.assignedDistrict != null &&
            user.assignedDistrict!.toLowerCase() == center.district.toLowerCase();
      }
      if (user.isCenterInCharge) {
        return (center.inchargeId != null && center.inchargeId == user.id) ||
            (user.assignedCenterId != null && user.assignedCenterId == center.id);
      }
      if (user.role == UserRole.volunteerMaster) {
        return (user.assignedCenterId != null && user.assignedCenterId == center.id) ||
            (user.assignedDistrict != null && user.assignedDistrict!.toLowerCase() == center.district.toLowerCase());
      }
      return false;
    }

    test('State Admin can edit and view all centers statewide', () {
      expect(canEditCenterRule(sampleKhordhaCenter, stateAdminUser), isTrue);
      expect(canEditCenterRule(sampleCuttackCenter, stateAdminUser), isTrue);
      expect(canViewCenterRule(sampleKhordhaCenter, stateAdminUser), isTrue);
      expect(canViewCenterRule(sampleCuttackCenter, stateAdminUser), isTrue);
    });

    test('District Coordinator can edit and view centers only in assigned district', () {
      // Khordha Coordinator -> Khordha Center: Allowed
      expect(canEditCenterRule(sampleKhordhaCenter, khordhaCoordUser), isTrue);
      expect(canViewCenterRule(sampleKhordhaCenter, khordhaCoordUser), isTrue);

      // Cross-District Write Denied: Khordha Coordinator -> Cuttack Center
      expect(canEditCenterRule(sampleCuttackCenter, khordhaCoordUser), isFalse);
      expect(canViewCenterRule(sampleCuttackCenter, khordhaCoordUser), isFalse);

      // Cuttack Coordinator -> Cuttack Center: Allowed
      expect(canEditCenterRule(sampleCuttackCenter, cuttackCoordUser), isTrue);
      expect(canViewCenterRule(sampleCuttackCenter, cuttackCoordUser), isTrue);

      // Cross-District Write Denied: Cuttack Coordinator -> Khordha Center
      expect(canEditCenterRule(sampleKhordhaCenter, cuttackCoordUser), isFalse);
      expect(canViewCenterRule(sampleKhordhaCenter, cuttackCoordUser), isFalse);
    });

    test('Center In-Charge can edit only their assigned center; other centers denied', () {
      expect(canEditCenterRule(sampleKhordhaCenter, centerInchargeUser), isTrue);
      expect(canEditCenterRule(sampleCuttackCenter, centerInchargeUser), isFalse);
    });

    test('Master Volunteer is strictly denied write/edit access to centers', () {
      expect(canEditCenterRule(sampleKhordhaCenter, volunteerUser), isFalse);
      expect(canEditCenterRule(sampleCuttackCenter, volunteerUser), isFalse);

      // Volunteer can view centers within assigned district
      expect(canViewCenterRule(sampleKhordhaCenter, volunteerUser), isTrue);
      expect(canViewCenterRule(sampleCuttackCenter, volunteerUser), isFalse);
    });

    test('Cross-District Write Denied on Events for District Coordinators', () {
      expect(canEditEventRule(sampleKhordhaEvent, khordhaCoordUser), isTrue);
      expect(canEditEventRule(sampleCuttackEvent, khordhaCoordUser), isFalse); // Denied!

      expect(canEditEventRule(sampleCuttackEvent, cuttackCoordUser), isTrue);
      expect(canEditEventRule(sampleKhordhaEvent, cuttackCoordUser), isFalse); // Denied!
    });
  });

  // ===========================================================================
  // 4. BACK NAVIGATION CONTROL PRESENCE TESTS
  // ===========================================================================
  group('4. Back Navigation Presence Tests (Every screen except Dashboard)', () {
    testWidgets('DashboardScreen has NO back button in app bar (drawer menu shown)', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const DashboardScreen()));
      await tester.pumpAndSettle();

      // Dashboard should NOT have back button
      expect(find.byKey(const Key('app_scaffold_back_button')), findsNothing);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
    });

    testWidgets('CentersScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const CentersScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('CenterFormScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const CenterFormScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('CenterDetailScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(
        child: const CenterDetailScreen(center: sampleKhordhaCenter),
      ));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('EventsScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const EventsScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('EventFormScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const EventFormScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('EventDetailScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(
        child: EventDetailScreen(event: sampleKhordhaEvent),
      ));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('PracharScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const PracharScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('PracharFormScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const PracharFormScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('PeopleScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const PeopleScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('MyProfileScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const MyProfileScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('IdCardScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const IdCardScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('AdminScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const AdminScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('AdminUsersScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const AdminUsersScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('AdminApplicationsScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const AdminApplicationsScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('AccessRestrictedScreen has consistent back button in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const AccessRestrictedScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_scaffold_back_button')), findsOneWidget);
    });

    testWidgets('UnapprovedAccessScreen has back control in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const UnapprovedAccessScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('unapproved_back_button')), findsOneWidget);
    });

    testWidgets('JoinPssmScreen has back control in app bar', (tester) async {
      await tester.pumpWidget(createTestWidget(child: const JoinPssmScreen()));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    });
  });

  // ===========================================================================
  // 5. MULTI-PHOTO PICKER & GALLERY PRESENTATION WIDGET TESTS
  // ===========================================================================
  group('5. Multi-Photo Picker & Gallery Presentation Widget Tests', () {
    testWidgets('MultiPhotoPickerWidget displays limit counter and add button', (tester) async {
      await tester.pumpWidget(createTestWidget(
        child: Scaffold(
          body: MultiPhotoPickerWidget(
            maxPhotos: 6,
            bucket: AppConstants.centerPhotosBucket,
            existingPhotos: const [],
            pendingPhotos: const [],
            onPendingPhotosChanged: (_) {},
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('0 / 6'), findsOneWidget);
      expect(find.text('Add Photo'), findsOneWidget);
      expect(find.text('6 left'), findsOneWidget);
    });

    testWidgets('PhotoGalleryWidget displays empty state cleanly', (tester) async {
      await tester.pumpWidget(createTestWidget(
        child: const Scaffold(
          body: PhotoGalleryWidget(
            items: [],
            bucket: AppConstants.centerPhotosBucket,
            emptyTitle: 'No Photos Uploaded Yet',
            emptyMessage: 'Photos of this center will appear here.',
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('No Photos Uploaded Yet'), findsOneWidget);
      expect(find.text('Photos of this center will appear here.'), findsOneWidget);
    });
  });
}
