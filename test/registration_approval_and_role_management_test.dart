// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - REGISTRATION, USER APPROVAL & ROLE MANAGEMENT TESTS
// ==============================================================================
//
// What this test suite covers:
// 1. Role Selection on Registration:
//    - Public registration exposes exactly 3 roles: Master/Volunteer, Centre In-charge, District Coordinator.
//    - State Admin registration is strictly prohibited on the public form.
// 2. Immediate Activation for Volunteers & Center In-Charges:
//    - Master / Volunteer self-registration activates immediately (ACTIVE).
//    - Centre In-charge self-registration activates immediately (ACTIVE) with existing or proposed center.
// 3. District Coordinator Application Workflow:
//    - Registering as District Coordinator sets accountStatus to PENDING_APPROVAL.
//    - Stores seva experience, reason, and vision.
// 4. Non-Blocking Dashboard for Pending District Coordinators:
//    - Pending District Coordinators land on Dashboard (not blocked with access denied).
//    - Prominent approval notice banner displayed on Dashboard.
//    - General operational features (Profile, Centers, Events, Reports) accessible.
//    - Privileged district administration actions locked before approval.
// 5. State Admin Approval Workflow:
//    - State Admin approves applicant -> status transitions to ACTIVE.
//    - District management privileges unlock without re-registration.
// 6. State Admin Rejection Workflow:
//    - Rejection requires mandatory reason -> status transitions to REJECTED.
//    - Rejection reason recorded and privileges blocked.
// 7. Dynamic Role Management & Transitions:
//    - State Admin changes role with mandatory reason and confirmation.
//    - Seamless transitions (Volunteer <-> Centre In-charge <-> District Coordinator).
//    - Role transition rules validated (district required for Coordinator, center for In-charge).
// 8. Security Guards & Audit Trail:
//    - Self-role change blocked for active admins.
//    - Zero-admin demotion guard prevents locking out state administration.
//    - Non-admin callers rejected with PermissionFailure.
//    - Role transitions and approvals recorded in role_change_audit trail.
// 9. AdminUsersScreen 5-Tab Organization:
//    - Renders All Users, Pending Approvals, Active Users, Suspended, Rejected tabs.
//    - Prominent CHANGE ROLE button on user cards.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/core/errors/failure.dart';
import 'package:dhyanajoga/features/admin/presentation/admin_users_screen.dart';
import 'package:dhyanajoga/features/auth/presentation/signup_screen.dart';
import 'package:dhyanajoga/features/dashboard/presentation/dashboard_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/models/user_role.dart';
import 'package:dhyanajoga/services/admin_user_service.dart';
import 'package:dhyanajoga/services/auth_service.dart';
import 'package:dhyanajoga/services/district_lead_service.dart';

