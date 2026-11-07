// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - RUNTIME APPLICATION CONFIGURATION
// ==============================================================================
//
// What this file does:
// Packages app titles, release version numbers, and production mode flags into
// a single convenient object for the rest of the app to read.
//
// Why it is needed:
// Lets UI widgets check whether the app is currently running in test mode
// or live production mode.
//
// Who can edit this:
// Safe to edit default titles and version numbers.

import 'env.dart';

class AppConfig {
  final String appTitle;
  final String appVersion;
  final String environment;
  final bool isProduction;

  const AppConfig({
    required this.appTitle,
    required this.appVersion,
    required this.environment,
    required this.isProduction,
  });

  /// Automatically generates configuration by reading the loaded environment:
  factory AppConfig.fromEnv() {
    final env = Env.appEnv;
    return AppConfig(
      // [CUSTOMIZE HERE] Default title & version
      appTitle: 'PSSM Odisha Coordinator Hub',
      appVersion: '1.0.0',
      environment: env,
      isProduction: env.toLowerCase() == 'production',
    );
  }
}
