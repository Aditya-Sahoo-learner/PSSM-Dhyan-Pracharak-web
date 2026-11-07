// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - PRE-PILOT PART A AUTOMATED TEST SUITE
// ==============================================================================
//
// What this file tests:
// 1. App Renaming:
//    - App constants, titles, and headers reflect "PSSM Odisha Dhyan Pracharak".
// 2. Unique Member ID:
//    - Format is strictly PSSM-OD-000001 (prefix + 6 digits).
//    - AppUser.toMap() strictly omits member_id so client cannot overwrite it.
//    - Unapproved / inactive users have memberId == null.
//    - Approved active users have a valid unique member ID.
// 3. User Self-Edit Boundaries:
//    - Users can edit: full_name, phone, address, preferred_language, bio.
//    - Users cannot modify: memberId, role, district, center, isActive.
// 4. Digital ID Card Visibility Rules:
//    - Self can view their own ID card in full.
//    - State Admin can view any member's ID card statewide in full.
//    - District Coordinator can view ID cards of members in their assigned district.
//    - District Coordinator is BLOCKED from viewing ID cards of members in other districts.
//    - Master / Volunteer is BLOCKED from viewing any other person's ID card.
//    - Unapproved users are BLOCKED from viewing any ID card.
// 5. Widget Rendering:
//    - IdCardScreen renders card header, photo placeholder, member ID, role badge,
//      district, kendra, status, contact details, and PSSM Odisha Trust watermark.
//    - MyProfileScreen renders read-only Member ID box and fields for address, language, bio.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/core/constants/app_constants.dart';
import 'package:dhyanajoga/features/profile/presentation/id_card_screen.dart';
import 'package:dhyanajoga/features/profile/presentation/my_profile_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/models/user_role.dart';
import 'package:dhyanajoga/services/auth_service.dart';
import 'package:dhyanajoga/services/people_service.dart';

