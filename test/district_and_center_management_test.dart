// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - DISTRICT & CENTER MANAGEMENT TESTS (PHASE 2.1)
// ==============================================================================
//
// What this file tests:
// 1. Organizational Hierarchy & District Management:
//    - 30 administrative districts of Odisha with unique codes (OD-xxx).
//    - State Admin creation and editing of districts.
//    - Duplicate district name/code rejection.
//    - District Lead operational updates on assigned district.
//    - District Lead blocked from editing other districts.
//    - Master / Volunteer read-only access.
// 2. Meditation Center Management:
//    - Extended center fields (code, block, pinCode, contacts, hours, days, GPS).
//    - Unique center code validation.
//    - Filtering by district, block, center type, status, and text search.
//    - Alphabetical A-Z sorting.
// 3. Center In-Charge Assignment Workflow:
//    - State Admin assigns across Odisha.
//    - District Lead assigns only within their district.
//    - Cross-district assignment rejected.
//    - Only users with CENTRE_IN_CHARGE role can be assigned.
//    - Single active center rule (cannot manage multiple active centers simultaneously).
//    - Self-assignment blocked.
//    - Assignment history audit trail tracking.
//    - Removal of in-charge.
// 4. Center In-Charge Permissions & Boundaries:
//    - Can edit assigned center details (timings, capacity, contact, photos).
//    - Cannot modify operational status.
//    - Cannot transfer center to another district.
//    - Cannot edit unassigned centers.
// 5. UI Widget Testing:
//    - DistrictsScreen, DistrictDetailScreen, CentersScreen, AssignInchargeDialog.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/core/errors/failure.dart';
import 'package:dhyanajoga/features/centers/presentation/assign_incharge_dialog.dart';
import 'package:dhyanajoga/features/centers/presentation/centers_screen.dart';
import 'package:dhyanajoga/features/districts/presentation/district_detail_screen.dart';
import 'package:dhyanajoga/features/districts/presentation/districts_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/models/center_model.dart';
import 'package:dhyanajoga/models/district_model.dart';
import 'package:dhyanajoga/models/user_role.dart';
import 'package:dhyanajoga/services/admin_user_service.dart';
import 'package:dhyanajoga/services/auth_service.dart';
import 'package:dhyanajoga/services/centers_service.dart';
import 'package:dhyanajoga/services/districts_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Test Users
  const stateAdminUser = AppUser(
    id: 'admin-001',
    email: 'admin@pssm-odisha.org',
    fullName: 'State Admin Odisha',
    role: UserRole.stateAdmin,
    assignedDistrict: null,
    accountStatus: AccountStatus.active,
    isActive: true,
  );

  const khordhaLeadUser = AppUser(
    id: 'lead-khordha-001',
    email: 'khordha.lead@pssm-odisha.org',
    fullName: 'Dr. Ramesh Jena',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Khordha',
    accountStatus: AccountStatus.active,
    isActive: true,
  );

  const cuttackLeadUser = AppUser(
    id: 'lead-cuttack-001',
    email: 'cuttack.lead@pssm-odisha.org',
    fullName: 'Bijay Mohanty',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Cuttack',
    accountStatus: AccountStatus.active,
    isActive: true,
  );

  const eligibleInchargeUser = AppUser(
    id: 'incharge-001',
    email: 'incharge.patia@pssm-odisha.org',
    fullName: 'Pratima Mishra',
    role: UserRole.centerInCharge,
    assignedDistrict: 'Khordha',
    accountStatus: AccountStatus.active,
    isActive: true,
  );

  const secondInchargeUser = AppUser(
    id: 'incharge-002',
    email: 'incharge.puri@pssm-odisha.org',
    fullName: 'Santosh Kumar',
    role: UserRole.centerInCharge,
    assignedDistrict: 'Khordha',
    accountStatus: AccountStatus.active,
    isActive: true,
  );

  const volunteerUser = AppUser(
    id: 'vol-001',
    email: 'volunteer@pssm-odisha.org',
    fullName: 'Alok Swain',
    role: UserRole.volunteerMaster,
    assignedDistrict: 'Khordha',
    accountStatus: AccountStatus.active,
    isActive: true,
  );

  ProviderContainer createContainer({AppUser? currentUser}) {
    final container = ProviderContainer(
      overrides: [
        currentUserProfileProvider.overrideWith((ref) => Future.value(currentUser ?? stateAdminUser)),
      ],
    );
    // Seed demo admin users list with test accounts
    container.read(demoAdminUsersProvider.notifier).state = [
      stateAdminUser,
      khordhaLeadUser,
      cuttackLeadUser,
      eligibleInchargeUser,
      secondInchargeUser,
      volunteerUser,
    ];
    return container;
  }

  group('1. District Management & Organizational Hierarchy', () {
    test('loads all 30 administrative districts of Odisha with unique codes', () async {
      final container = createContainer();
      addTearDown(container.dispose);

      final districtsService = container.read(districtsServiceProvider);
      final districts = await districtsService.fetchDistricts(filter: const DistrictsFilter());

      expect(districts.length, greaterThanOrEqualTo(30));
      // Verify every district has an OD- code
      for (final d in districts) {
        expect(d.code.startsWith('OD-'), isTrue);
        expect(d.name.isNotEmpty, isTrue);
      }
    });

    test('State Admin can register a new district', () async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      final service = container.read(districtsServiceProvider);
      final newDist = await service.createDistrict(
        name: 'New Test District',
        code: 'OD-NTD',
        headquarters: 'Test City',
        contactNumber: '9437012345',
        email: 'test@pssmo.org',
        notes: 'Test district registration',
      );

      expect(newDist.name, equals('New Test District'));
      expect(newDist.code, equals('OD-NTD'));
      expect(newDist.headquarters, equals('Test City'));

      // Check it is in the list
      final all = await service.fetchDistricts(filter: const DistrictsFilter());
      expect(all.any((d) => d.code == 'OD-NTD'), isTrue);
    });

    test('rejects duplicate district name and duplicate district code', () async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      final service = container.read(districtsServiceProvider);

      // Duplicate name
      expect(
        () => service.createDistrict(
          name: 'Khordha',
          code: 'OD-NEW',
        ),
        throwsA(isA<DatabaseFailure>().having((e) => e.message, 'message', contains('already exists'))),
      );

      // Duplicate code
      expect(
        () => service.createDistrict(
          name: 'Unique Name',
          code: 'OD-KHO',
        ),
        throwsA(isA<DatabaseFailure>().having((e) => e.message, 'message', contains('already in use'))),
      );
    });

    test('District Lead can update operational fields for their assigned district', () async {
      final container = createContainer(currentUser: khordhaLeadUser);
      addTearDown(container.dispose);

      final service = container.read(districtsServiceProvider);
      final khordha = await service.fetchDistrictByIdOrName('Khordha');
      expect(khordha, isNotNull);

      await service.updateDistrict(
        id: khordha!.id,
        headquarters: 'Bhubaneswar North',
        contactNumber: '9861011223',
        notes: 'Updated by District Lead',
      );

      final updated = await service.fetchDistrictByIdOrName('Khordha');
      expect(updated!.headquarters, equals('Bhubaneswar North'));
      expect(updated.contactNumber, equals('9861011223'));
      expect(updated.notes, equals('Updated by District Lead'));
    });

    test('District Lead is blocked from renaming or modifying status of their district', () async {
      final container = createContainer(currentUser: khordhaLeadUser);
      addTearDown(container.dispose);

      final service = container.read(districtsServiceProvider);
      final khordha = await service.fetchDistrictByIdOrName('Khordha');
      expect(khordha, isNotNull);

      // Renaming blocked
      expect(
        () => service.updateDistrict(
          id: khordha!.id,
          name: 'Altered District Name',
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('cannot alter the official district name'))),
      );

      // Code change blocked
      expect(
        () => service.updateDistrict(
          id: khordha!.id,
          code: 'OD-XYZ',
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('cannot alter the district code'))),
      );

      // Status change blocked
      expect(
        () => service.updateDistrict(
          id: khordha!.id,
          status: 'inactive',
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('cannot activate or deactivate'))),
      );
    });

    test('District Lead is blocked from touching other districts (cross-district isolation)', () async {
      final container = createContainer(currentUser: khordhaLeadUser);
      addTearDown(container.dispose);

      final service = container.read(districtsServiceProvider);
      final cuttack = await service.fetchDistrictByIdOrName('Cuttack');
      expect(cuttack, isNotNull);

      expect(
        () => service.updateDistrict(
          id: cuttack!.id,
          headquarters: 'Intruder Change',
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('Access denied'))),
      );
    });

    test('Master / Volunteer is blocked from modifying districts', () async {
      final container = createContainer(currentUser: volunteerUser);
      addTearDown(container.dispose);

      final service = container.read(districtsServiceProvider);
      final khordha = await service.fetchDistrictByIdOrName('Khordha');
      expect(khordha, isNotNull);

      expect(
        () => service.updateDistrict(
          id: khordha!.id,
          headquarters: 'Volunteer Change',
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('Access denied'))),
      );
    });
  });

  group('2. Meditation Center Management & Search / Filter', () {
    test('creates a center with all Phase 2.1 extended fields', () async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      final service = container.read(centersServiceProvider);

      final newCenter = await service.createCenter(
        const CenterModel(
          id: 'test-center-001',
          code: 'KHO-777',
          name: 'Patia Pyramid Dhyana Kendra',
          district: 'Khordha',
          block: 'Bhubaneswar Sadar',
          villageOrCity: 'Patia',
          address: 'Plot 45, Infocity Road',
          pinCode: '751024',
          contactPerson: 'Master Ramesh',
          contactNumber: '9437012345',
          email: 'patia.kendra@pssmo.org',
          centerType: 'Permanent Meditation Center',
          seatingCapacity: 120,
          openingTime: '05:30 AM',
          closingTime: '08:30 PM',
          regularMeditationDays: 'Daily',
          latitude: 20.3541,
          longitude: 85.8192,
          description: 'Spacious pyramid center with audio-visual meditation halls.',
          status: 'active',
        ),
      );

      expect(newCenter.code, equals('KHO-777'));
      expect(newCenter.name, equals('Patia Pyramid Dhyana Kendra'));
      expect(newCenter.district, equals('Khordha'));
      expect(newCenter.block, equals('Bhubaneswar Sadar'));
      expect(newCenter.pinCode, equals('751024'));
      expect(newCenter.seatingCapacity, equals(120));
      expect(newCenter.regularMeditationDays, equals('Daily'));
    });

    test('rejects duplicate center code', () async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      final service = container.read(centersServiceProvider);

      // Create first center
      await service.createCenter(
        const CenterModel(
          id: 'code-test-1',
          code: 'KHO-888',
          name: 'Center One',
          district: 'Khordha',
        ),
      );

      // Attempt to create second center with identical code
      expect(
        () => service.createCenter(
          const CenterModel(
            id: 'code-test-2',
            code: 'KHO-888',
            name: 'Center Two',
            district: 'Khordha',
          ),
        ),
        throwsA(isA<DatabaseFailure>().having((e) => e.message, 'message', contains('already in use'))),
      );
    });

    test('filters centers by district, block, centerType, status and text search', () async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      final service = container.read(centersServiceProvider);

      await service.createCenter(
        const CenterModel(
          id: 'filter-test-1',
          code: 'CUT-101',
          name: 'Barabati Dhyana Kendra',
          district: 'Cuttack',
          block: 'Cuttack City',
          centerType: 'Permanent Meditation Center',
          status: 'active',
        ),
      );

      await service.createCenter(
        const CenterModel(
          id: 'filter-test-2',
          code: 'CUT-102',
          name: 'Choudwar Dhyana Kendra',
          district: 'Cuttack',
          block: 'Choudwar',
          centerType: 'Community Meditation Space',
          status: 'under_construction',
        ),
      );

      // Filter by district
      final cuttackCenters = await service.fetchCenters(filter: const CentersFilter(district: 'Cuttack'));
      expect(cuttackCenters.any((c) => c.code == 'CUT-101'), isTrue);
      expect(cuttackCenters.any((c) => c.code == 'CUT-102'), isTrue);

      // Filter by block
      final choudwar = await service.fetchCenters(filter: const CentersFilter(district: 'Cuttack', block: 'Choudwar'));
      expect(choudwar.length, equals(1));
      expect(choudwar.first.code, equals('CUT-102'));

      // Filter by status
      final activeCuttack = await service.fetchCenters(filter: const CentersFilter(district: 'Cuttack', status: 'active'));
      expect(activeCuttack.any((c) => c.code == 'CUT-101'), isTrue);
      expect(activeCuttack.any((c) => c.code == 'CUT-102'), isFalse);

      // Search query matches code
      final searchCode = await service.fetchCenters(filter: const CentersFilter(searchQuery: 'CUT-101'));
      expect(searchCode.length, equals(1));
      expect(searchCode.first.name, equals('Barabati Dhyana Kendra'));
    });

    test('alphabetical sorting returns centers in A-Z order', () async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      final service = container.read(centersServiceProvider);

      final alphaList = await service.fetchCenters(filter: const CentersFilter(sortAlphabetical: true));
      for (int i = 0; i < alphaList.length - 1; i++) {
        expect(alphaList[i].name.toLowerCase().compareTo(alphaList[i + 1].name.toLowerCase()), lessThanOrEqualTo(0));
      }
    });
  });

  group('3. Centre In-Charge Assignment Workflow & Rules', () {
    test('State Admin assigns Centre In-charge to a Kendra', () async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      final service = container.read(centersServiceProvider);
      final center = await service.createCenter(
        const CenterModel(
          id: 'assign-kendra-01',
          code: 'KHO-901',
          name: 'Infocity Kendra',
          district: 'Khordha',
        ),
      );

      await service.assignCenterIncharge(
        centerId: center.id,
        inchargeId: eligibleInchargeUser.id,
        notes: 'Assigned as In-Charge for Infocity',
      );

      final updatedCenter = await service.fetchCenterById(center.id);
      expect(updatedCenter!.inchargeId, equals(eligibleInchargeUser.id));
      expect(updatedCenter.inchargeName, equals(eligibleInchargeUser.fullName));

      // Check user profile assignment
      final user = container.read(demoAdminUsersProvider).firstWhere((u) => u.id == eligibleInchargeUser.id);
      expect(user.assignedCenterId, equals(center.id));

      // Verify assignment history
      final history = await service.fetchCenterAssignments(center.id);
      expect(history.length, equals(1));
      expect(history.first.inchargeId, equals(eligibleInchargeUser.id));
      expect(history.first.isActive, isTrue);
    });

    test('District Lead can assign Centre In-charge within their own district', () async {
      final container = createContainer(currentUser: khordhaLeadUser);
      addTearDown(container.dispose);

      final service = container.read(centersServiceProvider);
      final center = await service.createCenter(
        const CenterModel(
          id: 'assign-kendra-02',
          code: 'KHO-902',
          name: 'Old Town Kendra',
          district: 'Khordha',
        ),
      );

      await service.assignCenterIncharge(
        centerId: center.id,
        inchargeId: secondInchargeUser.id,
        notes: 'Assigned by District Lead',
      );

      final updatedCenter = await service.fetchCenterById(center.id);
      expect(updatedCenter!.inchargeId, equals(secondInchargeUser.id));
    });

    test('District Lead is denied assigning in-charge to a center in another district', () async {
      final container = createContainer(currentUser: cuttackLeadUser); // Cuttack Lead
      addTearDown(container.dispose);

      const center = CenterModel(
        id: 'assign-kendra-03',
        code: 'KHO-903',
        name: 'Khordha Center',
        district: 'Khordha', // Khordha center!
      );
      container.read(demoCentersProvider.notifier).addCenter(center);
      final service = container.read(centersServiceProvider);

      expect(
        () => service.assignCenterIncharge(
          centerId: center.id,
          inchargeId: eligibleInchargeUser.id,
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('District Leads can assign Center In-charges only within'))),
      );
    });

    test('enforces that candidate must hold CENTRE_IN_CHARGE role', () async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      final service = container.read(centersServiceProvider);
      final center = await service.createCenter(
        const CenterModel(
          id: 'assign-kendra-04',
          code: 'KHO-904',
          name: 'Role Validation Center',
          district: 'Khordha',
        ),
      );

      // Attempt to assign a user who is a volunteer
      expect(
        () => service.assignCenterIncharge(
          centerId: center.id,
          inchargeId: volunteerUser.id,
        ),
        throwsA(isA<DatabaseFailure>().having((e) => e.message, 'message', contains('CENTRE_IN_CHARGE role'))),
      );
    });

    test('enforces Single Active Center rule: user cannot be assigned to multiple active centers', () async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      final service = container.read(centersServiceProvider);

      final centerA = await service.createCenter(
        const CenterModel(
          id: 'multi-kendra-A',
          code: 'KHO-905',
          name: 'Center Alpha',
          district: 'Khordha',
        ),
      );

      final centerB = await service.createCenter(
        const CenterModel(
          id: 'multi-kendra-B',
          code: 'KHO-906',
          name: 'Center Beta',
          district: 'Khordha',
        ),
      );

      // Assign to Center A
      await service.assignCenterIncharge(
        centerId: centerA.id,
        inchargeId: eligibleInchargeUser.id,
      );

      // Attempting to assign to Center B while Center A is still active must fail
      expect(
        () => service.assignCenterIncharge(
          centerId: centerB.id,
          inchargeId: eligibleInchargeUser.id,
        ),
        throwsA(isA<DatabaseFailure>().having((e) => e.message, 'message', contains('already in charge of another active center'))),
      );
    });

    test('blocks self-assignment by District Lead', () async {
      final container = createContainer(currentUser: khordhaLeadUser);
      addTearDown(container.dispose);

      final service = container.read(centersServiceProvider);
      final center = await service.createCenter(
        const CenterModel(
          id: 'self-assign-kendra',
          code: 'KHO-907',
          name: 'Self Assign Center',
          district: 'Khordha',
        ),
      );

      expect(
        () => service.assignCenterIncharge(
          centerId: center.id,
          inchargeId: khordhaLeadUser.id,
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('Self-assignment is not permitted'))),
      );
    });

    test('removes in-charge and preserves historical audit trail', () async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      final service = container.read(centersServiceProvider);
      final center = await service.createCenter(
        const CenterModel(
          id: 'remove-kendra',
          code: 'KHO-908',
          name: 'Removal Test Kendra',
          district: 'Khordha',
        ),
      );

      await service.assignCenterIncharge(
        centerId: center.id,
        inchargeId: secondInchargeUser.id,
      );

      // Remove in-charge
      await service.removeCenterIncharge(
        centerId: center.id,
        reason: 'Transferred to another assignment',
      );

      final updated = await service.fetchCenterById(center.id);
      expect(updated!.inchargeId, isNull);
      expect(updated.inchargeName, isNull);

      final history = await service.fetchCenterAssignments(center.id);
      expect(history.first.isActive, isFalse);
    });
  });

  group('4. Centre In-Charge Permissions & Boundaries', () {
    test('Centre In-charge can edit operational details of their assigned center', () async {
      const center = CenterModel(
        id: 'incharge-edit-center',
        code: 'KHO-909',
        name: 'Incharge Edit Kendra',
        district: 'Khordha',
        inchargeId: 'incharge-001',
        seatingCapacity: 40,
        meditationTimings: '6:00 AM',
      );

      final container = createContainer(
        currentUser: eligibleInchargeUser.copyWith(assignedCenterId: center.id),
      );
      addTearDown(container.dispose);

      container.read(demoCentersProvider.notifier).addCenter(center);
      final service = container.read(centersServiceProvider);

      final updated = await service.updateCenter(
        center.copyWith(
          seatingCapacity: 80,
          meditationTimings: '5:30 AM & 6:30 PM',
          address: 'Updated Street Address',
        ),
      );

      expect(updated.seatingCapacity, equals(80));
      expect(updated.meditationTimings, equals('5:30 AM & 6:30 PM'));
      expect(updated.address, equals('Updated Street Address'));
    });

    test('Centre In-charge cannot change center status or transfer to another district', () async {
      const center = CenterModel(
        id: 'incharge-restricted-center',
        code: 'KHO-910',
        name: 'Restricted Operations Center',
        district: 'Khordha',
        inchargeId: 'incharge-001',
        status: 'active',
      );

      final container = createContainer(
        currentUser: eligibleInchargeUser.copyWith(assignedCenterId: center.id),
      );
      addTearDown(container.dispose);

      container.read(demoCentersProvider.notifier).addCenter(center);
      final service = container.read(centersServiceProvider);

      // Attempt to change status to inactive
      expect(
        () => service.updateCenter(center.copyWith(status: 'inactive')),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('cannot modify the center operational status'))),
      );

      // Attempt to change district to Puri
      expect(
        () => service.updateCenter(center.copyWith(district: 'Puri')),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('cannot transfer a center to another district'))),
      );
    });

    test('Centre In-charge cannot edit a center they are not assigned to', () async {
      const unassignedCenter = CenterModel(
        id: 'unassigned-center',
        code: 'KHO-911',
        name: 'Other Center',
        district: 'Khordha',
        inchargeId: 'someone-else',
      );

      final container = createContainer(
        currentUser: eligibleInchargeUser.copyWith(assignedCenterId: 'different-center'),
      );
      addTearDown(container.dispose);

      container.read(demoCentersProvider.notifier).addCenter(unassignedCenter);
      final service = container.read(centersServiceProvider);

      expect(
        () => service.updateCenter(unassignedCenter.copyWith(seatingCapacity: 100)),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('can edit only their assigned center'))),
      );
    });

    test('Master / Volunteer cannot create or edit centers', () async {
      final container = createContainer(currentUser: volunteerUser);
      addTearDown(container.dispose);

      final service = container.read(centersServiceProvider);

      expect(
        () => service.createCenter(
          const CenterModel(
            id: 'vol-center-create',
            name: 'Volunteer Kendra',
            district: 'Khordha',
          ),
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('Access denied'))),
      );
    });
  });

  group('5. UI & Widget Rendering Tests', () {
    testWidgets('DistrictsScreen renders district list and State Admin summary', (tester) async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: DistrictsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Districts (ଜିଲ୍ଲା ସଂଯୋଜନା)'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget); // Search bar
      expect(find.text('All 30'), findsOneWidget);
      expect(find.text('Add District'), findsOneWidget); // State Admin FAB
      expect(find.textContaining('Khordha'), findsWidgets);
    });

    testWidgets('DistrictDetailScreen displays headquarters, lead, and centers list', (tester) async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      final testDistrict = DistrictModel.demoDistricts().firstWhere((d) => d.name.contains('Khordha'));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: DistrictDetailScreen(district: testDistrict),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.textContaining('Khordha'), findsWidgets);
      expect(find.text('Headquarters: '), findsOneWidget);
      expect(find.text('District Lead (ଜିଲ୍ଲା ସଂଯୋଜକ)'), findsOneWidget);
      expect(find.textContaining('Kendras in Khordha'), findsOneWidget);
    });

    testWidgets('CentersScreen renders summary cards and center code badge', (tester) async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: CentersScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Dhyana Kendras (କେନ୍ଦ୍ର)'), findsOneWidget);
      expect(find.text('Total Centers'), findsOneWidget);
      expect(find.text('Filters & Sorting'), findsOneWidget);
      expect(find.text('Add Center'), findsOneWidget); // State Admin FAB
    });

    testWidgets('AssignInchargeDialog opens and displays eligible candidates', (tester) async {
      final container = createContainer(currentUser: stateAdminUser);
      addTearDown(container.dispose);

      const center = CenterModel(
        id: 'dialog-center-01',
        code: 'KHO-333',
        name: 'Infocity Dhyana Kendra',
        district: 'Khordha',
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: AssignInchargeDialog(center: center),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Assign Centre In-Charge'), findsOneWidget);
      expect(find.text('Infocity Dhyana Kendra'), findsOneWidget);
      expect(find.text('Assignment Notes (Optional)'), findsOneWidget);
      expect(find.text('Assign In-Charge'), findsOneWidget);
    });
  });
}
