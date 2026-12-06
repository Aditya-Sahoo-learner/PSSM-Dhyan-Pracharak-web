import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/main.dart';
import 'package:dhyanajoga/config/env.dart';
import 'package:dhyanajoga/core/constants/app_constants.dart';
import 'package:dhyanajoga/features/auth/presentation/login_screen.dart';

void main() {
  test('Env.init starts cleanly without bundled .env asset', () async {
    // Verifies that Env.init() does not throw even if .env is missing or not bundled
    await expectLater(Env.init(), completes);
    expect(Env.supabaseUrl, isNotEmpty);
    expect(Env.supabaseAnonKey, isNotEmpty);
  });

  testWidgets('PSSM Odisha App boots and displays branding', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      const ProviderScope(
        child: PssmOdishaApp(),
      ),
    );

    // Initial frame shows the SplashScreen with AppConstants.appName
    expect(find.text(AppConstants.appName), findsOneWidget);

    // Advance past the splash timer (1400ms)
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump();

    // Verify Dashboard is reached in demo mode
    expect(find.text('PSSM Odisha Dhyan Pracharak'), findsWidgets);
    expect(find.text('Reports This Month'), findsOneWidget);
    expect(find.text('Approved Reports'), findsOneWidget);
  });

  testWidgets('LoginScreen renders email, password inputs, and primary Sign In action', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: LoginScreen(),
        ),
      ),
    );

    // Verify presence of title, email/mobile input, password input, and Sign In button
    expect(find.text('Welcome to PSSM Odisha'), findsOneWidget);
    expect(find.text('Dhyan Pracharak Management Portal'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('Remember Me'), findsOneWidget);
    expect(find.text('Sign Up'), findsOneWidget);
    expect(find.textContaining('Demo'), findsWidgets);
  });
}
