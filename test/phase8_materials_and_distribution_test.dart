// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PHASE 8 AUTOMATED TEST SUITE
// ==============================================================================
//
// What this file tests:
// 1. Permission Boundaries:
//    - Volunteer/Master cannot create materials or adjust stock.
//    - District Coordinator cannot submit requisitions for other districts.
//    - State Admin has statewide catalogue, inventory, and approval authority.
// 2. Atomic Non-Negative Stock Guarantee:
//    - Adjusting stock below zero is rejected with ValidationFailure.
//    - Dispatching more than available warehouse stock is rejected.
// 3. Requisition & Distribution Lifecycle:
//    - Submission -> Approval -> Dispatch -> Receipt Confirmation -> Fulfillment.
//    - Partial fulfillment tracking.
//    - Cancellation rights (requester & admin only).
// 4. Low-Stock Alert System:
//    - Correctly calculates low-stock counts against minimum thresholds.
// 5. Widget Presentation:
//    - MaterialsCatalogueScreen, MaterialStockScreen, MaterialRequestsScreen,
//      MaterialTransactionsScreen, and DashboardScreen low-stock alert card.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/core/constants/app_constants.dart';
import 'package:dhyanajoga/core/errors/failure.dart';
import 'package:dhyanajoga/features/dashboard/presentation/dashboard_screen.dart';
import 'package:dhyanajoga/features/materials/presentation/materials_catalogue_screen.dart';
import 'package:dhyanajoga/features/materials/presentation/material_requests_screen.dart';
import 'package:dhyanajoga/features/materials/presentation/material_stock_screen.dart';
import 'package:dhyanajoga/features/materials/presentation/material_transactions_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/models/material_model.dart';
import 'package:dhyanajoga/models/material_request_model.dart';
import 'package:dhyanajoga/models/user_role.dart';
import 'package:dhyanajoga/routing/app_router.dart';
import 'package:dhyanajoga/routing/route_paths.dart';
import 'package:dhyanajoga/services/auth_service.dart';
import 'package:dhyanajoga/services/materials_service.dart';

