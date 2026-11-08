// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - SAFE ENVIRONMENT CONFIGURATION LOADER
// ==============================================================================
//
// What this file does:
// Securely loads backend connection details (such as your Supabase Project URL
// and Anonymous Key) from either build-time `--dart-define` arguments or the
// local `.env` file when the app launches.
//
// Why it is needed:
// CRITICAL SECURITY RULE: We must NEVER write secret keys or database passwords
// directly inside code files. If someone copies this repository, real backend keys
// will never be exposed because `.env` is ignored by git and production builds use
// build-time --dart-define arguments.
//
// Effect of changing this file:
// Editing or breaking this file will prevent the app from connecting to the
// Supabase database and logging in users.
//
// Where to put real keys:
// Put real Supabase keys inside your local `.env` file on your computer,
// or provide them via `--dart-define` flags during production build.
// Never commit `.env` into git.

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../core/utils/app_logger.dart';

abstract class Env {
  // Build-time constants passed via --dart-define=SUPABASE_URL=...
  static const String _dartDefineUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _dartDefineAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String _dartDefineAppEnv = String.fromEnvironment('APP_ENV');

  // Safe default fallback placeholders used during development if .env is missing
  static const String _defaultSupabaseUrl = 'https://placeholder.supabase.co';
  static const String _defaultSupabaseAnonKey = 'placeholder-anon-key';

  /// Reads the `.env` asset file at app launch if available in non-release mode.
  /// In release mode, skips dotenv loading entirely and relies on --dart-define.
  /// Wrapped in a try/catch so the app starts smoothly without a bundled .env file.
  static Future<void> init() async {
    // In release mode, skip .env asset loading completely to rely on --dart-define
    if (kReleaseMode) {
      AppLogger.info(
        'Release mode active: skipping .env loading and relying on --dart-define.',
        'Env',
      );
      return;
    }

    try {
      await dotenv.load(fileName: '.env');
      AppLogger.info('.env asset loaded successfully', 'Env');
    } catch (e) {
      // It is completely expected and normal for .env to not be bundled as an asset
      AppLogger.info(
        'Note: .env not loaded from bundle ($e). Relying on --dart-define or fallback configuration.',
        'Env',
      );
    }
  }

  /// Supabase project web address (e.g., https://xyz.supabase.co)
  static String get supabaseUrl {
    if (_dartDefineUrl.trim().isNotEmpty) {
      return _dartDefineUrl.trim();
    }
    if (!dotenv.isInitialized) return _defaultSupabaseUrl;
    final url = dotenv.maybeGet('SUPABASE_URL');
    if (url == null || url.trim().isEmpty) {
      return _defaultSupabaseUrl;
    }
    return url.trim();
  }

  /// Supabase public anonymous API key (safe for client-side use with Row Level Security)
  static String get supabaseAnonKey {
    if (_dartDefineAnonKey.trim().isNotEmpty) {
      return _dartDefineAnonKey.trim();
    }
    if (!dotenv.isInitialized) return _defaultSupabaseAnonKey;
    final key = dotenv.maybeGet('SUPABASE_ANON_KEY');
    if (key == null || key.trim().isEmpty) {
      return _defaultSupabaseAnonKey;
    }
    return key.trim();
  }

  /// App environment mode: 'development', 'staging', or 'production'
  static String get appEnv {
    if (_dartDefineAppEnv.trim().isNotEmpty) {
      return _dartDefineAppEnv.trim();
    }
    if (!dotenv.isInitialized) {
      return kReleaseMode ? 'production' : 'development';
    }
    return dotenv.maybeGet('APP_ENV') ?? (kReleaseMode ? 'production' : 'development');
  }

  /// Verifies whether real Supabase credentials have been configured or if the app is in demo mode
  static bool get hasValidSupabaseCredentials {
    final url = supabaseUrl;
    final key = supabaseAnonKey;
    return url != _defaultSupabaseUrl &&
        !url.contains('placeholder') &&
        url.trim().isNotEmpty &&
        key != _defaultSupabaseAnonKey &&
        !key.contains('placeholder') &&
        key.trim().isNotEmpty;
  }
}
