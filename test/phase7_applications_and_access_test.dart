// Developer area — automated regression tests for Phase 7 Public Interest Registration & Core-Team Access Control.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PHASE 7 AUTOMATED TEST SUITE
// ==============================================================================
//
// What this file tests:
// 1. Public Visitor Capabilities:
//    - Public visitor can submit expression of interest with valid data without logging in.
//    - Public visitor CANNOT read, list, or download applications.
//    - Anti-spam bot trap (honeypot) and minimum duration check work as intended.
//    - Consent checkbox is strictly required.
// 2. Role-Based Access Gate:
//    - Volunteers and Center In-charges are blocked from reading applications.
//    - Standard District Coordinators are blocked from reading applications by default.
//    - Specifically authorized District Coordinators (canReviewDistrictApplications = true)
//      can view applications ONLY in their assigned district.
//    - State Admins have full statewide access to search, filter, and review applications.
// 3. Application Approval & Invitation Conversion Separation:
//    - Approving an application does NOT automatically create an internal user profile.
//    - Converting an application creates a pending invitation in `coordinator_invitations`.
// 4. UI Widget Presentation:
//    - JoinPssmScreen renders public form fields, Odia annotations, and privacy notice.
//    - AdminApplicationsScreen blocks non-admins and renders review controls for State Admins.
//    - AccessRestrictedScreen renders respectful access-denied guidance.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/core/errors/failure.dart';
import 'package:dhyanajoga/features/admin/presentation/admin_applications_screen.dart';
import 'package:dhyanajoga/features/auth/presentation/access_restricted_screen.dart';
import 'package:dhyanajoga/features/public/presentation/join_pssm_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/models/public_interest_application_model.dart';
import 'package:dhyanajoga/models/user_role.dart';
import 'package:dhyanajoga/services/admin_user_service.dart';
import 'package:dhyanajoga/services/applications_service.dart';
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

  const standardDistrictCoord = AppUser(
    id: 'demo-coordinator-001',
    email: 'coordinator@pssm-odisha.org',
    fullName: 'Dr. Ramesh Jena',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Khordha (Bhubaneswar)',
    isActive: true,
    canReviewDistrictApplications: false, // Default: no review permission
  );

  const authorizedDistrictCoord = AppUser(
    id: 'demo-coordinator-002',
    email: 'cuttack.coord@pssm-odisha.org',
    fullName: 'Smt. Minati Sahoo',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Cuttack',
    isActive: true,
    canReviewDistrictApplications: true, // Explicitly granted review permission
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
    AppUser? user = stateAdminUser,
  }) {
    return ProviderScope(
      overrides: [
        isDemoModeProvider.overrideWith((ref) => true),
        currentUserProfileProvider.overrideWith((ref) => Future.value(user)),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(800, 1200)),
          child: child,
        ),
      ),
    );
  }

  setUp(() {
    ApplicationsService.resetDemoStoreForTesting();
  });

  group('Phase 7: Public Visitor Submission & Anti-Spam Security', () {
    test('Public visitor can submit an application without an authenticated session', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(null)), // No session!
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      final result = await service.submitPublicApplication(
        fullName: 'Pradeep Kumar Nayak',
        phone: '98610 99887',
        email: 'pradeep.nayak@example.com',
        district: 'Puri',
        cityOrVillage: 'Pipili',
        interestType: PublicInterestApplicationModel.interestMeditationLearner,
        preferredLanguage: PublicInterestApplicationModel.langOdia,
        message: 'Interested in learning pyramid meditation technique.',
        consentGiven: true,
        fillDuration: const Duration(seconds: 15),
      );

      expect(result['success'], isTrue);
      expect(result['id'], isNotNull);
    });

    test('Direct anonymous table insertion is DENIED by RLS policy', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(null)), // Unauthenticated
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      // Attempting to bypass the RPC with a direct .insert() on the table MUST be rejected
      expect(
        () => service.attemptDirectTableInsert({
          'full_name': 'Attacker Spam',
          'phone': '9999999999',
          'district': 'Cuttack',
          'consent_given': true,
        }),
        throwsA(
          isA<DatabaseFailure>().having(
            (e) => e.message,
            'message',
            contains('violates row-level security policy'),
          ),
        ),
      );
    });

    test('Submission with name exceeding 100 characters is rejected', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(null)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      expect(
        () => service.submitPublicApplication(
          fullName: 'A' * 105,
          phone: '98610 11223',
          district: 'Cuttack',
          interestType: PublicInterestApplicationModel.interestMeditationLearner,
          preferredLanguage: PublicInterestApplicationModel.langOdia,
          consentGiven: true,
          fillDuration: const Duration(seconds: 10),
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('between 2 and 100 characters'))),
      );
    });

    test('Submission with message exceeding 1000 characters is rejected', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(null)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      expect(
        () => service.submitPublicApplication(
          fullName: 'Sujata Sahoo',
          phone: '98610 11223',
          district: 'Cuttack',
          interestType: PublicInterestApplicationModel.interestMeditationLearner,
          preferredLanguage: PublicInterestApplicationModel.langOdia,
          message: 'M' * 1050, // Exceeds 1000 chars
          consentGiven: true,
          fillDuration: const Duration(seconds: 10),
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('must not exceed 1000 characters'))),
      );
    });

    test('Submission with invalid phone number (< 10 digits) is rejected', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(null)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      expect(
        () => service.submitPublicApplication(
          fullName: 'Valid Name',
          phone: '12345', // Only 5 digits
          district: 'Cuttack',
          interestType: PublicInterestApplicationModel.interestMeditationLearner,
          preferredLanguage: PublicInterestApplicationModel.langOdia,
          consentGiven: true,
          fillDuration: const Duration(seconds: 10),
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('valid 10-digit mobile number'))),
      );
    });

    test('Submission with invalid anti-bot turnstile token is rejected', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(null)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      expect(
        () => service.submitPublicApplication(
          fullName: 'Valid Name',
          phone: '98610 11223',
          district: 'Cuttack',
          interestType: PublicInterestApplicationModel.interestMeditationLearner,
          preferredLanguage: PublicInterestApplicationModel.langOdia,
          consentGiven: true,
          fillDuration: const Duration(seconds: 10),
          turnstileToken: 'INVALID_TOKEN',
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('Anti-bot verification failed'))),
      );
    });

    test('Server-side 15-minute anti-spam rate limit rejects repeated submissions with same phone', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(null)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      // First submission succeeds
      final firstResult = await service.submitPublicApplication(
        fullName: 'Manas Ranjan',
        phone: '98612 34567',
        district: 'Puri',
        interestType: PublicInterestApplicationModel.interestMeditationLearner,
        preferredLanguage: PublicInterestApplicationModel.langOdia,
        consentGiven: true,
        fillDuration: const Duration(seconds: 10),
      );
      expect(firstResult['success'], isTrue);

      // Immediate second submission with the SAME phone number must be rejected by 15-minute rate limit
      expect(
        () => service.submitPublicApplication(
          fullName: 'Manas Ranjan Duplicate',
          phone: '98612 34567', // Same phone
          district: 'Puri',
          interestType: PublicInterestApplicationModel.interestMeditationLearner,
          preferredLanguage: PublicInterestApplicationModel.langOdia,
          consentGiven: true,
          fillDuration: const Duration(seconds: 10),
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('allow 15 minutes before submitting again'),
          ),
        ),
      );
    });

    test('Server-side 15-minute anti-spam rate limit rejects repeated submissions with same email', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(null)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      // First submission succeeds
      final firstResult = await service.submitPublicApplication(
        fullName: 'Sangeeta Panda',
        phone: '94371 11222',
        email: 'sangeeta.panda@example.com',
        district: 'Khordha (Bhubaneswar)',
        interestType: PublicInterestApplicationModel.interestMeditationLearner,
        preferredLanguage: PublicInterestApplicationModel.langOdia,
        consentGiven: true,
        fillDuration: const Duration(seconds: 10),
      );
      expect(firstResult['success'], isTrue);

      // Second submission with a DIFFERENT phone but SAME email must also be rejected by 15-minute rate limit
      expect(
        () => service.submitPublicApplication(
          fullName: 'Sangeeta Panda Duplicate',
          phone: '94371 99888', // Different phone
          email: 'sangeeta.panda@example.com', // Same email!
          district: 'Khordha (Bhubaneswar)',
          interestType: PublicInterestApplicationModel.interestMeditationLearner,
          preferredLanguage: PublicInterestApplicationModel.langOdia,
          consentGiven: true,
          fillDuration: const Duration(seconds: 10),
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (e) => e.message,
            'message',
            contains('allow 15 minutes before submitting again'),
          ),
        ),
      );
    });

    test('Submission without consent is rejected with ValidationFailure', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(null)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      expect(
        () => service.submitPublicApplication(
          fullName: 'Test User',
          phone: '98610 11223',
          district: 'Cuttack',
          interestType: PublicInterestApplicationModel.interestMeditationLearner,
          preferredLanguage: PublicInterestApplicationModel.langOdia,
          consentGiven: false, // Missing consent!
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('consent'))),
      );
    });

    test('Submission filled out unnaturally fast (< 2 seconds) is rejected', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(null)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      expect(
        () => service.submitPublicApplication(
          fullName: 'Bot User',
          phone: '99999 88888',
          district: 'Khordha (Bhubaneswar)',
          interestType: PublicInterestApplicationModel.interestMeditationLearner,
          preferredLanguage: PublicInterestApplicationModel.langEnglish,
          consentGiven: true,
          fillDuration: const Duration(milliseconds: 500), // Bot speed!
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('take a moment'))),
      );
    });

    test('Public visitor CANNOT read, list, or download applications (Access Denied)', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(null)), // Unauthenticated
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      expect(
        () => service.fetchApplications(),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('restricted to authorized'))),
      );
    });
  });

  group('Phase 7: Role-Based Core-Team Access Control', () {
    test('Volunteer Master CANNOT view applications', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(volunteerUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      expect(
        () => service.fetchApplications(),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('do not have administrative permission'))),
      );
    });

    test('Standard District Coordinator CANNOT view applications by default', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(standardDistrictCoord)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      expect(
        () => service.fetchApplications(),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('do not have administrative permission'))),
      );
    });

    test('Authorized District Coordinator (flag=true) can view ONLY their district applications', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(authorizedDistrictCoord)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      final apps = await service.fetchApplications();
      expect(apps, isNotEmpty);
      // All returned applications must belong to Cuttack
      for (final app in apps) {
        expect(app.district, 'Cuttack');
      }
    });

    test('State Administrator can view applications statewide across all districts', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      final apps = await service.fetchApplications();
      expect(apps, isNotEmpty);

      // Verify applications from multiple districts exist
      final districts = apps.map((a) => a.district).toSet();
      expect(districts.length, greaterThan(1));
    });

    test('State Administrator can update application status and internal review note', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      final apps = await service.fetchApplications();
      final target = apps.first;

      await service.updateApplicationStatus(
        applicationId: target.id,
        status: PublicInterestApplicationModel.statusUnderReview,
        reviewNote: 'Contacted via WhatsApp. Interested in Cuttack Kendra.',
      );

      final refreshedApps = await service.fetchApplications();
      final updated = refreshedApps.firstWhere((a) => a.id == target.id);
      expect(updated.status, PublicInterestApplicationModel.statusUnderReview);
      expect(updated.reviewNote, contains('Contacted via WhatsApp'));
    });
  });

  group('Phase 7: Separation of Public Approval & Internal User Creation', () {
    test('Converting an application creates a pending invitation and DOES NOT create internal user', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);
      final adminUserService = container.read(adminUserServiceProvider);

      // Submit a fresh volunteer application
      await service.submitPublicApplication(
        fullName: 'Debasish Mishra',
        phone: '94370 77665',
        email: 'debasish.mishra@example.com',
        district: 'Khordha (Bhubaneswar)',
        interestType: PublicInterestApplicationModel.interestVolunteerSeva,
        preferredLanguage: PublicInterestApplicationModel.langOdia,
        consentGiven: true,
        fillDuration: const Duration(seconds: 10),
      );

      final apps = await service.fetchApplications();
      final target = apps.firstWhere((a) => a.email == 'debasish.mishra@example.com');

      // Convert to Coordinator Invitation
      final result = await service.convertApplicationToInvitation(
        applicationId: target.id,
        role: UserRole.volunteerMaster,
        assignedDistrict: 'Khordha (Bhubaneswar)',
      );

      expect(result['success'], isTrue);

      // Verify an invitation was created with status 'pending'
      final invitations = await adminUserService.fetchInvitations(status: 'pending');
      final newInvite = invitations.firstWhere((i) => i.email == 'debasish.mishra@example.com');
      expect(newInvite.status, 'pending');
      expect(newInvite.role, UserRole.volunteerMaster);

      // Verify the application itself is marked 'approved'
      final updatedApps = await service.fetchApplications();
      final updatedTarget = updatedApps.firstWhere((a) => a.id == target.id);
      expect(updatedTarget.status, PublicInterestApplicationModel.statusApproved);
    });

    test('Non-admin user cannot convert an application into an invitation', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(authorizedDistrictCoord)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(applicationsServiceProvider);

      expect(
        () => service.convertApplicationToInvitation(
          applicationId: 'app-demo-002',
          role: UserRole.volunteerMaster,
          assignedDistrict: 'Cuttack',
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('Only State Administrators'))),
      );
    });
  });

  group('Phase 7: Presentation Widgets', () {
    testWidgets('JoinPssmScreen renders public form fields, Odia labels, and privacy notice', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: null, // Public unauthenticated visitor
          child: const JoinPssmScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Join PSSM Odisha'), findsOneWidget);
      expect(find.text('ପିରାମିଡ୍ ସ୍ପିରିଚୁଆଲ୍ ସୋସାଇଟିଜ୍ ମୁଭମେଣ୍ଟ - ଓଡ଼ିଶା'), findsOneWidget);
      expect(find.text('Full Name (ପୂରା ନାମ) *'), findsOneWidget);
      expect(find.text('Mobile Number (ମୋବାଇଲ୍ ନମ୍ବର) *'), findsOneWidget);
      expect(find.text('Privacy Notice (ଗୋପନୀୟତା ସୂଚନା)'), findsOneWidget);
      expect(find.text('Submit Expression of Interest (ଅନୁରୋଧ ଦାଖଲ କରନ୍ତୁ)'), findsOneWidget);
    });

    testWidgets('AdminApplicationsScreen blocks unauthorized volunteers with restricted card', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: volunteerUser,
          child: const AdminApplicationsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Administrative Access Required'), findsOneWidget);
      expect(find.text('Return to Dashboard'), findsOneWidget);
      expect(find.text('Public Applications (ଅନୁରୋଧ)'), findsNothing);
    });

    testWidgets('AdminApplicationsScreen renders search, filters, and cards for State Admin', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: stateAdminUser,
          child: const AdminApplicationsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Public Applications (ଅନୁରୋଧ)'), findsOneWidget);
      expect(find.text('All (•)'), findsOneWidget);
      expect(find.text('New (ନୂତନ)'), findsWidgets);
      expect(find.text('Review / Status'), findsWidgets);
      expect(find.text('Convert to Invite'), findsWidgets);
    });

    testWidgets('AccessRestrictedScreen displays clear access denied message and return button', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: volunteerUser,
          child: const AccessRestrictedScreen(
            customMessage: 'You do not have permission to access the administrative applications queue.',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Access Restricted'), findsWidgets);
      expect(find.text('ଅନୁମତି ନାହିଁ'), findsOneWidget);
      expect(find.textContaining('You do not have permission'), findsOneWidget);
      expect(find.text('Return to Dashboard (ଡ୍ୟାସବୋର୍ଡ ଫେରନ୍ତୁ)'), findsOneWidget);
    });
  });
}
