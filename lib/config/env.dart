// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - SAFE ENVIRONMENT CONFIGURATION LOADER
// ==============================================================================
//
// What this file does:
// Securely loads backend connection details (such as your Supabase Project URL
// and Anonymous Key) from the hidden `.env` file when the app launches.
//
// Why it is needed:
// CRITICAL SECURITY RULE: We must NEVER write secret keys or database passwords
// directly inside code files. If someone copies this repository, real backend keys
// will never be exposed because `.env` is ignored by git.
//
// Effect of changing this file:
// Editing or breaking this file will prevent the app from connecting to the
// Supabase database and logging in users.
//
// Where to put real keys:
// Put real Supabase keys inside your local `.env` file on your computer.
// Never commit `.env` into git.

import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../core/utils/app_logger.dart';

abstract class Env {
  // Safe default fallback placeholders used during development if .env is missing
  static const String _defaultSupabaseUrl = 'https://placeholder.supabase.co';
  static const String _defaultSupabaseAnonKey = 'placeholder-anon-key';

  /// Reads the `.env` file at app launch. If missing, runs safely in preview mode.
  static Future<void> init() async {
    try {
      await dotenv.load(fileName: '.env');
      AppLogger.info('.env file loaded successfully', 'Env');
    } catch (e) {
      AppLogger.warn(
        'Warning: .env file could not be loaded ($e). Falling back to placeholder environment config.',
        'Env',
      );
    }
  }

  /// Supabase project web address (e.g., https://xyz.supabase.co)
  static String get supabaseUrl {
    if (!dotenv.isInitialized) return _defaultSupabaseUrl;
    final url = dotenv.maybeGet('SUPABASE_URL');
    if (url == null || url.trim().isEmpty) {
      return _defaultSupabaseUrl;
    }
    return url.trim();
  }

  /// Supabase public anonymous API key (safe for client-side use with Row Level Security)
  static String get supabaseAnonKey {
    if (!dotenv.isInitialized) return _defaultSupabaseAnonKey;
    final key = dotenv.maybeGet('SUPABASE_ANON_KEY');
    if (key == null || key.trim().isEmpty) {
      return _defaultSupabaseAnonKey;
    }
    return key.trim();
  }

  /// App environment mode: 'development', 'staging', or 'production'
  static String get appEnv {
    if (!dotenv.isInitialized) return 'development';
    return dotenv.maybeGet('APP_ENV') ?? 'development';
  }

  /// Verifies whether real Supabase credentials have been configured or if the app is in demo mode
  static bool get hasValidSupabaseCredentials {
    return supabaseUrl != _defaultSupabaseUrl &&
        !supabaseUrl.contains('placeholder') &&
        supabaseAnonKey != _defaultSupabaseAnonKey &&
        !supabaseAnonKey.contains('placeholder');
  }
}
