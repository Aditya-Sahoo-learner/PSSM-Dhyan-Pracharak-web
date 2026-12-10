// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - APP ENTRYPOINT & BOOTSTRAP
// ==============================================================================
//
// What this file does:
// The primary entrypoint (`main()`) that runs when the application launches:
// 1. Initializes Flutter widget bindings.
// 2. Loads local configuration from `.env`.
// 3. Safely initializes the Supabase client connection.
// 4. Wraps the app in Riverpod's `ProviderScope` (giving all screens reactive state).
// 5. Launches `MaterialApp.router` with our peaceful saffron theme.
//
// Effect of changing this file:
// Breaking code here will cause a blank grey or white screen on startup.
// Do NOT edit without developer help.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'config/env.dart';
import 'core/constants/app_constants.dart';
import 'core/localization/app_localizations.dart';
import 'routing/app_router.dart';
import 'services/auth_service.dart';
import 'services/supabase_service.dart';
import 'theme/app_theme.dart';

void main() async {
  // 1. Ensure Flutter engine is initialized before running asynchronous startup tasks
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Initialize environment variables from safe .env (never hardcodes keys)
  await Env.init();

  // 3. Initialize Supabase Client (safe fallback if credentials are placeholder)
  await SupabaseService.init();

  // 4. Start App within Riverpod ProviderScope
  runApp(
    const ProviderScope(
      child: PssmOdishaApp(),
    ),
  );
}

/// Root Application Widget for PSSM Odisha Dhyan Pracharak.
class PssmOdishaApp extends ConsumerWidget {
  const PssmOdishaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final appLang = ref.watch(appLanguageProvider);

    // Sync initial language from signed-in user's profile preference
    ref.listen(currentUserProfileProvider, (previous, next) {
      final profile = next.valueOrNull;
      if (profile != null && previous?.valueOrNull?.id != profile.id) {
        ref.read(appLanguageProvider.notifier).syncFromProfile(profile.preferredLanguage);
      }
    });

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: appLang.locale,
      supportedLocales: const [
        Locale('en'),
        Locale('or'),
        Locale('hi'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
