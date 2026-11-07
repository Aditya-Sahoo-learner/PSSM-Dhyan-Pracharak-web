import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dhyanajoga/main.dart';
import 'package:dhyanajoga/core/constants/app_constants.dart';
import 'package:dhyanajoga/features/auth/presentation/login_screen.dart';

void main() {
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

  testWidgets('LoginScreen renders email input and magic link action', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: LoginScreen(),
        ),
      ),
    );

    // Verify presence of title, email input, and magic link button
    expect(find.text('PSSM Odisha Dhyan Pracharak'), findsWidgets);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Send Magic Sign-In Link'), findsOneWidget);
    expect(find.textContaining('Demo'), findsWidgets);
  });
}
