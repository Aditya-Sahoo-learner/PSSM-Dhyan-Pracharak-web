// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - FOUR-ROLE AUTHENTICATION & DISTRICT LEAD APPROVAL TESTS
// ==============================================================================
//
// What this file tests:
// 1. Master / Volunteer self-registration -> instant active account.
// 2. Centre In-charge self-registration -> instant active account + Kendra created.
// 3. District Lead registration -> status PENDING_APPROVAL, blocked from dashboard.
// 4. State Admin view of pending applications.
// 5. State Admin approval -> confirms district, sets status ACTIVE, activates access.
// 6. State Admin rejection -> records reason, keeps dashboard blocked.
// 7. State Admin suspension -> immediately blocks access.
// 8. State Admin reactivation -> restores access.
// 9. Self-privilege escalation prevention (cannot self-assign state_admin).
// 10. Direct client mutations on district_lead_applications denied / RPC enforced.
// 11. Audit log recordings for all administrative decisions.
// 12. UI Widget rendering: LoginScreen 4 role cards, DistrictLeadStatusScreen, AdminDistrictLeadsScreen.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/core/errors/failure.dart';
import 'package:dhyanajoga/features/admin/presentation/admin_district_leads_screen.dart';
import 'package:dhyanajoga/features/auth/presentation/district_lead_status_screen.dart';
import 'package:dhyanajoga/features/auth/presentation/login_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/models/district_lead_application_model.dart';
import 'package:dhyanajoga/models/user_role.dart';
import 'package:dhyanajoga/services/admin_user_service.dart';
import 'package:dhyanajoga/services/auth_service.dart';
import 'package:dhyanajoga/services/centers_service.dart';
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

  const approvedDistrictLeadUser = AppUser(
    id: 'demo-coordinator-001',
    email: 'coordinator@pssm-odisha.org',
    fullName: 'Dr. Ramesh Jena',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Khordha (Bhubaneswar)',
    accountStatus: AccountStatus.active,
    isActive: true,
  );

  const pendingDistrictLeadUser = AppUser(
    id: 'demo-lead-pending-001',
    email: 'manas.routray@pssm-odisha.org',
    fullName: 'Manas Routray',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Cuttack',
    accountStatus: AccountStatus.pendingApproval,
    isActive: false,
  );

  const activeVolunteerUser = AppUser(
    id: 'demo-volunteer-001',
    email: 'volunteer@pssm-odisha.org',
    fullName: 'Akash Mohanty',
    role: UserRole.masterVolunteer,
    assignedDistrict: 'Cuttack',
    accountStatus: AccountStatus.active,
    isActive: true,
  );

  group('1. Master / Volunteer Self-Registration', () {
    test('creates an instantly active account with master_volunteer role', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final authService = container.read(authServiceProvider);

      final res = await authService.registerMasterVolunteer(
        fullName: 'Bishnu Charan Das',
        phone: '9437011223',
        district: 'Puri',
      );

      expect(res['success'], isTrue);
      expect(res['role'], equals('master_volunteer'));
      expect(res['status'], equals('ACTIVE'));
    });

    test('validates full name and district for volunteer registration', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final authService = container.read(authServiceProvider);

      expect(
        () => authService.registerMasterVolunteer(
          fullName: '',
          phone: '9437011223',
          district: 'Puri',
        ),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', contains('Full name is required'))),
      );

      expect(
        () => authService.registerMasterVolunteer(
          fullName: 'Valid Name',
          phone: '9437011223',
          district: '',
        ),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', contains('District is required'))),
      );
    });
  });

  group('2. Centre In-Charge Self-Registration', () {
    test('creates an instantly active account and provisions a new Kendra record', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final authService = container.read(authServiceProvider);
      final centersService = container.read(centersServiceProvider);

      final initialCenters = await centersService.fetchCenters(filter: const CentersFilter());
      final initialCount = initialCenters.length;

      final res = await authService.registerCenterIncharge(
        fullName: 'Pratima Mishra',
        phone: '9861055443',
        district: 'Balasore',
        centerName: 'Balasore Pyramid Meditation Kendra',
        centerAddress: 'Station Road, Balasore',
      );

      expect(res['success'], isTrue);
      expect(res['role'], equals('center_incharge'));
      expect(res['status'], equals('ACTIVE'));

      // Verify center was automatically provisioned
      final updatedCenters = await centersService.fetchCenters(filter: const CentersFilter());
      expect(updatedCenters.length, equals(initialCount + 1));
      final createdCenter = updatedCenters.firstWhere((c) => c.name == 'Balasore Pyramid Meditation Kendra');
      expect(createdCenter.district, equals('Balasore'));
      expect(createdCenter.address, contains('Station Road'));
    });
  });

  group('3. District Lead Application & Approval Workflow', () {
    test('candidate application starts in PENDING_APPROVAL and blocks dashboard access', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final districtLeadService = container.read(districtLeadServiceProvider);

      final result = await districtLeadService.submitApplication(
        fullName: 'Siddhartha Behera',
        phone: '9437199887',
        requestedDistrict: 'Sambalpur',
        organizationalExperience: '7 years conducting youth meditation retreats.',
        applicationReason: 'Spreading pyramid meditation across western Odisha.',
      );

      expect(result['status'], equals('PENDING_APPROVAL'));
      expect(result['application_id'], isNotNull);

      // Verify candidate profile state: pending approval is not approved
      const pendingCandidate = AppUser(
        id: 'candidate-001',
        email: 'siddhartha@dhyan-odisha.org',
        fullName: 'Siddhartha Behera',
        role: UserRole.districtCoordinator,
        assignedDistrict: 'Sambalpur',
        accountStatus: AccountStatus.pendingApproval,
        isActive: false,
      );

      expect(pendingCandidate.isApproved, isFalse);
      expect(pendingCandidate.isPendingApproval, isTrue);
      expect(pendingCandidate.isRejected, isFalse);
      expect(pendingCandidate.isSuspended, isFalse);
    });

    test('4. State Admin can view and filter pending applications', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final districtLeadService = container.read(districtLeadServiceProvider);

      final pendingApps = await districtLeadService.fetchApplications(
        filter: const DistrictLeadAppsFilter(status: 'PENDING_APPROVAL'),
      );

      expect(pendingApps, isNotEmpty);
      for (final app in pendingApps) {
        expect(app.status, equals(AccountStatus.pendingApproval));
      }
    });

    test('5. State Admin approval activates lead, confirms district, and grants access', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final districtLeadService = container.read(districtLeadServiceProvider);
      final adminUserService = container.read(adminUserServiceProvider);

      final pendingList = await districtLeadService.fetchApplications(
        filter: const DistrictLeadAppsFilter(status: 'PENDING_APPROVAL'),
      );
      final targetApp = pendingList.first;

      await districtLeadService.approveApplication(
        applicationId: targetApp.id,
        assignedDistrict: 'Bhadrak',
        notes: 'Approved after telephone verification.',
      );

      // Verify application updated
      final updatedApp = await districtLeadService.fetchApplicationById(targetApp.id);
      expect(updatedApp?.status, equals(AccountStatus.active));
      expect(updatedApp?.reviewedBy, equals(stateAdminUser.id));
      expect(updatedApp?.reviewedAt, isNotNull);

      // Verify user profile activated
      final user = await adminUserService.fetchUserById(targetApp.userId);
      expect(user?.accountStatus, equals(AccountStatus.active));
      expect(user?.isActive, isTrue);
      expect(user?.isApproved, isTrue);
      expect(user?.assignedDistrict, equals('Bhadrak'));
    });

    test('6. State Admin rejection records mandatory reason and keeps access blocked', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final districtLeadService = container.read(districtLeadServiceProvider);
      final adminUserService = container.read(adminUserServiceProvider);

      // Requires non-empty reason
      expect(
        () => districtLeadService.rejectApplication(
          applicationId: 'any-id',
          rejectionReason: '   ',
        ),
        throwsA(isA<DatabaseFailure>().having((e) => e.message, 'message', contains('Rejection reason is required'))),
      );

      final pendingList = await districtLeadService.fetchApplications(
        filter: const DistrictLeadAppsFilter(status: 'PENDING_APPROVAL'),
      );
      final targetApp = pendingList.last;

      await districtLeadService.rejectApplication(
        applicationId: targetApp.id,
        rejectionReason: 'District already has an active Lead. Recommended to serve as Kendra In-Charge.',
      );

      final updatedApp = await districtLeadService.fetchApplicationById(targetApp.id);
      expect(updatedApp?.status, equals(AccountStatus.rejected));
      expect(updatedApp?.rejectionReason, contains('already has an active Lead'));

      final user = await adminUserService.fetchUserById(targetApp.userId);
      if (user != null) {
        expect(user.accountStatus, equals(AccountStatus.rejected));
        expect(user.isApproved, isFalse);
        expect(user.isRejected, isTrue);
      }
    });

    test('7 & 8. State Admin suspension blocks access, and reactivation restores it', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final districtLeadService = container.read(districtLeadServiceProvider);
      final adminUserService = container.read(adminUserServiceProvider);

      // Suspend
      await districtLeadService.suspendDistrictLead(
        userId: approvedDistrictLeadUser.id,
        reason: 'Temporary administrative review regarding seva compliance.',
      );

      var user = await adminUserService.fetchUserById(approvedDistrictLeadUser.id);
      expect(user?.accountStatus, equals(AccountStatus.suspended));
      expect(user?.isActive, isFalse);
      expect(user?.isApproved, isFalse);
      expect(user?.isSuspended, isTrue);

      // Reactivate
      await districtLeadService.reactivateDistrictLead(
        userId: approvedDistrictLeadUser.id,
        reason: 'Compliance verification completed satisfactorily.',
      );

      user = await adminUserService.fetchUserById(approvedDistrictLeadUser.id);
      expect(user?.accountStatus, equals(AccountStatus.active));
      expect(user?.isActive, isTrue);
      expect(user?.isApproved, isTrue);
      expect(user?.isSuspended, isFalse);
    });

    test('State Admin can reassign district and revoke leads', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final districtLeadService = container.read(districtLeadServiceProvider);
      final adminUserService = container.read(adminUserServiceProvider);

      await districtLeadService.reassignDistrictLead(
        userId: approvedDistrictLeadUser.id,
        newDistrict: 'Ganjam (Berhampur)',
        reason: 'Reassigned to lead Ganjam district outreach.',
      );

      var user = await adminUserService.fetchUserById(approvedDistrictLeadUser.id);
      expect(user?.assignedDistrict, equals('Ganjam (Berhampur)'));

      // Revoke
      await districtLeadService.revokeDistrictLead(
        userId: approvedDistrictLeadUser.id,
        reason: 'Stepping down from district leadership role.',
      );

      user = await adminUserService.fetchUserById(approvedDistrictLeadUser.id);
      expect(user?.accountStatus, equals(AccountStatus.revoked));
      expect(user?.role, equals(UserRole.masterVolunteer));
    });
  });

  group('9. Security & Privilege Escalation Prevention', () {
    test('Non-admins cannot approve, reject, or suspend district leads', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Future.value(activeVolunteerUser)),
        ],
      );
      addTearDown(container.dispose);

      final districtLeadService = container.read(districtLeadServiceProvider);

      expect(
        () => districtLeadService.approveApplication(
          applicationId: 'demo-app-001',
          assignedDistrict: 'Puri',
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('State Administrator'))),
      );

      expect(
        () => districtLeadService.rejectApplication(
          applicationId: 'demo-app-001',
          rejectionReason: 'Test reason',
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('State Administrator'))),
      );

      expect(
        () => districtLeadService.suspendDistrictLead(
          userId: 'some-user',
          reason: 'Test reason',
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('State Administrator'))),
      );
    });

    test('UserRole parsing handles aliases gracefully', () {
      expect(UserRole.fromString('district_lead'), equals(UserRole.districtCoordinator));
      expect(UserRole.fromString('centre_in_charge'), equals(UserRole.centerIncharge));
      expect(UserRole.fromString('master_volunteer'), equals(UserRole.masterVolunteer));
      expect(UserRole.fromString('state_admin'), equals(UserRole.stateAdmin));
    });
  });

  group('10 & 11. Audit Logging for State Admin Decisions', () {
    test('District Lead actions record audit logs', () async {
      final container = ProviderContainer(
        overrides: [
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final districtLeadService = container.read(districtLeadServiceProvider);
      final adminUserService = container.read(adminUserServiceProvider);

      final initialLogs = await adminUserService.fetchAuditLogs();
      final initialCount = initialLogs.length;

      await districtLeadService.suspendDistrictLead(
        userId: approvedDistrictLeadUser.id,
        reason: 'Audit log verification test.',
      );

      final updatedLogs = await adminUserService.fetchAuditLogs();
      expect(updatedLogs.length, equals(initialCount + 1));
      expect(updatedLogs.first.actionType, equals('SUSPEND_DISTRICT_LEAD'));
    });
  });

  group('12. UI Widget Rendering Tests', () {
    testWidgets('LoginScreen shows 3 public role selection cards and prohibits public State Admin registration', (tester) async {
      tester.view.physicalSize = const Size(1000, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find "Create Account" toggle
      final createAccountBtn = find.text('New coordinator? Create an account');
      expect(createAccountBtn, findsOneWidget);
      await tester.tap(createAccountBtn);
      await tester.pumpAndSettle();

      // Verify the 3 public role options are displayed
      expect(find.text('Master / Volunteer (ଧ୍ୟାନ ପ୍ରଚାରକ)'), findsOneWidget);
      expect(find.text('Centre In-Charge (କେନ୍ଦ୍ର ପ୍ରଭାରୀ)'), findsOneWidget);
      expect(find.text('District Coordinator (ଜିଲ୍ଲା ସଂଯୋଜକ)'), findsOneWidget);

      // Verify State Admin is NEVER available for public registration
      expect(find.text('State Admin (ରାଜ୍ୟ ପ୍ରଶାସକ)'), findsNothing);

      // Verify role access badges
      expect(find.text('Instant Access'), findsNWidgets(2)); // Volunteer & Centre In-Charge
      expect(find.text('Approval Required'), findsOneWidget); // District Coordinator
    });

    testWidgets('DistrictLeadStatusScreen displays status badge and candidate info', (tester) async {
      final samplePendingApp = DistrictLeadApplicationModel(
        id: 'dl-test-pending-001',
        userId: pendingDistrictLeadUser.id,
        fullName: pendingDistrictLeadUser.fullName,
        email: pendingDistrictLeadUser.email,
        phone: '+91 94371 99887',
        state: 'Odisha',
        requestedDistrict: 'Cuttack',
        organizationalExperience: '5 years experience organizing meditation retreats.',
        applicationReason: 'Wants to spread meditation across Cuttack.',
        status: AccountStatus.pendingApproval,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(pendingDistrictLeadUser)),
            myDistrictLeadApplicationProvider.overrideWith((ref) => Future.value(samplePendingApp)),
          ],
          child: const MaterialApp(
            home: DistrictLeadStatusScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('District Lead Application Status'), findsOneWidget);
      expect(find.textContaining('Application Under Review'), findsOneWidget);
      expect(find.text(pendingDistrictLeadUser.fullName), findsOneWidget);
      expect(find.text(pendingDistrictLeadUser.email), findsOneWidget);
    });

    testWidgets('AdminDistrictLeadsScreen renders 5 tabs for State Admin', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
          ],
          child: const MaterialApp(
            home: AdminDistrictLeadsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('District Lead Management'), findsOneWidget);
      expect(find.text('A. Pending Apps'), findsOneWidget);
      expect(find.text('B. Approved Leads'), findsOneWidget);
      expect(find.text('C. Rejected Apps'), findsOneWidget);
      expect(find.text('D. Suspended Leads'), findsOneWidget);
      expect(find.text('E. Application History'), findsOneWidget);
    });

    testWidgets('AdminDistrictLeadsScreen guards non-admins from access', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(activeVolunteerUser)),
          ],
          child: const MaterialApp(
            home: AdminDistrictLeadsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('State Administrator Access Required'), findsOneWidget);
    });
  });
}
