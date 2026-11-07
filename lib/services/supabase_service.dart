// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - SUPABASE CLIENT SERVICE
// ==============================================================================
//
// What this file does:
// Connects the Flutter app to the Supabase backend (PostgreSQL database, user
// authentication, and photo storage for Kendras and field reports).
//
// Why it is needed:
// Supabase acts as our free-tier cloud database. All queries for centers,
// volunteers, and approvals pass through this single verified connection.
//
// Fail-Safe Design:
// If the app is launched without valid Supabase keys (such as during initial
// design review or automated testing), it safely runs in DEMO/OFFLINE mode
// without crashing or blocking the user.
//
// Effect of changing this file:
// Breaking this service will stop login, prevent reports from saving to the database,
// and disable photo uploads.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';
import '../core/utils/app_logger.dart';

/// Riverpod provider giving screens easy access to the active Supabase client:
final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  final service = ref.watch(supabaseServiceProvider);
  return service.client;
});

/// Riverpod provider for the Supabase management service:
final supabaseServiceProvider = Provider<SupabaseService>((ref) {
  return SupabaseService();
});

class SupabaseService {
  static SupabaseClient? _client;
  static bool _isInitialized = false;

  /// Returns the live Supabase client, or null if running in demo preview mode:
  SupabaseClient? get client => _client;

  /// Indicates whether the app is currently connected to a live database:
  bool get isInitialized => _isInitialized;

  /// Starts the Supabase connection using credentials loaded from `.env`:
  static Future<void> init() async {
    // If credentials are placeholders, notify developer and stay in demo mode safely
    if (!Env.hasValidSupabaseCredentials) {
      AppLogger.warn(
        'Supabase initialized in DEMO/OFFLINE mode. '
        'Add valid SUPABASE_URL and SUPABASE_ANON_KEY to .env to connect to live backend.',
        'SupabaseService',
      );
      _isInitialized = false;
      return;
    }

    try {
      // ignore: deprecated_member_use
      final supabase = await Supabase.initialize(
        url: Env.supabaseUrl,
        // ignore: deprecated_member_use
        anonKey: Env.supabaseAnonKey,
        debug: Env.appEnv == 'development',
      );
      _client = supabase.client;
      _isInitialized = true;
      AppLogger.info('Supabase initialized successfully', 'SupabaseService');
    } catch (e, stack) {
      AppLogger.error('Failed to initialize Supabase', e, stack, 'SupabaseService');
      _isInitialized = false;
    }
  }
}
