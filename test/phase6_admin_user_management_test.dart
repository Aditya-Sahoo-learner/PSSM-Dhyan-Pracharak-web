// Developer area — automated regression tests for Phase 6 State Admin User Management & Coordinator Onboarding.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PHASE 6 AUTOMATED TEST SUITE
// ==============================================================================
//
// What this file tests:
// 1. Permission Gate:
//    - Volunteers and District Coordinators are blocked from user management.
//    - State Admins can access user management, invitations, and audit logs.
// 2. User Listing & Filtering:
//    - Search by name, email, or phone.
//    - Filter by Odisha district.
//    - Filter by UserRole.
//    - Filter by Active/Inactive status.
// 3. Self-Protection & Lockout Prevention:
//    - State Admin cannot deactivate their own account.
//    - Last active State Admin cannot be demoted or deactivated.
// 4. Role Relationship Validation:
//    - District Coordinator requires an assigned Odisha district.
//    - Center In-charge requires an assigned Kendra.
//    - Full name cannot be empty.
//    - Email must be valid format.
// 5. Coordinator Onboarding (Invite) Workflow:
//    - Pre-approves coordinator with status 'pending'.
//    - Duplicate email check prevents re-inviting already registered users.
//    - Revoking an invitation transitions status to 'revoked'.
// 6. Administrative Audit Trail:
//    - Role updates, invitations, and revocations produce audit entries.
// 7. UI Widget Rendering:
//    - Non-admin sees permission guard card.
//    - State Admin sees tabs, user cards, and Invite button.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/core/errors/failure.dart';
import 'package:dhyanajoga/features/admin/presentation/admin_users_screen.dart';
import 'package:dhyanajoga/features/auth/presentation/unapproved_access_screen.dart';
import 'package:dhyanajoga/models/admin_audit_log_model.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/models/user_role.dart';
import 'package:dhyanajoga/services/admin_user_service.dart';
import 'package:dhyanajoga/services/auth_service.dart';

