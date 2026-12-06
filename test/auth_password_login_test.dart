import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/core/constants/app_constants.dart';
import 'package:dhyanajoga/core/errors/failure.dart';
import 'package:dhyanajoga/features/auth/presentation/login_screen.dart';
import 'package:dhyanajoga/features/auth/presentation/signup_screen.dart';
import 'package:dhyanajoga/features/auth/presentation/unapproved_access_screen.dart';
import 'package:dhyanajoga/models/app_user.dart';
import 'package:dhyanajoga/services/auth_service.dart';

void main() {
  group('AuthService Email & Password Unit Tests', () {
    test('signInWithPassword validates email format and password presence', () async {
      final container = ProviderContainer();
      final authService = container.read(authServiceProvider);

      // Empty email
      expect(
        () => authService.signInWithPassword(email: '', password: 'password123'),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', contains('valid email'))),
      );

      // Invalid email
      expect(
        () => authService.signInWithPassword(email: 'invalid-email', password: 'password123'),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', contains('valid email'))),
      );

      // Empty password
      expect(
        () => authService.signInWithPassword(email: 'coordinator@pssm-odisha.org', password: ''),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', contains('enter your password'))),
      );

      // Valid credentials in test/demo mode complete without error
      await expectLater(
        authService.signInWithPassword(
          email: 'coordinator@pssm-odisha.org',
          password: 'SecretPassword123',
        ),
        completes,
      );
      expect(container.read(isDemoModeProvider), isTrue);
    });

    test('signUpWithPassword validates 8+ character password requirement', () async {
      final container = ProviderContainer();
      final authService = container.read(authServiceProvider);

      // Password shorter than 8 characters
      expect(
        () => authService.signUpWithPassword(
          email: 'newvolunteer@pssm-odisha.org',
          password: 'short',
          fullName: 'Test Volunteer',
        ),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', contains('at least 8 characters'))),
      );

      // Password exactly 8 characters or more succeeds in test/demo mode
      await expectLater(
        authService.signUpWithPassword(
          email: 'newvolunteer@pssm-odisha.org',
          password: 'Password8Chars',
          fullName: 'Test Volunteer',
        ),
        completes,
      );
    });

    test('sendPasswordResetEmail validates email and triggers reset', () async {
      final container = ProviderContainer();
      final authService = container.read(authServiceProvider);

      // Invalid email
      expect(
        () => authService.sendPasswordResetEmail(email: 'not-an-email'),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', contains('valid email'))),
      );

      // Valid email
      await expectLater(
        authService.sendPasswordResetEmail(email: 'coordinator@pssm-odisha.org'),
        completes,
      );
    });
  });

  group('LoginScreen Widget Tests', () {
    testWidgets('renders Email or Mobile, Password, Remember Me, Forgot Password, and Sign Up link', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      expect(find.text('Welcome to PSSM Odisha'), findsOneWidget);
      expect(find.text('Dhyan Pracharak Management Portal'), findsOneWidget);
      expect(find.byKey(const Key('login_identifier_field')), findsOneWidget);
      expect(find.byKey(const Key('login_password_field')), findsOneWidget);
      expect(find.byKey(const Key('login_remember_me')), findsOneWidget);
      expect(find.byKey(const Key('login_forgot_password')), findsOneWidget);
      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
      expect(find.byKey(const Key('login_go_to_signup')), findsOneWidget);

      // Magic link has been completely removed
      expect(find.textContaining('magic link'), findsNothing);
    });

    testWidgets('toggles password visibility icon on tap', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      final visibilityButton = find.byTooltip('Show password');
      expect(visibilityButton, findsOneWidget);

      await tester.tap(visibilityButton);
      await tester.pump();

      expect(find.byTooltip('Hide password'), findsOneWidget);
    });

    testWidgets('SignUpScreen shows Select Your Role and dynamic fields per role', (tester) async {
      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: SignUpScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Select Your Role'), findsOneWidget);
      expect(find.byKey(const Key('role_card_master_volunteer')), findsOneWidget);
      expect(find.byKey(const Key('role_card_center_incharge')), findsOneWidget);
      expect(find.byKey(const Key('role_card_district_coordinator')), findsOneWidget);
      expect(find.byKey(const Key('role_card_state_admin')), findsOneWidget);

      // Select District Lead -> shows District Lead application fields
      await tester.tap(find.byKey(const Key('role_card_district_coordinator')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('signup_dl_experience')), findsOneWidget);
      expect(find.byKey(const Key('signup_dl_reason')), findsOneWidget);

      // Select Centre In-charge -> hides DL fields, shows Centre fields
      await tester.tap(find.byKey(const Key('role_card_center_incharge')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('signup_dl_experience')), findsNothing);
      expect(find.byKey(const Key('signup_center_name')), findsOneWidget);
    });

    testWidgets('UnapprovedAccessScreen renders configurable support contacts from AppConstants', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProfileProvider.overrideWith(
              (ref) => Future.value(
                const AppUser(
                  id: 'unapproved-user-1',
                  email: 'unapproved@pssm-odisha.org',
                  fullName: 'Unapproved Volunteer',
                  role: null,
                  assignedDistrict: null,
                  isActive: false,
                ),
              ),
            ),
          ],
          child: const MaterialApp(
            home: UnapprovedAccessScreen(),
          ),
        ),
      );

      // Title & Heading
      expect(find.text('Access Not Yet Approved'), findsOneWidget);

      // Configurable support phone and email from AppConstants
      expect(find.text(AppConstants.supportPhone), findsOneWidget);
      expect(find.text(AppConstants.supportEmail), findsOneWidget);
    });
  });
}