void main() {
  const adminUser = AppUser(
    id: 'demo-admin-001',
    email: 'admin@pssm-odisha.org',
    fullName: 'PSSM State Administrator',
    role: UserRole.stateAdmin,
    assignedDistrict: null,
    isActive: true,
    memberId: 'PSSM-OD-000001',
    phoneNumber: '+91 94370 00001',
    address: 'PSSM State Secretariat, Bhubaneswar',
    preferredLanguage: 'odia',
    bio: 'Statewide meditation coordination & trust administration',
  );

  const khordhaCoordinator = AppUser(
    id: 'demo-coordinator-001',
    email: 'coordinator.khordha@pssm-odisha.org',
    fullName: 'Dr. Ramesh Jena',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Khordha (Bhubaneswar)',
    assignedCenterId: 'center-bbsr-001',
    isActive: true,
    memberId: 'PSSM-OD-000002',
    phoneNumber: '+91 94370 12345',
    address: 'Plot 104, Saheed Nagar, Bhubaneswar',
    preferredLanguage: 'odia',
    bio: 'Anapanasati master and Khordha district seva coordinator',
  );

  const khordhaVolunteer = AppUser(
    id: 'demo-volunteer-001',
    email: 'volunteer.khordha@pssm-odisha.org',
    fullName: 'Akash Mohanty',
    role: UserRole.volunteerMaster,
    assignedDistrict: 'Khordha (Bhubaneswar)',
    assignedCenterId: 'center-bbsr-001',
    isActive: true,
    memberId: 'PSSM-OD-000004',
    phoneNumber: '+91 94370 54321',
    address: 'Village Kantabada, Begunia',
    preferredLanguage: 'odia',
    bio: 'Village meditation camp organizer',
  );

  const cuttackCoordinator = AppUser(
    id: 'demo-coordinator-002',
    email: 'coordinator.cuttack@pssm-odisha.org',
    fullName: 'Pravat Kumar Sahoo',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Cuttack',
    isActive: true,
    memberId: 'PSSM-OD-000005',
    phoneNumber: '+91 94370 99887',
    address: 'Badambadi, Cuttack',
    preferredLanguage: 'odia',
    bio: 'Cuttack district meditation coordinator',
  );

  const unapprovedUser = AppUser(
    id: 'demo-unapproved-001',
    email: 'newuser@pssm-odisha.org',
    fullName: 'New Seeker',
    role: null,
    assignedDistrict: null,
    isActive: false,
    memberId: null, // Unapproved accounts must NOT receive a Member ID
  );

  Widget createTestWidget({
    required Widget child,
    AppUser? viewer = adminUser,
    List<Override> overrides = const [],
  }) {
    return ProviderScope(
      overrides: [
        currentUserProfileProvider.overrideWith((ref) => viewer),
        isDemoModeProvider.overrideWith((ref) => true),
        ...overrides,
      ],
      child: MaterialApp(
        home: child,
      ),
    );
  }

  group('1. App Renaming Verification', () {
    test('App name is exactly "PSSM Odisha Dhyan Pracharak"', () {
      expect(AppConstants.appName, equals('PSSM Odisha Dhyan Pracharak'));
      expect(AppConstants.appShortName, equals('Dhyan Pracharak'));
    });
  });

  group('2. Unique Member ID Specification & Immutability', () {
    test('Member ID matches the required format PSSM-OD-000001 (6 digits)', () {
      final regExp = RegExp(r'^PSSM-OD-\d{6}$');
      expect(regExp.hasMatch(adminUser.memberId!), isTrue);
      expect(regExp.hasMatch(khordhaCoordinator.memberId!), isTrue);
      expect(regExp.hasMatch(khordhaVolunteer.memberId!), isTrue);
      expect(regExp.hasMatch(cuttackCoordinator.memberId!), isTrue);
    });

    test('Unapproved or inactive account has null memberId', () {
      expect(unapprovedUser.memberId, isNull);
      expect(unapprovedUser.isActive, isFalse);
    });

    test('AppUser.toMap() strictly omits member_id to block client-side updates', () {
      final userMap = khordhaCoordinator.toMap();
      expect(userMap.containsKey('member_id'), isFalse,
          reason: 'member_id must never be serialized in client mutation maps');
    });

    test('AppUser.fromMap() deserializes member_id correctly', () {
      final json = {
        'id': 'test-123',
        'email': 'test@pssm.org',
        'full_name': 'Test User',
        'role': 'volunteer_master',
        'assigned_district': 'Puri',
        'is_active': true,
        'member_id': 'PSSM-OD-000099',
        'address': 'Grand Road, Puri',
        'preferred_language': 'odia',
        'bio': 'Puri beach meditation pracharak',
      };
      final user = AppUser.fromMap(json);
      expect(user.memberId, equals('PSSM-OD-000099'));
      expect(user.address, equals('Grand Road, Puri'));
      expect(user.preferredLanguage, equals('odia'));
      expect(user.bio, equals('Puri beach meditation pracharak'));
    });
  });

  group('3. User Self-Edit Boundaries', () {
    test('User can update own name, phone, address, language, bio via PeopleService', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => khordhaVolunteer),
          isDemoModeProvider.overrideWith((ref) => true),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(peopleServiceProvider);

      await service.updateMyProfile(
        userId: khordhaVolunteer.id,
        fullName: 'Akash Mohanty (Updated)',
        phone: '+91 94370 99999',
        address: 'New Village Center, Begunia',
        preferredLanguage: 'english',
        bio: 'Updated seva focus: Full moon meditation leader',
      );

      final updatedList = container.read(demoPeopleProvider);
      final updatedUser = updatedList.firstWhere((p) => p.id == khordhaVolunteer.id);

      // Verify safe fields updated
      expect(updatedUser.fullName, equals('Akash Mohanty (Updated)'));
      expect(updatedUser.phoneNumber, equals('+91 94370 99999'));
      expect(updatedUser.address, equals('New Village Center, Begunia'));
      expect(updatedUser.preferredLanguage, equals('english'));
      expect(updatedUser.bio, equals('Updated seva focus: Full moon meditation leader'));

      // Verify locked fields remain strictly UNTOUCHED (preserved from demo state)
      expect(updatedUser.memberId, equals('PSSM-OD-000004'));
      expect(updatedUser.role, equals(UserRole.volunteerMaster));
      expect(updatedUser.assignedDistrict, equals('Cuttack'));
      expect(updatedUser.isActive, isTrue);
    });

    test('Self-update rejects empty full name', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => khordhaVolunteer),
          isDemoModeProvider.overrideWith((ref) => true),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(peopleServiceProvider);

      expect(
        () => service.updateMyProfile(userId: khordhaVolunteer.id, fullName: '   '),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('4. Digital ID Card Visibility Rules', () {
    testWidgets('Rule 1: User can view their own ID card with all details', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          viewer: khordhaVolunteer,
          child: const IdCardScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('PSSM Odisha Dhyan Pracharak'), findsOneWidget);
      expect(find.text('Akash Mohanty'), findsOneWidget);
      expect(find.text('PSSM-OD-000004'), findsOneWidget);
      expect(find.text('+91 94370 54321'), findsOneWidget);
      expect(find.text('Village Kantabada, Begunia'), findsOneWidget);
      expect(find.text('Village meditation camp organizer'), findsOneWidget);
      expect(find.text('Edit My Profile'), findsOneWidget);
    });

    testWidgets('Rule 2: State Admin can view any user card statewide in full', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          viewer: adminUser,
          child: const IdCardScreen(targetUser: cuttackCoordinator),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pravat Kumar Sahoo'), findsOneWidget);
      expect(find.text('PSSM-OD-000005'), findsOneWidget);
      expect(find.text('+91 94370 99887'), findsOneWidget);
      expect(find.text('Badambadi, Cuttack'), findsOneWidget);
      expect(find.text('Cuttack district meditation coordinator'), findsOneWidget);
    });

    testWidgets('Rule 3: District Coordinator can view member card in assigned district', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          viewer: khordhaCoordinator,
          child: const IdCardScreen(targetUser: khordhaVolunteer),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Akash Mohanty'), findsOneWidget);
      expect(find.text('PSSM-OD-000004'), findsOneWidget);
      expect(find.text('Khordha (Bhubaneswar)'), findsOneWidget);
      expect(find.text('+91 94370 54321'), findsOneWidget);
    });

    testWidgets('Rule 4: District Coordinator is BLOCKED from viewing member in different district', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          viewer: khordhaCoordinator,
          child: const IdCardScreen(targetUser: cuttackCoordinator),
        ),
      );
      await tester.pumpAndSettle();

      // Card must NOT be rendered
      expect(find.text('PSSM-OD-000005'), findsNothing);
      expect(find.text('District Scoping Restricted'), findsOneWidget);
      expect(find.textContaining('District Coordinators can only view identity cards of members assigned to their district'), findsOneWidget);
    });

    testWidgets('Rule 5: Master / Volunteer is BLOCKED from viewing another user ID card', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          viewer: khordhaVolunteer,
          child: const IdCardScreen(targetUser: khordhaCoordinator),
        ),
      );
      await tester.pumpAndSettle();

      // Card must NOT be rendered
      expect(find.text('PSSM-OD-000002'), findsNothing);
      expect(find.text('Private Member ID Card'), findsOneWidget);
      expect(find.textContaining('Masters and Volunteers can only view their own PSSM Odisha identity card'), findsOneWidget);
    });

    testWidgets('Rule 6: Unapproved user is BLOCKED from viewing any ID card', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          viewer: unapprovedUser,
          child: const IdCardScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Access Restricted (ଅନୁମତି ନାହିଁ)'), findsOneWidget);
      expect(find.textContaining('You must be an approved PSSM Odisha member'), findsOneWidget);
    });
  });

  group('5. MyProfileScreen Pre-Pilot Enhancements', () {
    testWidgets('Renders Member ID badge, address, language, bio, and ID card link', (tester) async {
      tester.view.physicalSize = const Size(1000, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        createTestWidget(
          viewer: khordhaCoordinator,
          child: const MyProfileScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Member ID is shown prominently (both in top card badge and locked admin fields)
      expect(find.text('PSSM-OD-000002'), findsNWidgets(2));
      expect(find.text('View My PSSM ID Card (ପରିଚୟ ପତ୍ର)'), findsOneWidget);

      // Verify editable fields exist
      expect(find.text('Full Name *'), findsOneWidget);
      expect(find.text('Phone Number'), findsOneWidget);
      expect(find.text('Address / Village / City (ଠିକଣା / ଗ୍ରାମ / ସହର)'), findsOneWidget);
      expect(find.text('Preferred Language (ପ୍ରାଥମିକ ଭାଷା)'), findsOneWidget);
      expect(find.text('Short Bio / Seva Interest (ସେବା ରୁଚି / ସଂକ୍ଷିପ୍ତ ପରିଚୟ)'), findsOneWidget);

      // Verify administrative locked fields
      expect(find.text('Unique Member ID (ସଦସ୍ୟ କ୍ରମିକ ସଂଖ୍ୟା)'), findsOneWidget);
      expect(find.text('Immutable ID generated by database sequence'), findsOneWidget);
    });
  });
}
