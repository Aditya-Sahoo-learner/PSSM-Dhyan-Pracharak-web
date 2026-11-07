// Developer area — automated regression tests for Phase 4 Prachar & Events modules.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PHASE 4 AUTOMATED TEST SUITE
// ==============================================================================
//
// What this file tests:
// 1. Prachar Reports List: rendering, filtering by district and status, badges.
// 2. Submit Prachar Report Form:
//    - Field validation (location name, attendee count).
//    - Cross-field validation (first-timers cannot exceed attendees).
//    - Photo upload placeholder banner (Phase 5 deferral notice).
//    - Save Draft and Submit for Review actions.
//    - District Coordinator district lock.
// 3. State Admin Approval Queue:
//    - Non-admin access gate.
//    - State Admin review actions (Approve, Request Correction, Reject).
// 4. Events & Retreats Module:
//    - Upcoming vs Completed toggle chips.
//    - Event scheduling form validation and district lock.
// 5. Coordinator Dashboard Dynamic Metrics:
//    - Live monthly metrics and State Admin awaiting review alert.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/core/constants/app_constants.dart';
import 'package:dhyanajoga/features/admin/presentation/admin_screen.dart';
import 'package:dhyanajoga/features/dashboard/presentation/dashboard_screen.dart';
import 'package:dhyanajoga/features/events/presentation/event_form_screen.dart';
import 'package:dhyanajoga/features/events/presentation/events_screen.dart';
import 'package:dhyanajoga/features/prachar/presentation/prachar_form_screen.dart';
import 'package:dhyanajoga/features/prachar/presentation/prachar_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/models/prachar_report_model.dart';
import 'package:dhyanajoga/models/user_role.dart';
import 'package:dhyanajoga/services/auth_service.dart';