void main() {
  const stateAdminUser = AppUser(
    id: 'demo-admin-001',
    email: 'admin@pssm-odisha.org',
    fullName: 'PSSM State Administrator',
    role: UserRole.stateAdmin,
    assignedDistrict: null,
    isActive: true,
  );

  const khordhaCoordinator = AppUser(
    id: 'demo-coordinator-001',
    email: 'coordinator@pssm-odisha.org',
    fullName: 'Dr. Ramesh Jena',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Khordha (Bhubaneswar)',
    isActive: true,
  );

  const cuttackCoordinator = AppUser(
    id: 'demo-coordinator-002',
    email: 'cuttack.coord@pssm-odisha.org',
    fullName: 'Smt. Minati Sahoo',
    role: UserRole.districtCoordinator,
    assignedDistrict: 'Cuttack',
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
    AppUser? user = stateAdminUser,
  }) {
    return ProviderScope(
      overrides: [
        isDemoModeProvider.overrideWith((ref) => true),
        currentUserProfileProvider.overrideWith((ref) => Future.value(user)),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(800, 2400)),
          child: child,
        ),
      ),
    );
  }

  setUp(() {
    MaterialsService.resetDemoStoreForTesting();
  });

  const skipActivePhase8 = !AppConstants.materialsModuleEnabled
      ? 'Phase 8 Materials module is temporarily deactivated via AppConstants.materialsModuleEnabled = false'
      : null;

  group('Phase 8: Role Permission Boundaries', skip: skipActivePhase8, () {
    test('State Admin can add a new material to the catalogue', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(materialsServiceProvider);

      final created = await service.createMaterial(
        name: 'Dhyana Margadarshika (ଧ୍ୟାନ ମାର୍ଗଦର୍ଶିକା)',
        category: MaterialModel.categoryPamphlets,
        language: MaterialModel.langOdia,
        unitOfMeasure: MaterialModel.unitBundles,
        minimumStockLevel: 25,
        description: 'New comprehensive meditation booklet.',
      );

      expect(created.name, 'Dhyana Margadarshika (ଧ୍ୟାନ ମାର୍ଗଦର୍ଶିକା)');
      expect(created.category, MaterialModel.categoryPamphlets);

      final list = await service.fetchMaterials();
      expect(list.any((m) => m.name.contains('Dhyana Margadarshika')), isTrue);
    });

    test('Volunteer CANNOT add new material to the catalogue (PermissionFailure)', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(volunteerUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(materialsServiceProvider);

      expect(
        () => service.createMaterial(
          name: 'Unauthorized Book',
          category: MaterialModel.categoryBooks,
          language: MaterialModel.langOdia,
          unitOfMeasure: MaterialModel.unitPieces,
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('Only State Administrators'))),
      );
    });

    test('Volunteer CANNOT adjust inventory stock (PermissionFailure)', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(volunteerUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(materialsServiceProvider);

      expect(
        () => service.addOrAdjustStock(
          materialId: 'mat-001',
          district: 'Cuttack',
          quantityChange: 10,
          transactionType: 'adjusted',
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('Only State Administrators'))),
      );
    });

    test('District Coordinator can only submit requisitions for their assigned district', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(khordhaCoordinator)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(materialsServiceProvider);

      // Attempting to submit for Cuttack when assigned to Khordha must fail
      expect(
        () => service.submitMaterialRequest(
          materialId: 'mat-001',
          requestedQuantity: 20,
          district: 'Cuttack', // Wrong district!
        ),
        throwsA(isA<PermissionFailure>().having((e) => e.message, 'message', contains('assigned district'))),
      );

      // Submitting for own district succeeds
      final req = await service.submitMaterialRequest(
        materialId: 'mat-001',
        requestedQuantity: 20,
        district: 'Khordha (Bhubaneswar)',
        purpose: 'School outreach workshop',
      );
      expect(req.district, 'Khordha (Bhubaneswar)');
      expect(req.status, MaterialRequestModel.statusSubmitted);
    });
  });

  group('Phase 8: Atomic Non-Negative Stock Guarantee', skip: skipActivePhase8, () {
    test('Stock adjustment that would reduce inventory below zero is REJECTED', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(materialsServiceProvider);

      // Available at State HQ for mat-002 is 15 in demo data. Attempting to reduce by 20 must fail.
      expect(
        () => service.addOrAdjustStock(
          materialId: 'mat-002',
          district: 'State HQ',
          quantityChange: -20, // Excess deduction!
          transactionType: 'adjusted',
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('Insufficient stock'))),
      );
    });

    test('Dispatching more materials than available at warehouse is REJECTED', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(materialsServiceProvider);

      // Available at State HQ for mat-002 is 15. Attempting to dispatch 50 must fail.
      expect(
        () => service.dispatchMaterial(
          materialId: 'mat-002',
          fromDistrict: 'State HQ',
          toDistrict: 'Khordha (Bhubaneswar)',
          quantity: 50, // More than 15!
        ),
        throwsA(isA<ValidationFailure>().having((e) => e.message, 'message', contains('Insufficient stock'))),
      );
    });
  });

  group('Phase 8: Distribution Requisition Lifecycle & Partial Fulfillment', skip: skipActivePhase8, () {
    test('End-to-End Requisition Lifecycle: Submit -> Approve -> Dispatch -> Confirm Receipt', () async {
      // 1. Submit Request as District Coordinator
      final coordContainer = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(cuttackCoordinator)),
        ],
      );
      addTearDown(coordContainer.dispose);

      final coordService = coordContainer.read(materialsServiceProvider);

      final submittedReq = await coordService.submitMaterialRequest(
        materialId: 'mat-001',
        requestedQuantity: 40,
        district: 'Cuttack',
        purpose: 'Cuttack Mahotsav Book Stall',
      );
      expect(submittedReq.status, MaterialRequestModel.statusSubmitted);

      // 2. Approve Request as State Admin
      final adminContainer = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(adminContainer.dispose);

      final adminService = adminContainer.read(materialsServiceProvider);
      await adminService.approveMaterialRequest(submittedReq.id, adminNote: 'Approved. Dispatched from State HQ.');

      final requestsAfterApproval = await adminService.fetchMaterialRequests();
      final approvedReq = requestsAfterApproval.firstWhere((r) => r.id == submittedReq.id);
      expect(approvedReq.status, MaterialRequestModel.statusApproved);

      // 3. Dispatch Material against the Request
      final dispatchResult = await adminService.dispatchMaterial(
        materialId: 'mat-001',
        fromDistrict: 'State HQ',
        toDistrict: 'Cuttack',
        toCenterId: 'center-demo-cuttack-001',
        quantity: 40,
        linkedRequestId: submittedReq.id,
        note: 'Dispatched via Bhubaneswar State Courier.',
      );
      expect(dispatchResult['success'], isTrue);
      final txId = dispatchResult['transaction_id'] as String;

      // Verify request status transitioned to fulfilled
      final requestsAfterDispatch = await adminService.fetchMaterialRequests();
      final fulfilledReq = requestsAfterDispatch.firstWhere((r) => r.id == submittedReq.id);
      expect(fulfilledReq.status, MaterialRequestModel.statusFulfilled);

      // 4. Confirm Receipt as Recipient Coordinator
      final rxResult = await coordService.confirmReceipt(
        dispatchTransactionId: txId,
        note: 'Received in good condition.',
      );
      expect(rxResult['success'], isTrue);

      // Verify destination inventory increased
      final cuttackStock = await coordService.fetchStock(district: 'Cuttack');
      final stockRow = cuttackStock.firstWhere((s) => s.materialId == 'mat-001' && s.district == 'Cuttack');
      expect(stockRow.quantityAvailable, 75); // 35 initial + 40 received = 75
    });

    test('Partial dispatch updates request status to partially_fulfilled', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(materialsServiceProvider);

      // Submit request for 100 books
      final req = await service.submitMaterialRequest(
        materialId: 'mat-001',
        requestedQuantity: 100,
        district: 'Ganjam',
        purpose: 'Berhampur camp',
      );

      // Approve request
      await service.approveMaterialRequest(req.id);

      // Dispatch only 40 books (partial)
      await service.dispatchMaterial(
        materialId: 'mat-001',
        fromDistrict: 'State HQ',
        toDistrict: 'Ganjam',
        quantity: 40,
        linkedRequestId: req.id,
      );

      final requests = await service.fetchMaterialRequests();
      final partialReq = requests.firstWhere((r) => r.id == req.id);
      expect(partialReq.status, MaterialRequestModel.statusPartiallyFulfilled);

      // Dispatch remaining 60 books
      await service.dispatchMaterial(
        materialId: 'mat-001',
        fromDistrict: 'State HQ',
        toDistrict: 'Ganjam',
        quantity: 60,
        linkedRequestId: req.id,
      );

      final finalRequests = await service.fetchMaterialRequests();
      final completeReq = finalRequests.firstWhere((r) => r.id == req.id);
      expect(completeReq.status, MaterialRequestModel.statusFulfilled);
    });

    test('Requester can cancel their submitted requisition', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(khordhaCoordinator)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(materialsServiceProvider);

      final req = await service.submitMaterialRequest(
        materialId: 'mat-003',
        requestedQuantity: 10,
        district: 'Khordha (Bhubaneswar)',
      );

      await service.cancelMaterialRequest(req.id, reason: 'Program rescheduled');

      final list = await service.fetchMaterialRequests();
      final cancelled = list.firstWhere((r) => r.id == req.id);
      expect(cancelled.status, MaterialRequestModel.statusCancelled);
    });
  });

  group('Phase 8: Low-Stock Alert System', skip: skipActivePhase8, () {
    test('getLowStockCount correctly detects materials below threshold', () async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final service = container.read(materialsServiceProvider);

      // In demo data, mat-002 has 15 at State HQ (below 20 threshold) and 5 at Khordha (below 20 threshold)
      final count = await service.getLowStockCount();
      expect(count, greaterThan(0));

      final lowStockItems = await service.fetchStock(lowStockOnly: true);
      for (final s in lowStockItems) {
        expect(s.isLowStock, isTrue);
      }
    });
  });

  group('Phase 8: Widget Presentation Tests', skip: skipActivePhase8, () {
    testWidgets('MaterialsCatalogueScreen renders search, category chips, and material cards', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: stateAdminUser,
          child: const MaterialsCatalogueScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Materials Catalogue (ସାମଗ୍ରୀ ତାଲିକା)'), findsOneWidget);
      expect(find.text('Books (ପୁସ୍ତକ)'), findsWidgets);
      expect(find.text('Pamphlets (ପତ୍ରିକା)'), findsWidgets);
      expect(find.text('Add Material'), findsWidgets);
      expect(find.textContaining('Dhyana O Manava Jeevana'), findsOneWidget);
    });

    testWidgets('MaterialStockScreen renders inventory rows and low-stock warning badges', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: stateAdminUser,
          child: const MaterialStockScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Material Stock (ମହଜୁଦ ସାମଗ୍ରୀ)'), findsOneWidget);
      expect(find.text('Adjust Stock'), findsOneWidget);
      expect(find.textContaining('Low Stock Alert'), findsWidgets);
    });

    testWidgets('MaterialRequestsScreen renders requisitions and filter tabs', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: stateAdminUser,
          child: const MaterialRequestsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Material Requisitions (ସାମଗ୍ରୀ ଅନୁରୋଧ)'), findsOneWidget);
      expect(find.text('All (ସବୁ)'), findsOneWidget);
      expect(find.text('Submitted (ପଠାଯାଇଛି)'), findsOneWidget);
      expect(find.text('New Request'), findsOneWidget);
    });

    testWidgets('MaterialTransactionsScreen renders movement route and audit details', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: stateAdminUser,
          child: const MaterialTransactionsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Movement History (ଚଳନ ବିବରଣୀ)'), findsOneWidget);
      expect(find.text('All Movements (ସବୁ)'), findsOneWidget);
      expect(find.textContaining('State HQ ➔ Khordha'), findsWidgets);
    });

    testWidgets('DashboardScreen renders Phase 8 Low-Stock Alert Card for State Admin', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: stateAdminUser,
          child: const DashboardScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Below Minimum Stock Level'), findsOneWidget);

      // Scroll down to reveal Quick Operations buttons and Phase 8 info card
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();

      expect(find.text('Materials Catalogue'), findsOneWidget);
      expect(find.text('Inventory Stock'), findsOneWidget);
      expect(find.text('Phase 8: Materials & Distribution Active'), findsOneWidget);
    });
  });

  group('Phase 8: Deactivation & Route Redirection When Flag is False', () {
    testWidgets('Materials drawer menu items and dashboard widgets are hidden when disabled', (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          user: stateAdminUser,
          child: const DashboardScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Dashboard must not show low-stock alert or materials buttons or status card
      expect(find.textContaining('Below Minimum Stock Level'), findsNothing);
      expect(find.text('Materials Catalogue'), findsNothing);
      expect(find.text('Inventory Stock'), findsNothing);
      expect(find.text('Phase 8: Materials & Distribution Active'), findsNothing);

      // Open drawer
      final scaffoldState = tester.state<ScaffoldState>(find.byType(Scaffold));
      scaffoldState.openDrawer();
      await tester.pumpAndSettle();

      // Drawer must not contain Phase 8 menu options
      expect(find.text('Materials Catalogue (ସାମଗ୍ରୀ)'), findsNothing);
      expect(find.text('Inventory & Stock Levels (ମହଜୁଦ)'), findsNothing);
      expect(find.text('Requisitions & Dispatches (ଅନୁରୋଧ)'), findsNothing);
      expect(find.text('Movement History (ଚଳନ ବିବରଣୀ)'), findsNothing);
    });

    testWidgets('Material routes redirect to dashboard for every role when disabled', (tester) async {
      final container = ProviderContainer(
        overrides: [
          isDemoModeProvider.overrideWith((ref) => true),
          currentUserProfileProvider.overrideWith((ref) => Future.value(stateAdminUser)),
        ],
      );
      addTearDown(container.dispose);

      final router = container.read(appRouterProvider);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify dashboard is reached initially
      expect(find.text('PSSM Odisha Dhyan Pracharak'), findsWidgets);

      // Attempt to navigate to /materials
      router.go(RoutePaths.materials);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, equals(RoutePaths.dashboard));

      // Attempt to navigate to /material-stock
      router.go('/material-stock');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, equals(RoutePaths.dashboard));

      // Attempt to navigate to /material-requests
      router.go('/material-requests');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, equals(RoutePaths.dashboard));

      // Attempt to navigate to /material-request-new
      router.go('/material-request-new');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, equals(RoutePaths.dashboard));

      // Attempt to navigate to /material-transactions
      router.go('/material-transactions');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, equals(RoutePaths.dashboard));

      // Also verify canonical route paths redirect as well
      router.go(RoutePaths.materialStock);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, equals(RoutePaths.dashboard));

      router.go(RoutePaths.materialRequests);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, equals(RoutePaths.dashboard));

      router.go(RoutePaths.addMaterialRequest);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, equals(RoutePaths.dashboard));

      router.go(RoutePaths.materialTransactions);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, equals(RoutePaths.dashboard));
    });
  });
}