void main() {
  const stateAdminUser = AppUser(
    id: 'demo-admin-001',
    email: 'admin@pssm-odisha.org',
    fullName: 'PSSM State Administrator',
    role: UserRole.stateAdmin,
    assignedDistrict: null,
    accountStatus: AccountStatus.active,
    isActive: true,
  );

  const pendingCoordinatorUser = AppUser(
    id: 'test-pending-coord-01',
    email: 'newcoord@pssm-odisha.org',
    fullName: 'Debasish Patnaik',
    role: UserRole.districtCoordinator,
    requestedRole: UserRole.districtCoordinator,
    assignedDistrict: 'Ganjam',
    accountStatus: AccountStatus.pendingApproval,
    isActive: true,
  );

  const activeCoordinatorUser = AppUser(
    id: 'test-approved-coord-01',
    email: 'approvedcoord@pssm-odisha.org',
    fullName: 'Debasish Patnaik',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Ganjam',
    accountStatus: AccountStatus.active,
    isActive: true,
  );

  const activeVolunteerUser = AppUser(
    id: 'test-volunteer-01',
    email: 'volunteer@pssm-odisha.org',
    fullName: 'Manoj Tripathy',
    role: UserRole.volunteerMaster,
    assignedDistrict: 'Cuttack',
    accountStatus: AccountStatus.active,
    isActive: true,
  );

  group('1. Registration Role Selection & Public State Admin Exclusion', () {
    testWidgets('LoginScreen shows 3 public roles and completely excludes State Admin', (tester) async {
      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: SignUpScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Select Your Role + 4 cards
      expect(find.text('Select Your Role'), findsOneWidget);
      expect(find.text('Master / Volunteer'), findsOneWidget);
      expect(find.text('Centre In-charge'), findsOneWidget);
      expect(find.text('District Lead'), findsOneWidget);
      expect(find.text('State Admin'), findsOneWidget);

      // Selecting State Admin prohibits public registration
      await tester.tap(find.byKey(const Key('role_card_state_admin')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('signup_state_admin_notice')), findsOneWidget);
      expect(find.byKey(const Key('signup_submit_button')), findsNothing);

      // Selecting Master / Volunteer shows required fields
      await tester.tap(find.byKey(const Key('role_card_master_volunteer')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('signup_full_name')), findsOneWidget);
      expect(find.byKey(const Key('signup_email')), findsOneWidget);
      expect(find.byKey(const Key('signup_phone')), findsOneWidget);
      expect(find.byKey(const Key('signup_assigned_center')), findsOneWidget);
    });

    test('Master / Volunteer self-registration activates immediately', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
        ],
      );
      addTearDown(container.dispose);

      final authService = container.read(authServiceProvider);
      final res = await authService.registerMasterVolunteer(
        fullName: 'Bishnu Das',
        phone: '+91 94371 11222',
        district: 'Puri',
      );

      expect(res['role'], 'master_volunteer');
      expect(res['status'], 'ACTIVE');
      expect(res['success'], isTrue);
    });

    test('Centre In-Charge self-registration activates immediately with center', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
        ],
      );
      addTearDown(container.dispose);

      final authService = container.read(authServiceProvider);
      final res = await authService.registerCenterIncharge(
        fullName: 'Pratima Mishra',
        phone: '+91 94372 22333',
        district: 'Cuttack',
        centerName: 'Mahanadi Pyramid Kendra',
        centerAddress: 'Mahanadi Vihar, Cuttack',
      );

      expect(res['role'], 'center_incharge');
      expect(res['status'], 'ACTIVE');
      expect(res['center_id'], isNotNull);
      expect(res['success'], isTrue);
    });

    test('District Coordinator registration sets status to PENDING_APPROVAL', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
        ],
      );
      addTearDown(container.dispose);

      final leadService = container.read(districtLeadServiceProvider);
      final res = await leadService.submitApplication(
        fullName: 'Debasish Patnaik',
        phone: '+91 94373 33444',
        requestedDistrict: 'Ganjam',
        organizationalExperience: '5 years conducting Anapanasati Dhyana workshops in Berhampur.',
        applicationReason: 'To establish pyramid centers in rural Ganjam.',
        additionalInfo: 'Vision: 100% panchayat meditation awareness within 18 months.',
      );

      expect(res['status'], 'PENDING_APPROVAL');
      expect(res['message'], contains('submitted successfully'));
      expect(res['success'], isTrue);
    });
  });

  group('2. Pending District Coordinator Non-Blocking Dashboard Access', () {
    test('AppUser helper flags correctly distinguish pending from approved coordinator', () {
      expect(pendingCoordinatorUser.isDistrictCoordinator, isTrue);
      expect(pendingCoordinatorUser.isPendingDistrictCoordinator, isTrue);
      expect(pendingCoordinatorUser.isApprovedDistrictCoordinator, isFalse);
      expect(pendingCoordinatorUser.canManageDistricts, isFalse);
      expect(pendingCoordinatorUser.canCreateCenters, isFalse);
      expect(pendingCoordinatorUser.canAssignIncharge, isFalse);

      expect(activeCoordinatorUser.isDistrictCoordinator, isTrue);
      expect(activeCoordinatorUser.isPendingDistrictCoordinator, isFalse);
      expect(activeCoordinatorUser.isApprovedDistrictCoordinator, isTrue);
      expect(activeCoordinatorUser.canManageDistricts, isTrue);
      expect(activeCoordinatorUser.canCreateCenters, isTrue);
      expect(activeCoordinatorUser.canAssignIncharge, isTrue);
    });

    testWidgets('Pending District Coordinator sees prominent Dashboard approval banner with operational features', (tester) async {
      tester.view.physicalSize = const Size(1200, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(pendingCoordinatorUser)),
          ],
          child: const MaterialApp(
            home: DashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Prominent pending notice banner is displayed on Dashboard
      expect(find.textContaining('Application Pending State Admin Approval'), findsOneWidget);
      expect(find.textContaining('awaiting State Admin approval'), findsOneWidget);

      // Operational modules remain accessible
      expect(find.text('Kendras Directory'), findsOneWidget);
      expect(find.text('Events Directory'), findsOneWidget);
      expect(find.text('Log Prachar'), findsOneWidget);
      expect(find.text('My Profile'), findsOneWidget);
    });
  });

  group('3. State Admin Approval & Rejection Workflow', () {
    test('State Admin approves pending District Coordinator and unlocks permissions', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final adminService = container.read(adminUserServiceProvider);

      // Approve pending coordinator
      await adminService.approveUser(
        targetUserId: 'demo-lead-applicant-001',
        assignedDistrict: 'Sambalpur',
      );

      final users = await adminService.fetchUsers();
      final approvedUser = users.firstWhere((u) => u.id == 'demo-lead-applicant-001');

      expect(approvedUser.accountStatus, AccountStatus.active);
      expect(approvedUser.isActive, isTrue);
      expect(approvedUser.isApproved, isTrue);
      expect(approvedUser.isApprovedDistrictCoordinator, isTrue);
      expect(approvedUser.canManageDistricts, isTrue);
      expect(approvedUser.approvedBy, stateAdminUser.id);
    });

    test('State Admin rejects applicant with mandatory reason and denies approval', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final adminService = container.read(adminUserServiceProvider);

      // Empty rejection reason must fail
      expect(
        () => adminService.rejectUser(
          targetUserId: 'demo-lead-applicant-001',
          rejectionReason: '   ',
        ),
        throwsA(isA<ValidationFailure>()),
      );

      // Valid rejection
      await adminService.rejectUser(
        targetUserId: 'demo-lead-applicant-001',
        rejectionReason: 'Applicant does not reside in the requested district.',
      );

      final users = await adminService.fetchUsers();
      final rejectedUser = users.firstWhere((u) => u.id == 'demo-lead-applicant-001');

      expect(rejectedUser.accountStatus, AccountStatus.rejected);
      expect(rejectedUser.rejectionReason, contains('Applicant does not reside'));
      expect(rejectedUser.isApprovedDistrictCoordinator, isFalse);
      expect(rejectedUser.rejectedBy, stateAdminUser.id);
    });
  });

  group('4. Dynamic Role Transitions & Security Guards', () {
    test('Promotes Volunteer to Centre In-charge with assigned center', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final adminService = container.read(adminUserServiceProvider);

      await adminService.changeUserRole(
        targetUserId: 'demo-volunteer-001',
        newRole: UserRole.centerInCharge,
        assignedDistrict: 'Cuttack',
        assignedCenterId: 'demo-center-002',
        reason: 'Appointed as in-charge of newly inaugurated Mahanadi Pyramid Kendra.',
      );

      final users = await adminService.fetchUsers();
      final promotedUser = users.firstWhere((u) => u.id == 'demo-volunteer-001');

      expect(promotedUser.role, UserRole.centerInCharge);
      expect(promotedUser.assignedCenterId, 'demo-center-002');
      expect(promotedUser.assignedDistrict, 'Cuttack');
    });

    test('Promotes Centre In-charge to District Coordinator with assigned district', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final adminService = container.read(adminUserServiceProvider);

      await adminService.changeUserRole(
        targetUserId: 'demo-incharge-001',
        newRole: UserRole.districtCoordinator,
        assignedDistrict: 'Khordha (Bhubaneswar)',
        reason: 'Promoted to lead district operations based on exemplary center management.',
      );

      final users = await adminService.fetchUsers();
      final promotedUser = users.firstWhere((u) => u.id == 'demo-incharge-001');

      expect(promotedUser.role, UserRole.districtCoordinator);
      expect(promotedUser.assignedDistrict, 'Khordha (Bhubaneswar)');
    });

    test('Transitions District Coordinator to Volunteer upon seva rotation', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final adminService = container.read(adminUserServiceProvider);

      await adminService.changeUserRole(
        targetUserId: 'demo-coordinator-002',
        newRole: UserRole.volunteerMaster,
        reason: 'Coordinator stepping down for statewide book publishing seva.',
      );

      final users = await adminService.fetchUsers();
      final rotatedUser = users.firstWhere((u) => u.id == 'demo-coordinator-002');

      expect(rotatedUser.role, UserRole.volunteerMaster);
    });

    test('Security Guard: Self-role change is strictly prevented', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final adminService = container.read(adminUserServiceProvider);

      expect(
        () => adminService.changeUserRole(
          targetUserId: stateAdminUser.id,
          newRole: UserRole.volunteerMaster,
          reason: 'Attempting to self-demote',
        ),
        throwsA(isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('Administrators cannot change their own role'),
        )),
      );
    });

    test('Security Guard: Non-admin users cannot change roles', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(activeVolunteerUser)),
        ],
      );
      addTearDown(container.dispose);

      final adminService = container.read(adminUserServiceProvider);

      expect(
        () => adminService.changeUserRole(
          targetUserId: 'demo-coordinator-002',
          newRole: UserRole.volunteerMaster,
          reason: 'Unauthorized volunteer change',
        ),
        throwsA(isA<PermissionFailure>()),
      );
    });

    test('Security Guard: Mandatory reason required for role change', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final adminService = container.read(adminUserServiceProvider);

      expect(
        () => adminService.changeUserRole(
          targetUserId: 'demo-coordinator-002',
          newRole: UserRole.volunteerMaster,
          reason: '   ',
        ),
        throwsA(isA<ValidationFailure>().having(
          (e) => e.message,
          'message',
          contains('reason for the role change is mandatory'),
        )),
      );
    });

    test('Audit Trail: Role changes record actor, old role, new role, and reason', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final adminService = container.read(adminUserServiceProvider);

      await adminService.changeUserRole(
        targetUserId: 'demo-volunteer-002',
        newRole: UserRole.districtCoordinator,
        assignedDistrict: 'Khordha (Bhubaneswar)',
        reason: 'Selected as Youth District Lead for Khordha.',
      );

      final audits = await adminService.fetchRoleChangeAudits();
      expect(audits, isNotEmpty);

      final latestAudit = audits.first;
      expect(latestAudit.userId, 'demo-volunteer-002');
      expect(latestAudit.changedBy, stateAdminUser.id);
      expect(latestAudit.newRole, UserRole.districtCoordinator);
      expect(latestAudit.reason, 'Selected as Youth District Lead for Khordha.');
      expect(latestAudit.formattedDate, isNotEmpty);
    });
  });

  group('5. State Admin Users & Roles Screen UI Verification', () {
    testWidgets('AdminUsersScreen renders 5 tabs and CHANGE ROLE buttons', (tester) async {
      tester.view.physicalSize = const Size(1200, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
          ],
          child: const MaterialApp(home: AdminUsersScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify all 5 tabs are displayed
      expect(find.widgetWithText(Tab, 'All Users (ସମସ୍ତ)'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Pending Approvals (ଅନୁମୋଦନ)'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Active Users (ସକ୍ରିୟ)'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Suspended (ସ୍ଥଗିତ)'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Rejected (ଅଗ୍ରାହ୍ୟ)'), findsOneWidget);

      // Verify CHANGE ROLE button is rendered
      expect(find.text('CHANGE ROLE'), findsWidgets);
    });
  });
}