void main() {
  // Test User Profiles using canonical Odisha districts
  const stateAdminUser = AppUser(
    id: 'user-admin-1',
    email: 'admin@pssmo.org',
    fullName: 'Brahmarshi State Admin',
    role: UserRole.stateAdmin,
    assignedDistrict: null,
    isActive: true,
  );

  const districtCoordUser = AppUser(
    id: 'user-dc-1',
    email: 'dc.cuttack@pssmo.org',
    fullName: 'Cuttack DC Master',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Cuttack',
    isActive: true,
  );

  const volunteerUser = AppUser(
    id: 'user-vol-1',
    email: 'vol.khordha@pssmo.org',
    fullName: 'Master Anand',
    role: UserRole.volunteerMaster,
    assignedDistrict: 'Khordha (Bhubaneswar)',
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
        home: child,
      ),
    );
  }

  group('Phase 4 - Prachar Reports List Tests', () {
    testWidgets('PracharScreen renders search bar, filters, and reports list', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget(child: const PracharScreen()));
      await tester.pumpAndSettle();

      // Verify title & search
      expect(find.text('Prachar Reports (ପ୍ରଚାର)'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);

      // Verify filter dropdowns
      expect(find.text('Filter Reports'), findsOneWidget);
      expect(find.text('All Status'), findsOneWidget);

      // Verify demo reports rendered
      expect(find.textContaining('Cuttack'), findsWidgets);
      expect(find.textContaining('Khordha'), findsWidgets);

      // Verify FAB "Log Prachar" exists
      expect(find.text('Log Prachar'), findsOneWidget);
    });

    testWidgets('District Coordinator has district filter locked on PracharScreen', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        createTestWidget(
          child: const PracharScreen(),
          user: districtCoordUser,
        ),
      );
      await tester.pumpAndSettle();

      // District filter for DC shows locked district label
      expect(find.text('District: Cuttack'), findsWidgets);
    });
  });

  group('Phase 4 - Submit Prachar Report Form Tests', () {
    testWidgets('PracharFormScreen renders form fields, attendance counters, and Phase 5 photo banner', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget(child: const PracharFormScreen()));
      await tester.pumpAndSettle();

      // Verify form title
      expect(find.text('Submit Prachar Report (ପ୍ରଚାର)'), findsOneWidget);

      // Verify photo upload section and privacy notice
      expect(find.textContaining('Field Proof Photos (ଫଟୋ ଚିତ୍ର)'), findsOneWidget);
      expect(find.textContaining('Privacy Notice: Photos are stored in a private'), findsOneWidget);

      // Verify action buttons
      expect(find.text('Submit for Review'), findsOneWidget);
      expect(find.text('Save Draft (ଖସଡ଼ା)'), findsOneWidget);
    });

    testWidgets('PracharFormScreen enforces attendance validation (first-timers cannot exceed attendees)', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget(child: const PracharFormScreen()));
      await tester.pumpAndSettle();

      // Fill in location
      final locationField = find.widgetWithText(TextFormField, 'Village / School / Venue Name *');
      await tester.enterText(locationField, 'Bhubaneswar High School');

      // Fill attendees = 20, first-timers = 50 (invalid: first-timers > attendees)
      final attendeesField = find.widgetWithText(TextFormField, 'Total Meditators *');
      await tester.enterText(attendeesField, '20');

      final firstTimersField = find.widgetWithText(TextFormField, 'First-Timers *');
      await tester.enterText(firstTimersField, '50');

      // Tap Save Draft
      final saveDraftBtn = find.text('Save Draft (ଖସଡ଼ା)');
      await tester.tap(saveDraftBtn);
      await tester.pumpAndSettle();

      // Verify cross-field validation error is displayed
      expect(find.textContaining('First-time meditators count cannot exceed total participants'), findsOneWidget);
    });

    testWidgets('District Coordinator has district locked in PracharFormScreen', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        createTestWidget(
          child: const PracharFormScreen(),
          user: districtCoordUser,
        ),
      );
      await tester.pumpAndSettle();

      // Check helper text indicating locked district
      expect(find.text('Locked to your assigned district'), findsOneWidget);
    });

    testWidgets('Locked submitted report blocks non-admin author from editing', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final submittedReport = PracharReportModel(
        id: 'rep-sub-99',
        authorId: volunteerUser.id,
        authorName: volunteerUser.fullName,
        district: 'Khordha (Bhubaneswar)',
        activityType: AppConstants.pracharActivityTypes.first,
        locationName: 'DAV School Pokhariput',
        activityDate: DateTime.now(),
        attendeeCount: 150,
        firstTimeMeditatorCount: 100,
        literatureDistributed: 50,
        status: AppConstants.reportSubmitted,
      );

      await tester.pumpWidget(
        createTestWidget(
          child: PracharFormScreen(initialReport: submittedReport),
          user: volunteerUser,
        ),
      );
      await tester.pumpAndSettle();

      // Verify Report is awaiting review message is displayed
      expect(find.text('Report Awaiting Admin Review'), findsOneWidget);
      expect(find.textContaining('This report has been submitted and is currently locked'), findsOneWidget);
    });
  });

  group('Phase 4 - State Admin Approval Queue Tests', () {
    testWidgets('Volunteer receives access restricted gate on AdminScreen', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        createTestWidget(
          child: const AdminScreen(),
          user: volunteerUser,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Restricted State Console'), findsOneWidget);
      expect(find.textContaining('reserved for PSSM Odisha State Administrators'), findsOneWidget);
    });

    testWidgets('State Admin sees Approval Queue and pending submitted reports', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        createTestWidget(
          child: const AdminScreen(),
          user: stateAdminUser,
        ),
      );
      await tester.pumpAndSettle();

      // Screen title & header
      expect(find.text('State Admin Console (ଅନୁମୋଦନ)'), findsOneWidget);
      expect(find.text('Field Outreach Approval Queue'), findsOneWidget);

      // Verify review buttons exist on submitted reports
      expect(find.widgetWithText(ElevatedButton, 'Approve'), findsWidgets);
      expect(find.widgetWithText(OutlinedButton, 'Correction'), findsWidgets);
      expect(find.widgetWithText(OutlinedButton, 'Reject'), findsWidgets);
    });

    testWidgets('State Admin can trigger approve action on submitted report', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        createTestWidget(
          child: const AdminScreen(),
          user: stateAdminUser,
        ),
      );
      await tester.pumpAndSettle();

      // Tap the first "Approve" button
      final approveBtn = find.widgetWithText(ElevatedButton, 'Approve').first;
      await tester.tap(approveBtn);
      await tester.pumpAndSettle();

      // Queue is now empty since the only submitted demo report was approved
      expect(find.text('Approval Queue Empty'), findsOneWidget);
    });
  });

  group('Phase 4 - Events & Retreats Module Tests', () {
    testWidgets('EventsScreen renders upcoming events and completed toggle chips', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestWidget(child: const EventsScreen()));
      await tester.pumpAndSettle();

      // Title & chips
      expect(find.text('Events & Camps (କାର୍ଯ୍ୟକ୍ରମ)'), findsOneWidget);
      expect(find.text('Upcoming (ଆଗାମୀ)'), findsOneWidget);
      expect(find.text('Past / Completed (ପୂର୍ବ)'), findsOneWidget);

      // Demo events rendered
      expect(find.textContaining('Odisha Full Moon Purnima Dhyana Mahotsav'), findsWidgets);

      // FAB Schedule Event
      expect(find.text('Schedule Event'), findsOneWidget);
    });

    testWidgets('EventFormScreen renders form fields and district lock for DC', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        createTestWidget(
          child: const EventFormScreen(),
          user: districtCoordUser,
        ),
      );
      await tester.pumpAndSettle();

      // Title & district lock
      expect(find.text('Schedule Event (ନୂତନ କାର୍ଯ୍ୟକ୍ରମ)'), findsOneWidget);
      expect(find.text('Cuttack'), findsWidgets);
      expect(find.text('(Locked to your district)'), findsOneWidget);

      // Expected Attendees field
      expect(find.text('Expected Attendees *'), findsOneWidget);

      // Action button
      expect(find.text('Schedule Event (କାର୍ଯ୍ୟକ୍ରମ ପ୍ରକାଶ କରନ୍ତୁ)'), findsOneWidget);
    });
  });

  group('Phase 4 - Dashboard Dynamic Monthly Metrics Tests', () {
    testWidgets('DashboardScreen displays dynamic metrics and State Admin review callout', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        createTestWidget(
          child: const DashboardScreen(),
          user: stateAdminUser,
        ),
      );
      await tester.pumpAndSettle();

      // Dashboard greeting
      expect(find.text('Namaste, Brahmarshi State Admin'), findsOneWidget);

      // Monthly dynamic metrics
      expect(find.text('Reports This Month'), findsOneWidget);
      expect(find.text('Approved Reports'), findsOneWidget);
      expect(find.text('Total Meditators'), findsOneWidget);
      expect(find.text('First-Timers'), findsOneWidget);

      // Quick operations
      expect(find.text('Log Prachar'), findsOneWidget);
      expect(find.text('Plan Event'), findsOneWidget);

      // State Admin Awaiting Review Alert Card (since demo data has submitted reports)
      expect(find.textContaining('Reports Awaiting Approval (ଅନୁମୋଦନ)'), findsOneWidget);
    });
  });
}
