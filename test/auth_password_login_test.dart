import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/core/constants/app_constants.dart';
import 'package:dhyanajoga/core/errors/failure.dart';
import 'package:dhyanajoga/features/auth/presentation/login_screen.dart';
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
    testWidgets('renders primary Email and Password fields, visibility toggle, and links', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      // Header branding
      expect(find.text('PSSM Odisha Dhyan Pracharak'), findsWidgets);

      // Email and Password text fields
      expect(find.widgetWithText(TextField, 'Official Email Address'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Password'), findsOneWidget);

      // Primary Sign In button
      expect(find.text('Sign In'), findsOneWidget);

      // Secondary links
      expect(find.text('Forgot password?'), findsOneWidget);
      expect(find.text('Send magic link instead'), findsOneWidget);
      expect(find.text('New coordinator? Create an account'), findsOneWidget);

      // Public Join button
      expect(find.textContaining('New to PSSM? Join'), findsOneWidget);
    });

    testWidgets('toggles password visibility icon on tap', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      // Find password visibility button
      final visibilityButton = find.byTooltip('Show password');
      expect(visibilityButton, findsOneWidget);

      // Tap to show password
      await tester.tap(visibilityButton);
      await tester.pump();

      // Tooltip updates to 'Hide password'
      expect(find.byTooltip('Hide password'), findsOneWidget);
    });

    testWidgets('switches to magic link mode and back to password mode', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      // Tap 'Send magic link instead'
      await tester.tap(find.text('Send magic link instead'));
      await tester.pump();

      // Magic link mode active
      expect(find.text('Send Magic Sign-In Link'), findsOneWidget);
      expect(find.text('Sign in with password instead'), findsOneWidget);

      // Tap 'Sign in with password instead'
      await tester.tap(find.text('Sign in with password instead'));
      await tester.pump();

      // Restored to password mode
      expect(find.text('Sign In'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Password'), findsOneWidget);
    });

    testWidgets('switches to sign up mode and displays 8+ character password hint and notice', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      // Scroll to and tap 'New coordinator? Create an account'
      final createAccountLink = find.text('New coordinator? Create an account');
      await tester.ensureVisible(createAccountLink);
      await tester.pumpAndSettle();
      await tester.tap(createAccountLink);
      await tester.pumpAndSettle();

      // Sign up fields displayed
      expect(find.widgetWithText(TextField, 'Full Name (ପୂର୍ଣ୍ଣ ନାମ)'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Password (Minimum 8 characters)'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Confirm Password'), findsOneWidget);
      expect(find.text('Create Account'), findsOneWidget);

      // Security notice regarding unapproved access is shown
      expect(find.textContaining('Security Notice: New accounts start in an unapproved state'), findsOneWidget);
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
