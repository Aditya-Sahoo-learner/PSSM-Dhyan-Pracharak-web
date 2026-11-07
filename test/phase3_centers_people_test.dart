import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/features/centers/presentation/centers_screen.dart';
import 'package:dhyanajoga/features/centers/presentation/center_form_screen.dart';
import 'package:dhyanajoga/features/people/presentation/people_screen.dart';
import 'package:dhyanajoga/features/profile/presentation/my_profile_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/services/auth_service.dart';
import 'package:dhyanajoga/services/centers_service.dart';

void main() {
  group('Phase 3 - Centers Directory Tests', () {
    testWidgets('CentersScreen renders search bar, filters, and demo centers', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(AppUser.mockStateAdmin())),
          ],
          child: const MaterialApp(
            home: CentersScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify title and search field
      expect(find.text('Dhyana Kendras (କେନ୍ଦ୍ର)'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('All Districts'), findsOneWidget);

      // Verify demo centers are listed
      expect(find.text('Maha Pyramid Dhyana Kendra'), findsOneWidget);
      expect(find.text('Mahanadi Maitreya Dhyana Kendra'), findsOneWidget);

      // Verify Floating Action Button is visible for State Admin
      expect(find.text('Add Center'), findsOneWidget);
    });

    testWidgets('Search query filters centers list correctly', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(AppUser.mockStateAdmin())),
          ],
          child: const MaterialApp(
            home: CentersScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Enter search term matching only Cuttack
      await tester.enterText(find.byType(TextField), 'Mahanadi');
      await tester.pumpAndSettle();

      expect(find.text('Mahanadi Maitreya Dhyana Kendra'), findsOneWidget);
      expect(find.text('Maha Pyramid Dhyana Kendra'), findsNothing);
    });

    testWidgets('Empty state renders with Add First Center button when no centers match', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(AppUser.mockStateAdmin())),
            demoCentersProvider.overrideWith((ref) => DemoCentersNotifier()..state = []),
          ],
          child: const MaterialApp(
            home: CentersScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('No Dhyana Kendras registered yet'), findsOneWidget);
      expect(find.text('Add First Center'), findsOneWidget);
    });

    testWidgets('Volunteer does NOT see Add Center button', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(AppUser.mockVolunteer())),
          ],
          child: const MaterialApp(
            home: CentersScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Add Center button should not be rendered for volunteers
      expect(find.text('Add Center'), findsNothing);
    });

    testWidgets('CenterFormScreen renders form fields for State Admin', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(AppUser.mockStateAdmin())),
          ],
          child: const MaterialApp(
            home: CenterFormScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Add New Kendra (ନୂତନ କେନ୍ଦ୍ର)'), findsOneWidget);
      expect(find.text('Kendra Name *'), findsOneWidget);
      expect(find.text('Odisha District *'), findsOneWidget);
      expect(find.text('Center Type *'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Register Kendra (ପଞ୍ଜୀକରଣ କରନ୍ତୁ)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Register Kendra (ପଞ୍ଜୀକରଣ କରନ୍ତୁ)'), findsOneWidget);
    });

    testWidgets('CenterFormScreen blocks Volunteer with Access Restricted gate', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(AppUser.mockVolunteer())),
          ],
          child: const MaterialApp(
            home: CenterFormScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Volunteers Cannot Edit Centers'), findsOneWidget);
      expect(find.text('Back to Centers'), findsOneWidget);
    });
  });

  group('Phase 3 - People Directory & Privacy Tests', () {
    testWidgets('Volunteer receives Directory Access Restricted privacy gate', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(AppUser.mockVolunteer())),
          ],
          child: const MaterialApp(
            home: PeopleScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Directory Access Restricted'), findsOneWidget);
      expect(find.text('View My Profile'), findsOneWidget);
    });

    testWidgets('State Admin sees member list and district filter', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(AppUser.mockStateAdmin())),
          ],
          child: const MaterialApp(
            home: PeopleScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Masters & Volunteers (ସଦସ୍ୟ)'), findsOneWidget);
      expect(find.text('Dr. Ramesh Jena'), findsOneWidget);
      expect(find.text('Sunita Pattnaik'), findsOneWidget);
    });

    testWidgets('District Coordinator sees only their assigned district members', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(AppUser.mockGuest())),
          ],
          child: const MaterialApp(
            home: PeopleScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Khordha members are visible
      expect(find.text('Dr. Ramesh Jena'), findsOneWidget);
      expect(find.text('Sunita Pattnaik'), findsOneWidget);

      // Cuttack coordinator should not be visible
      expect(find.text('Pradipta Kumar Das'), findsNothing);
    });
  });

  group('Phase 3 - Profile Management Tests', () {
    testWidgets('My Profile screen shows user info, editable name/phone, and locked role/district', (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            isDemoModeProvider.overrideWith((ref) => true),
            currentUserProfileProvider.overrideWith((ref) => Future.value(AppUser.mockGuest())),
          ],
          child: const MaterialApp(
            home: MyProfileScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('My Profile (ମୋର ପ୍ରୋଫାଇଲ୍)'), findsOneWidget);
      expect(find.text('Dr. Ramesh Jena'), findsWidgets);
      expect(find.text('+91 94370 12345'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('System Role & Assignments (Managed by State Admin)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('System Role & Assignments (Managed by State Admin)'), findsOneWidget);
      expect(find.text('District Coordinator'), findsWidgets);
      expect(find.text('Khordha (Bhubaneswar)'), findsWidgets);

      await tester.scrollUntilVisible(
        find.text('Save Profile Changes (ସଂରକ୍ଷଣ)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Save Profile Changes (ସଂରକ୍ଷଣ)'), findsOneWidget);
    });
  });
}