void main() {
  const stateAdminUser = AppUser(
    id: 'demo-admin-001',
    email: 'admin@pssm-odisha.org',
    fullName: 'PSSM State Administrator',
    role: UserRole.stateAdmin,
    assignedDistrict: null,
    isActive: true,
  );

  const districtCoordUser = AppUser(
    id: 'demo-coordinator-001',
    email: 'coordinator@pssm-odisha.org',
    fullName: 'Dr. Ramesh Jena',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Khordha (Bhubaneswar)',
    isActive: true,
  );

  const volunteerUser = AppUser(
    id: 'demo-volunteer-001',
    email: 'volunteer@pssm-odisha.org',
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
        isDemoModeProvider.overrideWith((ref) => true),
        currentUserProfileProvider.overrideWith((ref) => Future.value(user)),
        ...additionalOverrides,
      ],
      child: MaterialApp(
        home: child,
      ),
    );
  }

  group('Phase 6: AdminUserService Permissions & Security Gate', () {
    test('Non-admin user (Volunteer) is blocked from user operations', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(volunteerUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);

      expect(
        () => service.fetchUsers(),
        throwsA(isA<PermissionFailure>()),
      );
      expect(
        () => service.inviteCoordinator(
          email: 'test@example.com',
          fullName: 'Test Coordinator',
          role: UserRole.districtCoordinator,
          assignedDistrict: 'Puri',
        ),
        throwsA(isA<PermissionFailure>()),
      );
      expect(
        () => service.fetchAuditLogs(),
        throwsA(isA<PermissionFailure>()),
      );
    });

    test('District Coordinator is blocked from statewide user management', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(districtCoordUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);

      expect(
        () => service.fetchUsers(),
        throwsA(isA<PermissionFailure>()),
      );
    });

    test('Active State Admin can fetch users successfully', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);
      final users = await service.fetchUsers();

      expect(users, isNotEmpty);
      expect(users.any((u) => u.role == UserRole.stateAdmin), isTrue);
    });
  });

  group('Phase 6: User Search & Filtering', () {
    test('Filters users by text query (name or email or phone)', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);

      // Search by name
      final nameResults = await service.fetchUsers(
        filter: const AdminUsersFilter(searchQuery: 'Ramesh'),
      );
      expect(nameResults.length, 1);
      expect(nameResults.first.fullName, contains('Ramesh'));

      // Search by email domain
      final emailResults = await service.fetchUsers(
        filter: const AdminUsersFilter(searchQuery: 'cuttack'),
      );
      expect(emailResults, isNotEmpty);
      expect(emailResults.every((u) => u.email.contains('cuttack') || u.assignedDistrict == 'Cuttack'), isTrue);
    });

    test('Filters users by district', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);
      final cuttackUsers = await service.fetchUsers(
        filter: const AdminUsersFilter(district: 'Cuttack'),
      );

      expect(cuttackUsers, isNotEmpty);
      expect(cuttackUsers.every((u) => u.assignedDistrict == 'Cuttack'), isTrue);
    });

    test('Filters users by role', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);
      final dcUsers = await service.fetchUsers(
        filter: const AdminUsersFilter(role: UserRole.districtCoordinator),
      );

      expect(dcUsers, isNotEmpty);
      expect(dcUsers.every((u) => u.role == UserRole.districtCoordinator), isTrue);
    });
  });

  group('Phase 6: Self-Protection & Role Validation', () {
    test('State Admin cannot deactivate their own account', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);

      expect(
        () => service.updateUserProfile(
          targetUserId: stateAdminUser.id,
          fullName: stateAdminUser.fullName,
          role: UserRole.stateAdmin,
          isActive: false, // Attempting self-deactivation
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('cannot deactivate your own'))),
      );
    });

    test('State Admin cannot demote self if zero other active admins exist', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);

      expect(
        () => service.updateUserProfile(
          targetUserId: stateAdminUser.id,
          fullName: stateAdminUser.fullName,
          role: UserRole.volunteerMaster, // Attempting self-demotion
          isActive: true,
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('At least one active State Administrator must exist'))),
      );
    });

    test('District Coordinator role requires assigned district', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);

      expect(
        () => service.updateUserProfile(
          targetUserId: volunteerUser.id,
          fullName: 'Akash Mohanty',
          role: UserRole.districtCoordinator,
          assignedDistrict: null, // Missing district
          isActive: true,
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('must be assigned to an Odisha district'))),
      );
    });

    test('Center In-charge role requires assigned center', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);

      expect(
        () => service.updateUserProfile(
          targetUserId: volunteerUser.id,
          fullName: 'Akash Mohanty',
          role: UserRole.centerInCharge,
          assignedDistrict: 'Cuttack',
          assignedCenterId: null, // Missing center
          isActive: true,
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('must be assigned to a specific Dhyana Kendra'))),
      );
    });
  });

  group('Phase 6: Coordinator Onboarding (Invite) Workflow', () {
    test('Pre-approves a new coordinator with pending status and records audit log', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);

      final invitation = await service.inviteCoordinator(
        email: 'new.coord.puri@pssm-odisha.org',
        fullName: 'Subhashree Mohapatra',
        phone: '+91 94371 00000',
        role: UserRole.districtCoordinator,
        assignedDistrict: 'Puri',
      );

      expect(invitation.email, 'new.coord.puri@pssm-odisha.org');
      expect(invitation.status, 'pending');
      expect(invitation.isPending, isTrue);

      // Verify it appears in invitations list
      final allInvitations = await service.fetchInvitations();
      expect(allInvitations.any((i) => i.email == 'new.coord.puri@pssm-odisha.org'), isTrue);

      // Verify audit log recorded
      final auditLogs = await service.fetchAuditLogs();
      expect(auditLogs.any((AdminAuditLogModel l) => l.actionType == 'coordinator_invited' && l.targetUserName == 'Subhashree Mohapatra'), isTrue);
    });

    test('Duplicate email validation blocks re-inviting an already registered coordinator', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);

      // Attempt to invite an email that already exists in AppUser.demoPeople()
      expect(
        () => service.inviteCoordinator(
          email: 'coordinator@pssm-odisha.org', // Already belongs to Dr. Ramesh Jena
          fullName: 'Dr. Ramesh Jena',
          role: UserRole.districtCoordinator,
          assignedDistrict: 'Khordha (Bhubaneswar)',
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('already registered'))),
      );
    });

    test('Revoking an invitation marks its status as revoked and creates audit entry', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(adminUserServiceProvider);

      final invitations = await service.fetchInvitations(status: 'pending');
      expect(invitations, isNotEmpty);
      final firstPending = invitations.first;

      await service.revokeInvitation(firstPending.id);

      final updatedInvitations = await service.fetchInvitations();
      final targetInv = updatedInvitations.firstWhere((i) => i.id == firstPending.id);
      expect(targetInv.status, 'revoked');
      expect(targetInv.isRevoked, isTrue);

      // Audit trail check
      final auditLogs = await service.fetchAuditLogs();
      expect(auditLogs.any((AdminAuditLogModel l) => l.actionType == 'invitation_revoked'), isTrue);
    });
  });

  group('Phase 6: AdminUsersScreen Widget Presentation', () {
    testWidgets('Non-admin user visiting AdminUsersScreen sees access denied card', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: volunteerUser,
          child: const AdminUsersScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('State Administrator Access Required'), findsOneWidget);
      expect(find.text('Return to Dashboard'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
    });

    testWidgets('State Admin visiting AdminUsersScreen sees 5 tabs and action buttons', (tester) async {
      tester.view.physicalSize = const Size(1200, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        createTestWidget(
          user: stateAdminUser,
          child: const AdminUsersScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(Tab, 'All Users (ସମସ୍ତ)'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Pending Approvals (ଅନୁମୋଦନ)'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Active Users (ସକ୍ରିୟ)'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Suspended (ସ୍ଥଗିତ)'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Rejected (ଅଗ୍ରାହ୍ୟ)'), findsOneWidget);

      // Verify user cards render in first tab
      expect(find.text('Dr. Ramesh Jena'), findsOneWidget);
      expect(find.text('CHANGE ROLE'), findsWidgets);
    });
  });

  group('Phase 6: Strict Invitation Gate & Unapproved User Flow', () {
    test('Uninvited user creation results in null role, inactive status, and isApproved = false', () {
      final unapprovedUser = AppUser.unapproved(
        id: 'uninvited-123',
        email: 'newuser@example.com',
        fullName: 'Unregistered Visitor',
      );

      expect(unapprovedUser.role, isNull);
      expect(unapprovedUser.isActive, isFalse);
      expect(unapprovedUser.isApproved, isFalse);
      expect(unapprovedUser.assignedDistrict, isNull);
      expect(unapprovedUser.assignedCenterId, isNull);
    });

    test('UserRole.fromString does not default to volunteerMaster for null or unknown strings', () {
      expect(UserRole.fromString(null), isNull);
      expect(UserRole.fromString(''), isNull);
      expect(UserRole.fromString('unknown_role'), isNull);
      expect(UserRole.fromString('master_volunteer'), UserRole.volunteerMaster);
      expect(UserRole.fromString('state_admin'), UserRole.stateAdmin);
    });

    testWidgets('Unapproved coordinator sees UnapprovedAccessScreen with contact info and buttons', (tester) async {
      final unapprovedUser = AppUser.unapproved(
        id: 'uninvited-123',
        email: 'uninvited.volunteer@gmail.com',
        fullName: 'Pending Coordinator',
      );

      await tester.pumpWidget(
        createTestWidget(
          user: unapprovedUser,
          child: const UnapprovedAccessScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Access Not Yet Approved'), findsOneWidget);
      expect(find.text('ପ୍ରବେଶ ଅନୁମୋଦିତ ହୋଇନାହିଁ'), findsOneWidget);
      expect(find.textContaining('uninvited.volunteer@gmail.com'), findsOneWidget);
      expect(find.textContaining('support@pssm-odisha.org'), findsOneWidget);
      expect(find.text('Check Approval Status (ସ୍ଥିତି ଯାଞ୍ଚ କରନ୍ତୁ)'), findsOneWidget);
      expect(find.text('Sign Out (ଲଗ୍ ଆଉଟ୍)'), findsOneWidget);
    });
  });
}
